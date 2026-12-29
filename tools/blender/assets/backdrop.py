"""Distant scenery per map: an apron stitched to the border of the baked terrain that rises into surrounding ranges.
Reads world/maps/data/<map>.height.bin, so rebuild it after changing a map's border.
"""
import os
import struct
import zlib
import numpy as np
from lib.meshkit import MeshKit
from lib import palette as P
from noise import fbm, ridged

DATA = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "world", "maps", "data"))


def heights(mid):
    with open(os.path.join(DATA, mid + ".height.bin"), "rb") as f:
        _, nx, nz, cell, x0, z0, base, raw, n = struct.unpack("<4sIIfffiII", f.read(36))
        b = np.frombuffer(zlib.decompress(f.read(n)), "<i4", nx * nz).reshape(nz, nx).astype(np.int64)
    return (np.cumsum(np.cumsum(b, 0), 1) + base) / 256.0, cell, x0, z0


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _color(k, faces, tree_line, snow_line=0.55, dark=0.0):
    """Blender z is height here."""
    for f in faces:
        f.normal_update()
        c = f.calc_center_median()
        steep = 1 - abs(f.normal.z)
        r = k.rng.random()
        if steep > 0.27 + 0.12 * r:
            col = P.ROCK
        elif c.z < tree_line * (0.7 + 0.5 * r) and steep > 0.02:
            col = P.PINE[1:3]
        else:
            col = [P.SNOW, P.SNOW_SHADE]
        k.paint([f], col, 0.035)


def _border(H, cell, x0, z0, step, coarse):
    """Points around the map edge with outward normals: (x, z, nx, nz, h, 1 for every coarse-th one), clockwise, with
    fans at the corners."""
    nz, nx = H.shape
    W, L = (nx - 1) * cell, (nz - 1) * cell
    fan = [np.radians(a) for a in (22, 45, 68)]
    big = lambda i: float(i % coarse == 0)
    per = [(x0 + i * cell, z0, 0, -1, H[0, i], big(i)) for i in range(0, nx, step)]
    per += [(x0 + W, z0, np.sin(a), -np.cos(a), H[0, -1], 1) for a in fan]
    per += [(x0 + W, z0 + j * cell, 1, 0, H[j, -1], big(j)) for j in range(0, nz, step)]
    per += [(x0 + W, z0 + L, np.cos(a), np.sin(a), H[-1, -1], 1) for a in fan]
    per += [(x0 + i * cell, z0 + L, 0, 1, H[-1, i], big(i)) for i in range(nx - 1, -1, -step)]
    per += [(x0, z0 + L, -np.sin(a), np.cos(a), H[-1, 0], 1) for a in fan]
    per += [(x0, z0 + j * cell, -1, 0, H[j, 0], big(j)) for j in range(nz - 1, -1, -step)]
    per += [(x0, z0, -np.cos(a), -np.sin(a), H[0, 0], 1) for a in fan]
    return np.array(per)


def _tuck(k, p, H, cell, x0, z0):
    """A seam allowance: from the map edge down under the terrain. Without it holes open wherever the terrain, which gets
    coarser with distance, runs lower than the scenery."""
    nz, nx = H.shape
    under = np.min([H[np.clip(np.rint((p[:, 1] - z0) / cell - p[:, 3] * d), 0, nz - 1).astype(int),
                      np.clip(np.rint((p[:, 0] - x0) / cell - p[:, 2] * d), 0, nx - 1).astype(int)] for d in range(1, 5)], 0)
    v = [np.stack([p[:, 0] - p[:, 2] * d, -(p[:, 1] - p[:, 3] * d), y], 1) for d, y in ((10.0, under - 25.0), (8.0, under - 2.5), (0.0, p[:, 4]))]
    n = len(p)
    k._add(np.concatenate(v).tolist(), [(r * n + i, r * n + (i + 1) % n, (r + 1) * n + (i + 1) % n, (r + 1) * n + i) for r in range(2) for i in range(n)],
           P.SNOW, fix=False)


