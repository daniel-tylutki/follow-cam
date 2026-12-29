"""Alpine buildings. Roof tops match the rideable 'plat' numbers in feature_defs.PROPS exactly."""
import math
from lib.meshkit import MeshKit
from lib import palette as P
import feature_defs as fd


def _roof(k, d, thick=0.42, board=P.WOOD_D, bare=0.0):
    """Two snow slabs over boards; the snow surface is the physics surface."""
    hw, hl, e, r = d["hw"], d["hl"], d["eave"], d["ridge"]
    sl = (r - e) / hw
    for s in (-1, 1):
        o = [(0, r), (s * hw, e), (s * hw, e - thick), (0, r - thick)]
        fs = k.prism(o, -hl, hl, P.SNOW, jitter=0.012)
        k.paint([f for f in fs if abs(f.normal.y) > 0.9 or abs(f.normal.x) > 0.95], P.SNOW_SHADE, 0.01)
        o = [(0, r - thick), (s * (hw + 0.18), e - thick - sl * 0.18), (s * (hw + 0.18), e - thick - sl * 0.18 - 0.16), (0, r - thick - 0.16)]
        k.prism(o, -hl - 0.18, hl + 0.18, board, jitter=0.03)


def _window(k, x, y, z, w, h, face, shutter=None):
    """face: '+y' '-y' '+x' '-x'."""
    ax = face[1] == "x"
    s = 1 if face[0] == "+" else -1
    sz = lambda a, t, b: (t, a, b) if ax else (a, t, b)
    off = lambda t: (x + s * t, y, z) if ax else (x, y + s * t, z)
    k.box(off(0.02), sz(w + 0.22, 0.10, h + 0.22), P.WHITE)
    k.box(off(0.07), sz(w, 0.05, h), P.GLOW_WARM, glow=True)
    k.box(off(0.10), sz(0.06, 0.04, h), P.WHITE)
    if shutter:
        for q in (-1, 1):
            d = q * (w / 2 + 0.24)
            c = (x + s * 0.05, y + d, z) if ax else (x + d, y + s * 0.05, z)
            k.box(c, sz(0.30, 0.08, h + 0.1), shutter)


def chalet(spec, shutter, wood, two_floor=True):
    d = fd.PROPS[spec]["plat"]

    def make(name):
        k = MeshKit(name)
        hw, hl, e, r = d["hw"] - 0.85, d["hl"] - 0.8, d["eave"], d["ridge"]
        k.box((0, 0, -0.3), (hw * 2 + 0.3, hl * 2 + 0.3, 2.2), P.STONE, jitter=0.04)
        wall_top = e + (r - e) * 0.85 / d["hw"] - 0.55
        n = max(3, int(wall_top / 0.42))
        for i in range(n):  # horizontal logs
            z0, z1 = 0.8 + (wall_top - 0.8) * i / n, 0.8 + (wall_top - 0.8) * (i + 1) / n
            g = 0.04 if i % 2 else 0.0
            k.box((0, 0, (z0 + z1) / 2), (hw * 2 - g, hl * 2 - g, z1 - z0), wood[i % len(wood)], jitter=0.03)
        for s in (-1, 1):  # gable ends
            k.prism([(-hw, wall_top), (hw, wall_top), (0, r - 0.60)], s * (hl - 0.12) - 0.10, s * (hl - 0.12) + 0.10, wood[0], jitter=0.02)
        for s, f in ((1, "+y"), (-1, "-y")):
            _window(k, -hw * 0.52, s * hl, 1.75, 1.0, 1.0, f, shutter)
            _window(k, hw * 0.52, s * hl, 1.75, 1.0, 1.0, f, shutter)
            _window(k, 0, s * hl, wall_top + (r - wall_top) * 0.30, 0.95, 0.9, f)
        for s, f in ((1, "+x"), (-1, "-x")):
            for y in (-hl * 0.5, hl * 0.35):
                _window(k, s * hw, y, 1.8, 1.05, 0.95, f, shutter)
        k.box((0, hl + 0.04, 1.35), (1.05, 0.14, 2.0), shutter)               # door
        k.box((0, hl + 0.75, wall_top - 0.18), (hw * 1.7, 1.3, 0.14), P.WOOD_D)   # balcony
        for i in range(9):
            k.box((-hw * 0.82 + hw * 1.64 * i / 8, hl + 1.34, wall_top + 0.28), (0.08, 0.06, 0.8), P.WOOD_L)
        k.box((0, hl + 1.34, wall_top + 0.70), (hw * 1.7, 0.10, 0.10), P.WOOD_D)
        _roof(k, d)
        k.box((hw * 0.45, -hl * 0.4, r - 0.35), (0.8, 0.8, 2.0), P.STONE, jitter=0.05)
        k.snow(k.box((hw * 0.45, -hl * 0.4, r + 0.72), (1.0, 1.0, 0.22), P.SNOW), 0.5)
        return k.to_object()
    return make


