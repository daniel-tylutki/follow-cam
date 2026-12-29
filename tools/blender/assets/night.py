"""Night park pieces: neon signs, string lights, the party bus and the stage. Neon faces use the unlit glow material."""
import math
from mathutils import Vector
from lib.meshkit import MeshKit
from lib import palette as P


def _circle(r, z, n, a0=0.0, a1=2 * math.pi):
    return [(math.cos(a0 + (a1 - a0) * i / n) * r, 0, z + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)]


def ring(name):
    """A hoop big enough to ride (or jump) through."""
    k = MeshKit(name)
    a0, a1 = math.radians(-42), math.radians(222)
    k.tube(_circle(5.95, 3.5, 30, a0, a1), 0.20, 5, P.METAL_D)
    k.tube(_circle(5.66, 3.5, 30, a0, a1), 0.11, 5, P.GLOW_CYAN, glow=True)
    k.tube(_circle(5.34, 3.5, 30, a0, a1), 0.06, 4, P.GLOW_PINK, glow=True)
    for s in (-1, 1):
        k.box((s * 4.6, 0, 0.0), (1.3, 1.0, 1.0), P.NAVY)
        k.snow(k.box((s * 4.6, 0, 0.52), (1.25, 0.95, 0.12), P.SNOW), 0.5)
    return k.to_object()


def _star(r, n=5):
    return [(math.sin(math.pi * i / n) * (r if i % 2 == 0 else r * 0.45), math.cos(math.pi * i / n) * (r if i % 2 == 0 else r * 0.45)) for i in range(2 * n)]


def star(name):
    """Tall star sign, readable from the whole valley. Double sided."""
    k = MeshKit(name)
    k.tube([(0, 0, -0.6), (0, 0, 8.0)], [0.26, 0.16], 6, P.METAL_D)
    for y in (-0.22, 0.22):
        for r, c, w in ((2.9, P.GLOW_WARM, 0.12), (2.1, P.GLOW_PINK, 0.08)):
            o = [(x, y, z + 9.3) for x, z in _star(r)]
            for a, b in zip(o, o[1:] + o[:1]):
                k.tube([a, b], w, 4, c, glow=True)
    k.prism([(x, z + 9.3) for x, z in _star(2.75)], -0.12, 0.12, P.NAVY)
    return k.to_object()


def arrow(name):
    """Corner sign. Seen from the front (+Y) the chevrons point to the viewer's right; turn it round for left."""
    k = MeshKit(name)
    for x in (-1.1, 1.1):
        k.tube([(x, 0, -0.5), (x, 0, 2.2)], 0.09, 5, P.METAL_D)
    k.box((0, 0, 1.75), (3.3, 0.16, 1.5), P.NAVY)
    for y in (-0.12, 0.12):
        for i in range(3):
            c = P.GLOW_PINK if i % 2 else P.GLOW_CYAN
            x = 0.95 - i * 0.95
            k.tube([(x + 0.3, y, 2.25), (x - 0.25, y, 1.75), (x + 0.3, y, 1.25)], 0.085, 4, c, glow=True)
    k.snow(k.box((0, 0, 2.55), (3.3, 0.24, 0.12), P.SNOW), 0.5)
    return k.to_object()


def post(color):
    def make(name):
        k = MeshKit(name)
        k.tube([(0, 0, -0.3), (0, 0, 0.35)], 0.09, 5, P.METAL_D)
        k.tube([(0, 0, 0.35), (0, 0, 1.55)], 0.06, 5, color, glow=True)
        k.tube([(0, 0, 1.55), (0, 0, 1.66)], 0.09, 5, P.METAL_D)
        return k.to_object()
    return make


def _sag(x0, x1, z, drop, n):
    return [(x0 + (x1 - x0) * i / n, 0, z - drop * (1 - (2 * i / n - 1) ** 2)) for i in range(n + 1)]


