"""Set dressing, race gates, pickups and markers."""
import math
from mathutils import Vector
from lib.meshkit import MeshKit
from lib import palette as P


def flag(name):
    k = MeshKit(name)
    k.tube([(0, 0, -0.3), (0, 0, 4.4)], 0.05, 5, P.METAL)
    k.prism([(0, 4.3), (1.5, 3.95), (0, 3.4)], -0.02, 0.02, P.CORAL)
    k.prism([(0, 3.95), (0.75, 3.86), (0, 3.7)], -0.03, 0.03, P.WHITE)
    return k.to_object()


def banner(name):
    k = MeshKit(name)
    k.tube([(0, 0, -0.3), (0, 0, 3.9), (0.45, 0, 4.3), (0.85, 0, 4.2)], 0.035, 5, P.METAL_D)
    k.prism([(0.05, 0.9), (0.85, 1.05), (0.85, 4.12), (0.45, 4.22), (0.05, 3.8)], -0.02, 0.02, P.BLUE, tint=True)
    k.prism([(0.05, 2.0), (0.85, 2.3), (0.85, 2.9), (0.05, 2.6)], -0.03, 0.03, P.WHITE)
    return k.to_object()


def arch(width, height, main, accent):
    def make(name):
        k = MeshKit(name)
        w = width / 2
        for s in (-1, 1):
            k.box((s * w, 0, height / 2 - 0.3), (0.9, 0.9, height + 0.6), main, taper=(0.86, 0.86), jitter=0.02)
            k.box((s * w, 0, 0.35), (1.2, 1.2, 0.9), P.NAVY)
            for i in range(3):
                k.box((s * w, 0.0, 1.5 + i * 1.1), (0.95, 0.95, 0.22), accent)
        k.box((0, 0, height + 0.25), (width + 1.1, 0.85, 1.3), main, jitter=0.02)
        k.snow(k.box((0, 0, height + 0.98), (width + 1.0, 0.8, 0.2), P.SNOW), 0.5)
        n = int(width / 0.9)
        for s in (-1, 1):
            for i in range(n):
                for j in range(2):
                    if (i + j) % 2 == 0:
                        k.box((-width / 2 + 0.55 + i * (width - 0.5) / n, s * 0.44, height - 0.02 + j * 0.45), ((width - 0.5) / n, 0.04, 0.45), accent)
        return k.to_object()
    return make


def fence(name):
    k = MeshKit(name)
    for x in (-3, 0, 3):
        k.tube([(x, 0, -0.4), (x, 0, 1.15)], 0.045, 5, P.METAL_D)
    for z in (0.25, 0.55, 0.85, 1.02):
        k.box((0, 0, z), (6.0, 0.03, 0.10), P.ORANGE, jitter=0.03)
    for i in range(12):
        k.box((-2.75 + i * 0.5, 0, 0.62), (0.05, 0.025, 0.85), P.ORANGE)
    return k.to_object()


def bench(name):
    k = MeshKit(name)
    k.box((0, 0, 0.45), (1.8, 0.45, 0.10), P.WOOD_L)
    for x in (-0.7, 0.7):
        k.box((x, 0, 0.2), (0.12, 0.4, 0.45), P.WOOD_D)
    k.box((0, 0, 0.51), (1.6, 0.36, 0.03), P.SNOW)
    return k.to_object()


def picnic(name):
    k = MeshKit(name)
    k.box((0, 0, 0.78), (0.9, 2.2, 0.10), P.WOOD_L, jitter=0.03)
    for s in (-1, 1):
        k.box((s * 0.78, 0, 0.44), (0.32, 2.1, 0.08), P.WOOD)
        k.box((0, s * 0.75, 0.38), (1.7, 0.12, 0.80), P.WOOD_D, taper=(0.45, 1))
    k.box((0, 0.3, 0.84), (0.7, 1.4, 0.03), P.SNOW)
    return k.to_object()


def campfire(name):
    k = MeshKit(name)
    for i in range(7):
        a = i * 2 * math.pi / 7
        k.blob((math.cos(a) * 0.55, math.sin(a) * 0.55, 0.05), (0.2, 0.18, 0.16), 1, P.ROCK, rough=0.3, seed=i, jitter=0.05)
    for i in range(4):
        a = i * math.pi / 2 + 0.4
        k.tube([(math.cos(a) * 0.42, math.sin(a) * 0.42, 0.05), (0, 0, 0.42)], 0.07, 5, P.TRUNK)
    k.cone((0, 0, 0.12), 0.85, 0.26, 6, "ff8a3c", wob=0.2, glow=True)
    k.cone((0.04, 0.02, 0.12), 0.55, 0.17, 6, "ffe08a", wob=0.2, glow=True)
    return k.to_object()