def lodge(name):
    d = fd.PROPS["lodge"]["plat"]
    k = MeshKit(name)
    hw, hl, e, r = d["hw"] - 1.2, d["hl"] - 1.2, d["eave"], d["ridge"]
    k.box((0, 0, -0.2), (hw * 2 + 0.5, hl * 2 + 0.5, 2.8), P.STONE, jitter=0.05)
    top = e + 0.15
    for i in range(8):
        z0, z1 = 1.2 + (top - 1.2) * i / 8, 1.2 + (top - 1.2) * (i + 1) / 8
        k.box((0, 0, (z0 + z1) / 2), (hw * 2 - (0.06 if i % 2 else 0), hl * 2 - (0.06 if i % 2 else 0), z1 - z0), (P.WOOD_D, P.WOOD)[i % 2], jitter=0.03)
    for s in (-1, 1):
        k.prism([(-hw, top), (hw, top), (0, r - 0.65)], s * (hl - 0.15) - 0.12, s * (hl - 0.15) + 0.12, P.WOOD, jitter=0.02)
        # tall lit gable glazing
        for i in range(-3, 4):
            x = i * 1.62
            h = (r - 1.1 - top) * (1 - abs(x) / hw)
            z0 = 2.0
            k.box((x, s * (hl + 0.05), (z0 + top + h * 0.8) / 2), (1.32, 0.10, top + h * 0.8 - z0), P.GLOW_WARM, glow=True)
            k.box((x, s * (hl + 0.11), 3.7), (1.44, 0.08, 0.14), P.WOOD_D)
        for i in range(-4, 5):
            k.box((i * 1.62 - 0.0 + 0.81 if i < 4 else 0, s * (hl + 0.12), 3.4), (0.16, 0.14, 4.4), P.WOOD_D)
    for s, f in ((1, "+x"), (-1, "-x")):
        for y in (-7.5, -4.5, -1.5, 1.5, 4.5, 7.5):
            _window(k, s * hw, y, 3.3, 1.5, 1.6, f)
    k.box((0, hl + 2.8, 0.75), (hw * 2, 5.4, 0.3), P.WOOD_L, jitter=0.03)
    for i in range(12):
        k.box((-hw + 0.3 + i * (hw * 2 - 0.6) / 11, hl + 5.35, 1.35), (0.12, 0.10, 1.0), P.WOOD_D)
    k.box((0, hl + 5.35, 1.9), (hw * 2, 0.16, 0.14), P.WOOD_D)
    _roof(k, d, 0.55)
    for x, y in ((3.6, -5.0), (-3.6, 3.0)):
        k.box((x, y, r - 1.2), (1.5, 1.5, 3.8), P.STONE, jitter=0.05)
        k.snow(k.box((x, y, r + 0.80), (1.8, 1.8, 0.3), P.SNOW), 0.5)
    return k.to_object()