def _town(k, spots, rng):
    """Clusters of far-away lights standing on the finished hills: (x, z, radius, count)."""
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    hills = BVHTree.FromBMesh(k.bm)
    for cx, cz, rad, n in spots:
        for i in range(n):
            a, q = rng.uniform(0, 2 * np.pi), abs(rng.normal(0, 0.5)) * rad
            x, z = cx + np.cos(a) * q * 1.5, cz + np.sin(a) * q * 0.6
            s = rng.uniform(2.2, 4.8) * (1 + q / rad * 0.3)
            hit = hills.ray_cast(Vector((x, -z, 4000)), Vector((0, 0, -1)))[0]
            if hit is None:
                continue
            y = hit.z + s + rng.uniform(2, 14)
            col = rng.choice([P.GLOW_WARM, "ffd9a0", "fff0d0", P.GLOW_CYAN, P.GLOW_PINK], p=[0.42, 0.28, 0.16, 0.08, 0.06])
            d = np.array([-x, -(z - 1000.0)]); d /= np.hypot(*d)            # turned towards the hill
            r = np.array([-d[1], d[0]]) * s
            v = [(x - r[0], -(z - r[1]), y - s), (x + r[0], -(z + r[1]), y - s), (x + r[0], -(z + r[1]), y + s), (x - r[0], -(z - r[1]), y + s)]
            k._add(v, [(0, 1, 2, 3)], str(col), fix=False, glow=True, far=True)