def snowman(name):
    k = MeshKit(name)
    k.blob((0, 0, 0.5), (0.68, 0.68, 0.62), 2, P.SNOW, rough=0.06, jitter=0.01)
    k.blob((0, 0, 1.25), (0.46, 0.46, 0.44), 2, P.SNOW, rough=0.06, jitter=0.01)
    k.blob((0, 0, 1.82), (0.32, 0.32, 0.31), 2, P.SNOW, rough=0.05, jitter=0.01)
    k.cone((0, 0.28, 1.82), 0.4, 0.07, 5, P.ORANGE, tip=(0, 0.42, -0.02))
    for x in (-0.11, 0.11):
        k.box((x, 0.29, 1.93), (0.06, 0.05, 0.06), P.BLACK)
    for z in (1.12, 1.32):
        k.box((0, 0.44, z), (0.07, 0.05, 0.07), P.BLACK)
    k.tube([(0, 0, 1.52), (0, 0, 1.64)], 0.36, 8, P.CORAL)
    k.box((0.2, 0.34, 1.35), (0.16, 0.08, 0.5), P.CORAL, rot=(0, 8, 0))
    for s in (-1, 1):
        k.tube([(s * 0.4, 0, 1.3), (s * 1.0, 0.1, 1.65)], 0.03, 4, P.TRUNK_D)
    k.tube([(0, 0, 2.05), (0, 0, 2.12)], 0.42, 9, P.NAVY)
    k.tube([(0, 0, 2.1), (0, 0, 2.5)], 0.25, 9, P.NAVY)
    return k.to_object()


def crate(name):
    k = MeshKit(name)
    k.box((0, 0, 0.5), (1.1, 1.1, 1.1), P.WOOD_L, jitter=0.03)
    for s in (-1, 1):
        k.box((s * 0.52, 0, 0.5), (0.12, 1.2, 1.18), P.WOOD_D)
    k.box((0, 0, 1.07), (0.9, 0.9, 0.05), P.SNOW)
    return k.to_object()


def billboard(name):
    k = MeshKit(name)
    for x in (-2.6, 2.6):
        k.tube([(x, 0, -0.5), (x, 0, 5.2)], 0.14, 6, P.METAL_D)
    k.box((0, 0, 3.7), (6.4, 0.2, 2.8), P.NAVY)
    k.box((0, 0.13, 3.7), (6.0, 0.05, 2.4), P.CORAL)
    k.prism([(-2.6, 2.7), (-0.6, 4.6), (0.3, 3.7), (1.0, 4.3), (2.6, 2.7)], 0.16, 0.20, P.WHITE)
    k.snow(k.box((0, 0, 5.15), (6.3, 0.3, 0.14), P.SNOW), 0.5)
    return k.to_object()


def snow_gun(name):
    k = MeshKit(name)
    k.box((0, 0, 0.15), (1.5, 1.7, 0.25), P.METAL_D)
    k.tube([(0, 0, 0.2), (0, 0, 1.9)], 0.14, 6, P.METAL)
    k.tube([(0, -0.55, 2.1), (0, 0.1, 2.35), (0, 0.85, 2.65)], [0.52, 0.60, 0.50], 11, P.YELLOW, shiny=True)
    k.tube([(0, 0.84, 2.645), (0, 0.90, 2.67)], 0.43, 11, P.BLACK)
    k.tube([(0, 0.78, 2.62), (0, 0.88, 2.66)], 0.56, 11, P.METAL_D, cap=False)
    return k.to_object()


def lamp(name):
    k = MeshKit(name)
    k.tube([(0, 0, -0.4), (0, 0, 4.4)], [0.10, 0.06], 6, P.NAVY)
    k.box((0, 0, 4.75), (0.42, 0.42, 0.62), P.GLOW_WARM, taper=(1.25, 1.25), glow=True)
    k.cone((0, 0, 5.05), 0.36, 0.44, 4, P.NAVY)
    k.snow(k.cone((0, 0, 5.13), 0.34, 0.38, 4, P.SNOW), 0.2)
    k.box((0, 0, 4.42), (0.36, 0.36, 0.08), P.NAVY)
    return k.to_object()