def patrol(name):
    d = fd.PROPS["patrol_hut"]["plat"]
    k = MeshKit(name)
    hw, hl = d["hw"] - 0.6, d["hl"] - 0.6
    for i in range(6):
        k.box((0, 0, 0.02 + i * 0.42), (hw * 2 - 0.05 * (i % 2), hl * 2 - 0.05 * (i % 2), 0.42), P.CORAL if i in (3,) else [P.WOOD, P.WOOD_L], jitter=0.03)
    for s in (-1, 1):
        k.prism([(-hw, 2.3), (hw, 2.3), (0, d["ridge"] - 0.45)], s * (hl - 0.1) - 0.08, s * (hl - 0.1) + 0.08, P.WOOD, jitter=0.02)
    _window(k, -1.2, hl, 1.35, 1.1, 0.8, "+y"); _window(k, hw, 0, 1.35, 1.6, 0.8, "+x"); _window(k, -hw, 0, 1.35, 1.6, 0.8, "-x")
    k.box((1.1, hl + 0.03, 0.95), (0.9, 0.10, 1.75), P.NAVY)
    _roof(k, d, 0.32)
    k.tube([(-hw, -hl, 0), (-hw, -hl, 6.6)], 0.05, 5, P.METAL)
    k.prism([(-hw, 6.5), (-hw + 1.3, 6.15), (-hw, 5.8)], -hl - 0.02, -hl + 0.02, P.ORANGE)
    return k.to_object()


def mine(name):
    d = fd.PROPS["mine"]["plat"]
    k = MeshKit(name)
    hw, hl, e, r = d["hw"] - 0.5, d["hl"] - 0.5, d["eave"], d["ridge"]
    woods = [P.WOOD_D, P.TRUNK, "7a5a4a"]
    n = 14
    for i in range(n):  # vertical weathered boards
        x = -hw + (i + 0.5) * 2 * hw / n
        for s in (-1, 1):
            k.box((x, s * hl, 2.3), (2 * hw / n - 0.04, 0.16, 5.6 + k.rng.uniform(-0.1, 0.1)), woods, jitter=0.08)
    for i in range(18):
        y = -hl + (i + 0.5) * 2 * hl / 18
        for s in (-1, 1):
            k.box((s * hw, y, 2.3), (0.16, 2 * hl / 18 - 0.04, 5.6), woods, jitter=0.08)
    for s in (-1, 1):
        k.prism([(-hw, e - 0.4), (hw, e - 0.4), (0, r - 0.5)], s * hl - 0.08, s * hl + 0.08, P.WOOD_D, jitter=0.03)
    k.box((0, hl + 0.10, 1.5), (3.0, 0.1, 3.2), P.BLACK)
    _window(k, -3.2, hl + 0.05, 3.2, 1.0, 1.0, "+y"); _window(k, 3.2, hl + 0.05, 3.2, 1.0, 1.0, "+y")
    _roof(k, d, 0.40, P.WOOD_R)
    for x in (-1.6, 1.6):  # head frame tower
        k.tube([(x * 1.5, -hl - 3.4, -0.5), (x, -hl - 1.6, 12.0)], 0.2, 5, P.WOOD_D, jitter=0.05)
        k.tube([(x * 1.5, -hl + 0.6, 5.0), (x, -hl - 1.6, 12.0)], 0.2, 5, P.WOOD_D, jitter=0.05)
    k.tube([(-0.3, -hl - 1.6, 12.0), (0.3, -hl - 1.6, 12.0)], 1.25, 12, P.METAL_D)
    for z in (3.5, 7.0):
        k.box((0, -hl - 2.6 + z * 0.07, z), (4.2 - z * 0.12, 0.2, 0.24), P.WOOD_D)
    return k.to_object()


