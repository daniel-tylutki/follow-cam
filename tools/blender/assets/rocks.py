"""Boulders, spires, ice towers. Origin sits at snow level; bases go below it so they never float."""
from lib.meshkit import MeshKit
from lib import palette as P


def rock(r, sub, rough, seed, snow=0.70):
    def make(name):
        k = MeshKit(name)
        fs = k.blob((0, 0, r[2] * 0.42), r, sub, P.ROCK, rough=rough, freq=1.15, flat=-0.5, jitter=0.05, seed=seed)
        k.snow(fs, snow)
        return k.to_object()
    return make


def spire(name):
    k = MeshKit(name)
    for c, r, s in (((0, 0, 2.2), (1.25, 1.1, 3.6), 3.1), ((0.9, 0.5, 1.0), (0.8, 0.7, 2.1), 5.2), ((-0.8, -0.4, 0.8), (0.75, 0.8, 1.7), 8.4)):
        k.snow(k.blob(c, r, 1, P.ROCK, rough=0.75, freq=1.4, flat=-0.6, jitter=0.05, seed=s), 0.68)
    return k.to_object()


def serac(h, r, seed):
    def make(name):
        k = MeshKit(name)
        for i in range(3):
            q = k.rng.uniform(0.55, 1.0)
            fs = k.box((k.rng.uniform(-1, 1) * r * 0.45, k.rng.uniform(-1, 1) * r * 0.45, h * q * 0.5 - 0.6), (r * 1.25 * q, r * 1.1 * q, h * q + 1.2), P.ICE,
                       rot=(k.rng.uniform(-9, 9), k.rng.uniform(-9, 9), k.rng.uniform(0, 90)), taper=(0.72, 0.66), jitter=0.05, shiny=True)
            k.snow(fs, 0.6)
        return k.to_object()
    return make


def arch(name):
    """Natural rock arch big enough to ski through (opening ~11 m wide, 6 m high)."""
    k = MeshKit(name)
    rough_arch(k, 7.0, 7.4, 1.9, 3.1, P.ROCK, 0.6)
    for x, y, s in ((-9.4, 1.6, 1.7), (9.0, -1.5, 1.5), (7.6, 2.6, 1.1)):
        k.snow(k.blob((x, y, 0.3), (s, s * 0.9, s), 2, P.ROCK, rough=0.55, freq=1.2, flat=-0.6, jitter=0.05, seed=x), 0.66)
    return k.to_object()


def rough_arch(k, half, height, top, foot, color, snow, seg=8, steps=15, **kw):
    """A lumpy half hoop across x: `top` and `foot` are the thickness (radius) overhead and at the ground."""
    import math
    from mathutils import Vector, noise
    rings = []
    for i in range(steps):
        a = math.pi * (-0.07 + 1.14 * i / (steps - 1))
        m = Vector((math.cos(a) * half, 0, math.sin(a) * height - 0.4))
        out = Vector((math.cos(a), 0, math.sin(a)))
        r = top + (foot - top) * abs(math.cos(a)) ** 1.6
        ring = []
        for j in range(seg):
            b = 2 * math.pi * (j + 0.5 * (i % 2)) / seg
            w = 1.0 + 0.62 * noise.noise(Vector((i * 0.61, math.cos(b) * 1.3, math.sin(b) * 1.3 + half)))
            ring.append(m + out * math.cos(b) * r * w * 0.95 + Vector((0, math.sin(b) * r * w * 1.15, 0)))
        rings.append(ring)
    fs = k.loft(rings, color, jitter=0.06, **kw)
    k.snow(fs, snow)
    return fs


ASSETS = {
    "rock_a": rock((1.35, 1.1, 1.15), 2, 0.55, 1.7), "rock_b": rock((1.9, 1.7, 1.6), 2, 0.62, 4.1), "rock_c": rock((0.95, 0.85, 0.65), 1, 0.45, 7.7),
    "rock_a_far": rock((1.35, 1.1, 1.15), 1, 0.35, 1.7), "rock_b_far": rock((1.9, 1.7, 1.6), 1, 0.35, 4.1),
    "rock_spire": spire, "serac_a": serac(10.0, 3.4, 1), "serac_b": serac(6.0, 2.4, 2), "arch_rock": arch,
}
