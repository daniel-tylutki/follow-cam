"""Conifers, larch and dead trees, each with a cheap *_far version for distance."""
import math
from mathutils import Vector
from lib.meshkit import MeshKit
from lib import palette as P


def _layer(k, z, h, r, seg, greens, snow, droop=0.10, lean=(0, 0)):
    """One skirt of branches: tip -> mid ring -> outer ring -> underside."""
    a0 = k.rng.uniform(0, 6.28)
    tip = Vector((lean[0], lean[1], z + h))
    mid, out = [], []
    for i in range(seg):
        a = a0 + 2 * math.pi * i / seg
        w = 1 + k.rng.uniform(-0.13, 0.13)
        mid.append(Vector((math.cos(a) * r * 0.50 * w, math.sin(a) * r * 0.50 * w, z + h * 0.44)))
        zz = z - r * droop * (1 if i % 2 else 0.2) + k.rng.uniform(-0.05, 0.05)
        out.append(Vector((math.cos(a) * r * w, math.sin(a) * r * w, zz)))
    v = [tip] + mid + out + [Vector((0, 0, z + h * 0.16))]
    n = seg
    top = [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)]
    low = []
    for i in range(n):
        a, b = 1 + i, 1 + (i + 1) % n
        low += [(a, a + n, b + n), (a, b + n, b)]
    under = [(1 + n + (i + 1) % n, 1 + n + i, 1 + 2 * n) for i in range(n)]
    fs = k._add(v, top + low + under, greens[1:3], 0.05)
    k.paint([f for f in fs[:n] if k.rng.random() < snow], P.SNOW, 0.012)
    k.paint([f for f in fs[n:3 * n] if k.rng.random() < snow * 0.42], [P.SNOW, P.SNOW_SHADE], 0.012)
    k.paint(fs[3 * n:], greens[0], 0.03)


def _trunk(k, h, r, color=P.TRUNK):
    k.tube([(0, 0, -0.4), (0, 0, h)], [r * 1.25, r * 0.8], 5, color, cap=False, jitter=0.06)


def pine(h, r, layers, seg, snow, greens=P.PINE):
    def make(name):
        k = MeshKit(name)
        _trunk(k, h * 0.3, r * 0.10)
        z0 = h * 0.13
        for i in range(layers):
            t = i / layers
            lh = (h - z0) / layers * 1.75
            _layer(k, z0 + (h - z0) * t * 0.93, lh, r * (1 - t) ** 0.85 + 0.12, seg if i < layers - 1 else max(5, seg - 1), greens, snow)
        return k.to_object()
    return make


def far(h, r, greens, snow=0.5):
    def make(name):
        k = MeshKit(name)
        for z, hh, rr in ((h * 0.10, h * 0.62, r), (h * 0.42, h * 0.58, r * 0.66)):
            fs = k.cone((0, 0, z), hh, rr, 5, greens[1:3], wob=0.08, cap=False, jitter=0.05)
            k.paint([f for f in fs if k.rng.random() < snow], P.SNOW_SHADE, 0.02)
        return k.to_object()
    return make


def dead(name):
    k = MeshKit(name)
    k.tube([(0, 0, -0.4), (0.1, 0, 2.6), (-0.05, 0.1, 5.0), (0.1, 0, 7.2)], [0.27, 0.2, 0.13, 0.03], 5, P.DEAD, jitter=0.05)
    for z, a, l in ((2.2, 0.4, 1.5), (3.1, 2.6, 1.7), (4.0, 4.4, 1.3), (4.8, 1.3, 1.0), (5.6, 3.5, 0.8)):
        d = Vector((math.cos(a), math.sin(a), 0.35))
        p = Vector((0, 0, z))
        fs = k.tube([p, p + d * l * 0.6, p + d * l + Vector((0, 0, 0.25))], [0.09, 0.06, 0.015], 4, P.DEAD, jitter=0.05)
        k.snow(fs, 0.5)
    return k.to_object()


def dead_far(name):
    k = MeshKit(name)
    k.tube([(0, 0, 0), (0, 0, 7.0)], [0.25, 0.04], 3, P.DEAD[0], cap=False)
    return k.to_object()


ASSETS = {
    "pine_tall": pine(11.0, 2.15, 5, 7, 0.55), "pine_wide": pine(8.4, 2.6, 4, 8, 0.5), "pine_young": pine(4.0, 1.25, 3, 6, 0.45),
    "pine_snow": pine(9.2, 2.1, 4, 7, 0.95), "tree_dead": dead, "larch": pine(9.0, 1.95, 5, 7, 0.16, P.LARCH),
    "pine_tall_far": far(11.0, 2.15, P.PINE), "pine_wide_far": far(8.4, 2.6, P.PINE), "pine_young_far": far(4.0, 1.25, P.PINE),
    "pine_snow_far": far(9.2, 2.1, P.PINE, 0.95), "tree_dead_far": dead_far, "larch_far": far(9.0, 1.95, P.LARCH, 0.1),
}
