"""Vectorised gradient noise used by the map generator (numpy only, deterministic)."""
from concurrent.futures import ThreadPoolExecutor
import numpy as np

_POOL = ThreadPoolExecutor(4)  # numpy releases the GIL on large arrays, so rows are split across threads

_ANG = np.linspace(0.0, 2.0 * np.pi, 33)[:-1]
_GX = np.cos(_ANG).astype(np.float32)
_GY = np.sin(_ANG).astype(np.float32)


def _hash(ix, iy, seed):
    h = (ix.astype(np.uint32) * np.uint32(374761393)
         + iy.astype(np.uint32) * np.uint32(668265263)
         + np.uint32((seed * 1274126177) & 0xFFFFFFFF))
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    return h ^ (h >> np.uint32(16))


def perlin(x, y, seed=0, wrap_y=0):
    """Classic Perlin noise in about [-1, 1]. wrap_y > 0 makes the lattice periodic along y."""
    if np.ndim(x) == 2 and x.shape[0] >= 512:
        parts = zip(np.array_split(x, 4), np.array_split(y, 4))
        return np.concatenate(list(_POOL.map(lambda q: _perlin(q[0], q[1], seed, wrap_y), parts)))
    return _perlin(x, y, seed, wrap_y)


def _perlin(x, y, seed, wrap_y):
    xi = np.floor(x).astype(np.int64)
    yi = np.floor(y).astype(np.int64)
    xf = (x - xi).astype(np.float32)
    yf = (y - yi).astype(np.float32)
    u = xf * xf * xf * (xf * (xf * 6 - 15) + 10)
    v = yf * yf * yf * (yf * (yf * 6 - 15) + 10)
    y0, y1 = yi, yi + 1
    if wrap_y:
        y0, y1 = np.mod(y0, wrap_y), np.mod(y1, wrap_y)

    def grad(ix, iy, dx, dy):
        g = _hash(ix, iy, seed) & np.uint32(31)
        return _GX[g] * dx + _GY[g] * dy

    n00 = grad(xi, y0, xf, yf)
    n10 = grad(xi + 1, y0, xf - 1, yf)
    n01 = grad(xi, y1, xf, yf - 1)
    n11 = grad(xi + 1, y1, xf - 1, yf - 1)
    a = n00 + u * (n10 - n00)
    b = n01 + u * (n11 - n01)
    return (a + v * (b - a)) * 1.5


def fbm(x, y, octaves=4, seed=0, gain=0.5, lac=2.0, wrap_y=0):
    out = np.zeros(np.broadcast(x, y).shape, np.float32)
    amp, tot, f = 1.0, 0.0, 1.0
    for o in range(octaves):
        out += amp * perlin(x * f, y * f, seed + o * 17, int(wrap_y * f) if wrap_y else 0)
        tot += amp
        amp *= gain
        f *= lac
    return out / tot


def ridged(x, y, octaves=4, seed=0, gain=0.5, lac=2.0, wrap_y=0):
    """Ridged multifractal in [0, 1]; sharp crests, good for rock and aretes."""
    out = np.zeros(np.broadcast(x, y).shape, np.float32)
    amp, tot, f = 1.0, 0.0, 1.0
    w = 1.0
    for o in range(octaves):
        n = 1.0 - np.abs(perlin(x * f, y * f, seed + o * 31, int(wrap_y * f) if wrap_y else 0))
        n = np.clip(n, 0, 1) ** 2 * w
        out += amp * n
        w = np.clip(n * 1.6, 0, 1)
        tot += amp
        amp *= gain
        f *= lac
    return out / tot