def flood(name):
    """Park floodlight, 13 m; the lit side faces +Y."""
    k = MeshKit(name)
    k.tube([(0, 0, -0.6), (0, 0, 12.6)], [0.30, 0.16], 7, P.METAL_D)
    k.box((0, 0.1, 12.9), (4.4, 0.35, 1.9), P.METAL_D, rot=(-28, 0, 0))
    for x in (-1.45, 0, 1.45):
        for z in (-0.42, 0.42):
            c = Vector((x, 0.30 + z * 0.47, 12.86 + z * 0.88 - 0.05))
            k.box(c, (1.15, 0.12, 0.70), "e8f4ff", rot=(-28, 0, 0), glow=True)
    return k.to_object()


def sign_post(name):
    k = MeshKit(name)
    k.tube([(0, 0, -0.4), (0, 0, 2.5)], 0.045, 5, P.ORANGE)
    k.tube([(0, 0, 1.6), (0, 0, 1.95)], 0.06, 5, P.BLACK)
    k.tube([(0, 0, 2.45), (0, 0, 2.60)], 0.16, 8, P.ORANGE)
    return k.to_object()


def trail_sign(name):
    k = MeshKit(name)
    k.tube([(0, 0, -0.4), (0, 0, 3.0)], 0.10, 6, P.WOOD_D)
    for z, s, c in ((2.55, 1, P.BLUE), (2.05, -1, P.CORAL), (1.55, 1, P.BLACK)):
        o = [(-0.75 * s, z - 0.19), (0.62 * s, z - 0.19), (0.92 * s, z), (0.62 * s, z + 0.19), (-0.75 * s, z + 0.19)]
        for y in (0.10,):
            k.prism(o, y - 0.04, y + 0.04, P.WOOD_L)
            k.prism([(-0.62 * s, z - 0.10), (-0.42 * s, z - 0.10), (-0.42 * s, z + 0.10), (-0.62 * s, z + 0.10)], y + 0.05, y + 0.07, c)
            k.box((0.10 * s, y + 0.06, z), (0.75, 0.02, 0.07), P.WHITE)
    k.snow(k.box((0, 0.05, 3.02), (0.34, 0.34, 0.14), P.SNOW), 0.4)
    return k.to_object()


def ski_rack(name):
    k = MeshKit(name)
    for x in (-1.4, 1.4):
        k.box((x, 0, 0.5), (0.10, 0.6, 1.1), P.WOOD_D)
    k.box((0, 0, 0.98), (2.9, 0.10, 0.12), P.WOOD_L)
    for i, c in enumerate((P.CORAL, P.TEAL, P.YELLOW, P.BLUE, P.PINK)):
        k.box((-1.0 + i * 0.5, 0.12, 0.88), (0.11, 0.03, 1.85), c, rot=(-9, 0, 0), shiny=True)
        k.box((-0.86 + i * 0.5, 0.12, 0.88), (0.11, 0.03, 1.85), c, rot=(-9, 0, 0), shiny=True)
    return k.to_object()


def tent(name):
    k = MeshKit(name)
    k.prism([(-1.5, 0), (1.5, 0), (0, 1.7)], -1.7, 1.7, P.ORANGE, jitter=0.03)
    k.prism([(-0.55, 0.02), (0.55, 0.02), (0, 1.15)], 1.71, 1.74, P.NAVY)
    k.prism([(-1.62, -0.05), (0, 1.82), (1.62, -0.05), (0, 1.74)], -0.9, 0.9, P.YELLOW)
    return k.to_object()


def ice_hut(name):
    k = MeshKit(name)
    k.box((0, 0, 1.0), (2.2, 2.4, 2.0), P.TEAL, jitter=0.03)
    for s in (-1, 1):
        k.prism([(-1.1, 2.0), (1.1, 2.0), (0, 2.45)], s * 1.15 - 0.05, s * 1.15 + 0.05, P.TEAL)
        k.prism([(0, 2.72), (s * 1.35, 1.95), (s * 1.35, 1.78), (0, 2.5)], -1.45, 1.45, P.SNOW, jitter=0.01)
    k.box((0.0, 1.21, 0.95), (0.8, 0.06, 1.6), P.WOOD_L)
    k.box((-1.11, 0, 1.25), (0.05, 0.8, 0.6), P.GLOW_WARM, glow=True)
    k.box((1.11, 0, 1.25), (0.05, 0.8, 0.6), P.GLOW_WARM, glow=True)
    k.tube([(0.6, -0.6, 2.0), (0.6, -0.6, 3.2)], 0.10, 6, P.METAL_D)
    return k.to_object()