def ring(mid, field, tree_line, step=16, dists=(0, 40, 95, 170, 270, 400, 560), far=8200, size=310, town=()):
    def make(name):
        H, cell, x0, z0 = heights(mid)
        nz, nx = H.shape
        W, L = (nx - 1) * cell, (nz - 1) * cell
        k = MeshKit(name)
        # near: strips stitched to the border, following it closely
        edge = _border(H, cell, x0, z0, step // 4, step)
        _tuck(k, edge, H, cell, x0, z0)
        main = np.flatnonzero(edge[:, 5])
        p = edge[main]
        n, m = len(p), len(edge)
        rows = [np.stack([edge[:, 0], -edge[:, 1], edge[:, 4]], 1)]
        for d in dists[1:]:
            x, z = p[:, 0] + p[:, 2] * d, p[:, 1] + p[:, 3] * d
            y = p[:, 4] + (field(x, z) - p[:, 4]) * ss(0, dists[-1], d) - (40 if d == dists[-1] else 0)
            rows.append(np.stack([x, -z, y], 1))  # Blender: y forward = -z in Godot
        v = np.concatenate(rows).tolist()
        polys = [[q % m for q in range(main[i], main[i + 1] + 1 if i + 1 < n else main[0] + m + 1)] + [m + (i + 1) % n, m + i] for i in range(n)]
        polys += [(m + r * n + i, m + r * n + (i + 1) % n, m + (r + 1) * n + (i + 1) % n, m + (r + 1) * n + i) for r in range(len(dists) - 2) for i in range(n)]
        k._add(v, polys, P.SNOW, fix=False)
        # far: a jittered grid of evenly sized facets with a hole where the map is
        rng = np.random.default_rng(5)
        cx, cz = x0 + W / 2, z0 + L / 2
        gx = np.arange(cx - W / 2 - far, cx + W / 2 + far + 1, size)
        gz = np.arange(cz - L / 2 - far, cz + L / 2 + far + 1, size)
        X, Z = np.meshgrid(gx, gz)
        X = X + rng.uniform(-0.3, 0.3, X.shape) * size
        Z = Z + rng.uniform(-0.3, 0.3, X.shape) * size
        D = np.hypot(np.maximum(np.abs(X - cx) - W / 2, 0), np.maximum(np.abs(Z - cz) - L / 2, 0))
        Y = field(X, Z) - 260 * (1 - ss(300, 760, D)) - 1500 * ss(far * 0.86, far * 1.05, D)
        v = np.stack([X, -Z, Y], -1).reshape(-1, 3).tolist()
        m = len(gx)
        keep = lambda j, i: 250 < max(D[j, i], D[j, i + 1], D[j + 1, i], D[j + 1, i + 1]) and min(D[j, i], D[j, i + 1], D[j + 1, i], D[j + 1, i + 1]) < far
        polys = [(j * m + i, j * m + i + 1, (j + 1) * m + i + 1, (j + 1) * m + i) for j in range(len(gz) - 1) for i in range(m - 1) if keep(j, i)]
        k._add(v, polys, P.SNOW, fix=False)
        import bmesh
        loose = [q for q in k.bm.verts if not q.link_faces]
        bmesh.ops.delete(k.bm, geom=loose, context="VERTS")
        fs = bmesh.ops.triangulate(k.bm, faces=k.bm.faces[:])["faces"]
        for f in fs:
            f.normal_update()
            if f.normal.z < 0:
                f.normal_flip()
        _color(k, fs, tree_line)
        for f in fs:
            c = f.calc_center_median()
            if x0 + 0.1 < c.x < x0 + W - 0.1 and z0 + 0.1 < -c.y < z0 + L - 0.1 and f.calc_area() < 400 and f.normal.z > 0.7:
                k.paint([f], P.SNOW, 0.0)
        _town(k, town, rng)
        return k.to_object()
    return make


TOWNS = {"starlight": [(-250, 3700, 620, 170), (900, 4200, 520, 90), (-1350, 4100, 380, 60), (250, 4900, 700, 90)],
         "kestrel": [(300, 5700, 520, 80), (-900, 6100, 420, 45)], "fang": [(-200, 4500, 420, 60)]}


def kestrel(x, z):
    along = np.interp(z, [-5000, 0, 1500, 4300, 5600, 7600, 9800], [700, 640, 420, 40, 20, 420, 900])
    r = ridged(x / 1500 + 3.1, z / 1500 + 7.7, 5, 5)
    side = ss(1500, 3600, np.abs(x))
    back = ss(-900, -3200, z)
    south = ss(5600, 8200, z)
    return along + np.maximum.reduce([side, back, south]) * (250 + 1250 * r) + 90 * fbm(x / 500, z / 500, 3, 8)


def starlight(x, z):
    along = np.interp(z, [-5000, 0, 2048, 3200, 5200, 7600], [560, 470, 60, 0, 240, 700])
    r = ridged(x / 1300 + 1.1, z / 1300 + 2.7, 5, 15)
    m = np.maximum.reduce([ss(900, 2800, np.abs(x)), ss(-600, -2600, z), ss(3300, 5600, z)])
    return along + m * (180 + 900 * r) + 60 * fbm(x / 400, z / 400, 3, 18)


def fang(x, z):
    along = np.interp(z, [-5000, 0, 3072, 4600, 7000], [1500, 1350, 80, 20, 600])
    r = ridged(x / 1200 + 5.1, z / 1200 + 0.7, 5, 25)
    m = np.maximum.reduce([ss(900, 2600, np.abs(x)), ss(-500, -2400, z), ss(4600, 7000, z)])
    return along + m * (300 + 1500 * r) + 110 * fbm(x / 420, z / 420, 3, 28)


def endless_walls(name):
    """One lap of side scenery for the endless run; repeats every period, dropping with the slope."""
    H, cell, x0, z0 = heights("onetake")
    nz, nx = H.shape
    k = MeshKit(name)
    step, L, drop = 16, (nz - 1) * cell, float(np.mean(H[0] - H[-1]))
    W = (nx - 1) * cell
    d = np.array([0, 40, 110, 230, 420, 700, 1100, 1650])
    js = np.arange(0, nz, step)
    z = z0 + js * cell
    for s in (-1, 1):
        rows = []
        for dd in d:
            x = np.full(z.shape, s * (W / 2 + dd))
            base = H[js, -1 if s > 0 else 0]
            r = ridged(x / 700 + s * 3, z / 512, 4, 33, wrap_y=int(L / 512))
            y = base + ss(0, 420, dd) * (-60 + 640 * r * ss(60, 900, dd))
            if dd == d[-1]:
                y = base - 700
            rows.append(np.stack([x, -z, y], 1))
        n = len(js)
        v = np.concatenate(rows).tolist()
        polys = [(a * n + i, a * n + i + 1, (a + 1) * n + i + 1, (a + 1) * n + i) for a in range(len(d) - 1) for i in range(n - 1)]
        for f in k._add(v, polys, P.SNOW, fix=False):
            if f.normal.z < 0:
                f.normal_flip()
    import bmesh
    fs = bmesh.ops.triangulate(k.bm, faces=k.bm.faces[:])["faces"]
    for f in fs:
        f.normal_update()
        steep = 1 - abs(f.normal.z)
        r = k.rng.random()
        k.paint([f], P.ROCK if steep > 0.42 + 0.1 * r else (P.PINE[1:3] if r < 0.35 and steep > 0.05 else [P.SNOW, P.SNOW_SHADE]), 0.035)
    return k.to_object()


ASSETS = {}
for _id, _f, _t in (("kestrel", kestrel, 520), ("starlight", starlight, 330), ("fang", fang, 420)):
    if os.path.exists(os.path.join(DATA, _id + ".height.bin")):
        ASSETS["backdrop_" + _id] = ring(_id, _f, _t, town=TOWNS[_id])
if os.path.exists(os.path.join(DATA, "onetake.height.bin")):
    ASSETS["backdrop_onetake"] = endless_walls