def light_string(name):
    """Two poles with warm bulbs between them."""
    k = MeshKit(name)
    for x in (-6, 6):
        k.tube([(x, 0, -0.4), (x, 0, 5.0)], [0.11, 0.07], 5, P.WOOD_D)
    pts = _sag(-6, 6, 4.9, 1.2, 14)
    k.tube(pts, 0.02, 3, P.BLACK)
    for i, (x, y, z) in enumerate(pts[1:-1]):
        k.blob((x, y, z - 0.16), (0.12, 0.12, 0.15), 1, [P.GLOW_WARM, "ffe2a8", P.GLOW_WARM][i % 3], glow=True)
    return k.to_object()


def flag_line(name):
    """Prayer flags between two bent poles."""
    k = MeshKit(name)
    for x in (-5, 5):
        k.tube([(x, 0, -0.4), (x * 1.01, 0, 1.8), (x * 0.98, 0, 3.6)], [0.07, 0.06, 0.045], 5, P.WOOD_D)
    pts = _sag(-4.95, 4.95, 3.5, 1.0, 16)
    k.tube(pts, 0.018, 3, P.WHITE)
    for i in range(16):
        a, b = Vector(pts[i]), Vector(pts[i + 1])
        m, d = (a + b) / 2, (b - a) * 0.40
        s = 0.10 * math.sin(i * 1.7)
        v = [m - d, m + d, m + d + Vector((0, 0.10 + s, -0.46)), m - d + Vector((0, 0.06 + s, -0.46))]
        c = [P.BLUE, P.WHITE, P.CORAL, "3fbf6a", P.YELLOW][i % 5]
        k._add(v, [(0, 1, 2, 3)], c, 0.03, fix=False)
        k._add([q + Vector((0, -0.01, 0)) for q in v], [(3, 2, 1, 0)], c, 0.03, fix=False)
    return k.to_object()


def ledge(name):
    k = MeshKit(name)
    k.box((0, 0, 0.0), (1.8, 8.0, 1.22), P.STONE, jitter=0.03)
    for s in (-1, 1):
        k.box((s * 0.86, 0, 0.59), (0.12, 8.0, 0.12), P.METAL_L, shiny=True)
        k.box((s * 0.915, 0, 0.36), (0.03, 7.8, 0.10), P.GLOW_PINK if s < 0 else P.GLOW_CYAN, glow=True)
    k.box((0, 0, 0.615), (1.5, 7.9, 0.02), P.SNOW)
    return k.to_object()


def bus(name):
    """Retired shuttle bus, half snowed in. Both roof edges are grindable (see feature_defs)."""
    k = MeshKit(name)
    k.box((0, 0, 0.75), (2.5, 9.0, 1.3), P.CORAL, jitter=0.02, shiny=True)
    k.box((0, 0, 1.92), (2.46, 8.9, 1.06), P.WHITE, taper=(0.94, 0.985), shiny=True)
    k.box((0, 0, 2.58), (2.5, 9.0, 0.30), P.CORAL, taper=(0.97, 0.99), shiny=True)
    k.box((0, 0, 2.735), (2.2, 8.7, 0.05), P.SNOW)
    for s in (-1, 1):
        k.box((s * 1.24, 0, 2.70), (0.12, 9.05, 0.12), P.METAL_L, shiny=True)
        k.box((s * 1.255, 0, 1.36), (0.03, 9.0, 0.09), P.GLOW_PINK, glow=True)
        for i in range(6):
            k.box((s * 1.20, -3.5 + i * 1.4, 1.93), (0.10, 1.12, 0.72), P.GLOW_WARM, glow=True)
        for y in (-3.0, 3.0):
            k.tube([(s * 1.10, y, 0.28), (s * 1.30, y, 0.28)], 0.52, 10, P.BLACK)
            k.tube([(s * 1.29, y, 0.28), (s * 1.33, y, 0.28)], 0.24, 8, P.METAL_L)
    for y, c in ((4.52, "fff3cf"), (-4.52, "ff4a4a")):
        for x in (-0.85, 0.85):
            k.tube([(x, y - 0.02, 0.85), (x, y + 0.03, 0.85)], 0.17, 8, c, glow=True)
    k.box((0, 4.47, 1.93), (2.0, 0.06, 0.78), P.GLOW_WARM, glow=True)
    k.box((0, 4.50, 2.52), (1.5, 0.06, 0.20), P.GLOW_CYAN, glow=True)
    for s in (-1, 1):  # drifts along the sides
        k.blob((s * 1.5, 0.6, -0.1), (0.9, 5.0, 0.55), 2, P.SNOW, rough=0.35, flat=-0.4, jitter=0.012, seed=3 + s)
    k.blob((0, -4.9, -0.1), (1.5, 1.0, 0.7), 1, P.SNOW, rough=0.3, flat=-0.4, jitter=0.012)
    return k.to_object()