def dock(name):
    k = MeshKit(name)
    for i in range(18):
        k.box((0, -6.6 + i * 0.78, 0.44), (3.0, 0.68, 0.12), [P.WOOD, P.WOOD_L, P.WOOD_D], jitter=0.05)
    k.box((0, 0, 0.52), (2.4, 13.4, 0.05), P.SNOW)
    for s in (-1, 1):
        for y in (-6, -2, 2, 6):
            k.tube([(s * 1.4, y, -1.2), (s * 1.4, y, 0.95)], 0.13, 6, P.TRUNK_D)
    return k.to_object()


def gate(color):
    """Slalom gate: two flexible poles with a panel; placed as a pair by the mission code."""
    def make(name):
        k = MeshKit(name)
        for x in (-0.45, 0.45):
            k.tube([(x, 0, -0.3), (x, 0, 1.95)], 0.040, 5, color)
        k.box((0, 0, 1.35), (0.92, 0.03, 0.62), color)
        k.box((0, 0, 1.35), (0.40, 0.04, 0.24), P.WHITE)
        return k.to_object()
    return make


def beacon(name):
    """Mission marker: floating chevron diamond over a ground ring."""
    k = MeshKit(name)
    k.blob((0, 0, 0), (0.62, 0.62, 0.95), 1, P.YELLOW, glow=True)
    return k.to_object()


def ring(name):
    k = MeshKit(name)
    n = 28
    for i in range(n):
        a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 0.72) / n
        v = [(math.cos(a) * r, math.sin(a) * r, 0.0) for a in (a0, a1) for r in (0.90, 1.0)]
        k._add(v, [(0, 1, 3, 2)], P.WHITE, fix=False, glow=True)
    return k.to_object()


def arrow(name):
    """Flat chevron pointing along +Y, used for landing and route hints."""
    k = MeshKit(name)
    k._add([(-0.7, -0.5, 0), (0, 0.5, 0), (0.7, -0.5, 0), (0.7, -0.05, 0), (0, 0.95, 0), (-0.7, -0.05, 0)], [(0, 1, 4, 5), (1, 2, 3, 4)], P.WHITE, fix=False, glow=True)
    return k.to_object()


def film_reel(name):
    """Collectible: a chunky 16 mm film reel."""
    k = MeshKit(name)
    for y in (-0.13, 0.13):
        k.tube([(0, y - 0.025, 0), (0, y + 0.025, 0)], 0.62, 14, P.YELLOW, shiny=True)
        for i in range(5):
            a = i * 2 * math.pi / 5
            s = 1 if y > 0 else -1
            k.tube([(math.cos(a) * 0.36, y + s * 0.026, math.sin(a) * 0.36), (math.cos(a) * 0.36, y + s * 0.035, math.sin(a) * 0.36)], 0.13, 8, P.NAVY)
        s = 1 if y > 0 else -1
        k.tube([(0, y + s * 0.02, 0), (0, y + s * 0.05, 0)], 0.10, 8, P.CORAL)
    k.tube([(0, -0.11, 0), (0, 0.11, 0)], 0.50, 14, P.BLACK)
    k.box((0.42, 0, -0.62), (0.75, 0.2, 0.03), P.BLACK, rot=(0, 14, 0))
    return k.to_object()


def marker(name):
    k = MeshKit(name)
    k.tube([(0, 0, -0.3), (0, 0, 2.1)], 0.035, 5, P.WHITE)
    k.prism([(0, 2.05), (0.95, 1.72), (0, 1.4)], -0.015, 0.015, P.PINK, glow=True)
    return k.to_object()


def bird(name):
    k = MeshKit(name)
    k._add([(0, 0.35, 0), (0, -0.35, 0), (0.75, -0.05, 0.12), (-0.75, -0.05, 0.12)], [(0, 1, 2), (1, 0, 3)], P.BLACK, fix=False)
    return k.to_object()


ASSETS = {
    "flag": flag, "banner": banner, "start_arch": arch(10.4, 4.8, P.BLUE, P.WHITE), "finish_arch": arch(16.0, 6.0, P.CORAL, P.WHITE), "fence": fence, "bench": bench,
    "picnic_table": picnic, "campfire": campfire, "snowman": snowman, "crate": crate, "billboard": billboard, "snow_gun": snow_gun, "lamp_post": lamp,
    "flood_light": flood, "sign_post": sign_post, "trail_sign": trail_sign, "ski_rack": ski_rack, "tent": tent, "ice_hut": ice_hut, "dock": dock,
    "gate_red": gate(P.CORAL), "gate_blue": gate(P.BLUE), "beacon": beacon, "ring": ring, "arrow": arrow, "film_reel": film_reel, "marker": marker, "bird": bird,
}