def bridge(name):
    k = MeshKit(name)
    for i in range(30):
        k.box((0, -14.5 + i, -0.12), (5.2, 0.92, 0.18), [P.WOOD, P.WOOD_L, P.WOOD_D], jitter=0.05)
    k.box((0, 0, 0.0), (4.4, 30, 0.10), P.SNOW)
    for s in (-1, 1):
        k.box((s * 2.4, 0, -0.45), (0.34, 30.6, 0.5), P.WOOD_D)
        for i in range(11):
            k.box((s * 2.6, -15 + i * 3, 0.42), (0.2, 0.2, 1.1), P.WOOD_D)
        k.box((s * 2.6, 0, 0.95), (0.18, 30.2, 0.14), P.WOOD_L)
        for y in (-8, 8):
            k.tube([(s * 2.4, y, -0.5), (s * 3.2, y, -22)], 0.3, 6, P.TRUNK, jitter=0.05)
    return k.to_object()


def container(name):
    k = MeshKit(name)
    fs = k.box((0, 0, 1.3), (2.44, 6.06, 2.6), P.TEAL, tint=True)
    for i in range(11):
        for s in (-1, 1):
            k.box((s * 1.235, -2.7 + i * 0.54, 1.3), (0.05, 0.22, 2.3), P.TEAL, tint=True)
    k.box((0, 3.05, 1.3), (2.2, 0.04, 2.3), P.METAL_D)
    k.box((0, 0, 2.62), (2.3, 5.9, 0.05), P.SNOW)
    return k.to_object()


def groomer(name):
    k = MeshKit(name)
    for s in (-1, 1):
        k.box((s * 1.45, 0, 0.55), (0.95, 4.8, 0.95), P.BLACK, taper=(1, 0.86))
        for y in (-1.7, -0.6, 0.6, 1.7):
            k.tube([(s * 1.95, y, 0.55), (s * 1.0, y, 0.55)], 0.34, 7, P.METAL_D)
    k.box((0, -0.3, 1.35), (2.3, 4.2, 0.8), P.CORAL, jitter=0.02, shiny=True)
    k.box((0, 0.9, 2.25), (2.2, 1.9, 1.3), P.CORAL, taper=(0.86, 0.72), shiny=True)
    k.box((0, 1.62, 2.3), (1.9, 0.5, 0.85), P.NAVY, rot=(-20, 0, 0), shiny=True)
    for s in (-1, 1):
        k.box((s * 1.03, 0.95, 2.3), (0.08, 1.2, 0.7), P.NAVY, shiny=True)
    k.box((0, 3.3, 0.75), (4.4, 0.24, 1.2), P.YELLOW, rot=(12, 0, 0))
    k.box((0, -3.2, 0.35), (4.4, 1.1, 0.4), P.METAL_D)
    for s in (-0.7, 0.7):
        k.box((s, 0.9, 3.02), (0.34, 0.24, 0.2), P.GLOW_WARM, glow=True)
    k.snow(k.box((0, -1.5, 1.82), (2.1, 1.7, 0.18), P.SNOW), 0.5)
    return k.to_object()


def water_tower(name):
    k = MeshKit(name)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        k.tube([(math.cos(a) * 2.5, math.sin(a) * 2.5, -0.5), (math.cos(a) * 1.6, math.sin(a) * 1.6, 7.0)], 0.17, 5, P.WOOD_D)
    k.box((0, 0, 7.0), (4.2, 4.2, 0.3), P.WOOD_D)
    k.tube([(0, 0, 7.1), (0, 0, 10.4)], 2.0, 11, [P.WOOD, P.WOOD_D, P.WOOD], jitter=0.06)
    for z in (7.7, 8.8, 9.9):
        k.tube([(0, 0, z), (0, 0, z + 0.12)], 2.05, 11, P.METAL_D)
    k.snow(k.cone((0, 0, 10.4), 1.7, 2.4, 11, P.SNOW), 0.3)
    return k.to_object()


ASSETS = {"chalet_a": chalet("chalet_a", P.CORAL, [P.WOOD, P.WOOD_D]), "chalet_b": chalet("chalet_b", P.TEAL, [P.WOOD_L, P.WOOD]), "lodge": lodge, "patrol_hut": patrol,
          "mine": mine, "bridge": bridge, "container": container, "groomer": groomer, "water_tower": water_tower}