def stage(name):
    """Base plaza stage; the show side faces +Y."""
    k = MeshKit(name)
    k.box((0, 0, 0.35), (9.0, 5.2, 1.3), P.NAVY, jitter=0.02)
    k.box((0, 0, 1.0), (9.1, 5.3, 0.06), P.WOOD, jitter=0.02)
    k.box((0, 2.63, 0.62), (8.8, 0.05, 0.10), P.GLOW_CYAN, glow=True)
    for x in (-4.9, 4.9):
        for y in (-2.0, 2.0):
            k.tube([(x, y, -0.5), (x, y, 6.6)], 0.12, 4, P.METAL)
        for z in (1.2, 2.5, 3.8, 5.1):
            k.tube([(x, -2.0, z), (x, 2.0, z + 1.2)], 0.05, 4, P.METAL)
    for y in (-2.0, 2.0):
        k.box((0, y, 6.6), (10.2, 0.28, 0.28), P.METAL)
    k.box((0, 0, 6.85), (10.6, 4.9, 0.16), P.NAVY)
    k.snow(k.box((0, 0, 7.0), (10.4, 4.7, 0.18), P.SNOW), 0.5)
    for i in range(6):
        x = -3.9 + i * 1.56
        k.tube([(x, 2.0, 6.42), (x * 0.94, 2.35, 6.0)], [0.12, 0.24], 7, P.BLACK)
        k.tube([(x * 0.94, 2.35, 6.0), (x * 0.938, 2.37, 5.97)], 0.21, 7, [P.GLOW_PINK, P.GLOW_CYAN, P.GLOW_WARM][i % 3], glow=True)
    k.box((0, -1.95, 3.6), (8.2, 0.16, 3.9), P.BLACK)                       # screen with the park's logo
    k.prism([(-3.2, 2.0), (-1.0, 4.4), (-0.1, 3.4), (0.9, 4.7), (3.2, 2.0)], -1.86, -1.84, "3b57ff", glow=True)
    k.prism([(x * 0.62 + 2.3, z * 0.62 + 4.7) for x, z in _star(1.0)], -1.85, -1.82, P.GLOW_WARM, glow=True)
    for s in (-1, 1):
        for i in range(3):
            k.box((s * 3.75, 1.2, 1.55 + i * 1.0), (1.05, 0.9, 0.95), P.BLACK, jitter=0.02)
            k.tube([(s * 3.75, 1.65, 1.55 + i * 1.0), (s * 3.75, 1.69, 1.55 + i * 1.0)], 0.32, 9, P.METAL_D)
    k.box((0, 0.7, 1.5), (2.6, 0.8, 0.95), P.NAVY)
    k.box((0, 1.12, 1.5), (2.3, 0.04, 0.5), P.GLOW_PINK, glow=True)
    k.box((0, 0.7, 2.02), (2.7, 0.9, 0.08), P.METAL_L)
    for x in (-0.7, 0.7):
        k.tube([(x, 0.7, 2.06), (x, 0.7, 2.12)], 0.30, 10, P.BLACK)
    return k.to_object()


ASSETS = {
    "neon_ring": ring, "neon_star": star, "neon_arrow": arrow, "neon_post_a": post(P.GLOW_CYAN), "neon_post_b": post(P.GLOW_PINK),
    "light_string": light_string, "flag_line": flag_line, "ledge": ledge, "bus": bus, "stage": stage,
}
