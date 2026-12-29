"""Skis, snowboard, poles and small loose bits. Palette-indexed like the rider so graphics follow the outfit."""
import math
from mathutils import Vector
from lib.meshkit import MeshKit
from lib import palette as P


def _plank(k, half_len, rows, thick, slot_top, slot_side):
    """rows: [(y, half width, z lift)] tail to tip."""
    fs_top, fs_side = [], []
    v, n = [], len(rows)
    for y, w, z in rows:
        v += [(-w, y, z), (w, y, z), (w, y, z + thick), (-w, y, z + thick)]
    polys = []
    for i in range(n - 1):
        a, b = i * 4, i * 4 + 4
        polys += [(a + 3, a + 2, b + 2, b + 3), (a, b, b + 1, a + 1), (a + 1, b + 1, b + 2, a + 2), (a, a + 3, b + 3, b)]
    polys += [(0, 1, 2, 3), ((n - 1) * 4 + 3, (n - 1) * 4 + 2, (n - 1) * 4 + 1, (n - 1) * 4)]
    fs = k._add(v, polys, "ffffff")
    for i, f in enumerate(fs):
        side = i % 4 if i < (n - 1) * 4 else 2
        if side == 0:
            k.slot([f], slot_top, 1.0)
        elif side == 1:
            k.slot([f], 12, 0.9, shiny=True)
        else:
            k.slot([f], slot_side, 0.95)
    return fs


def ski(name):
    k = MeshKit(name)
    rows = [(-0.86, 0.028, 0.115), (-0.82, 0.050, 0.070), (-0.72, 0.062, 0.018), (-0.55, 0.061, 0.0), (-0.25, 0.052, 0.0), (0.0, 0.050, 0.0), (0.25, 0.052, 0.0),
            (0.58, 0.063, 0.0), (0.76, 0.066, 0.025), (0.88, 0.052, 0.090), (0.94, 0.026, 0.150)]
    fs = _plank(k, 0.9, rows, 0.022, 11, 14)
    for f in fs:  # graphic: accent tips and a mid chevron band
        c = f.calc_center_median()
        if f.normal.z > 0.5 and (c.y > 0.62 or c.y < -0.62):
            k.slot([f], 12)
    k.slot(k.box((0, 0.42, 0.0235), (0.085, 0.10, 0.004), "ffffff", shear=(0.0, 0.0), rot=(0, 0, 18)), 15)
    k.slot(k.box((0, -0.42, 0.0235), (0.085, 0.06, 0.004), "ffffff", rot=(0, 0, 18)), 12)
    k.slot(k.box((0, 0.175, 0.045), (0.082, 0.085, 0.055), "ffffff", taper=(0.8, 0.7)), 14)       # toe piece
    k.slot(k.box((0, -0.175, 0.050), (0.078, 0.100, 0.065), "ffffff", taper=(0.8, 0.7)), 14)      # heel piece
    k.slot(k.box((0, 0.0, 0.028), (0.070, 0.27, 0.016), "ffffff"), 13)
    return k.to_object()


def snowboard(name):
    k = MeshKit(name)
    rows = [(-0.79, 0.055, 0.120), (-0.765, 0.100, 0.090), (-0.70, 0.136, 0.045), (-0.60, 0.150, 0.010), (-0.45, 0.146, 0.0), (-0.20, 0.131, 0.0), (0.0, 0.127, 0.0),
            (0.20, 0.131, 0.0), (0.45, 0.146, 0.0), (0.60, 0.150, 0.010), (0.70, 0.136, 0.045), (0.765, 0.100, 0.090), (0.79, 0.055, 0.120)]
    fs = _plank(k, 0.8, rows, 0.020, 11, 14)
    for f in fs:
        c = f.calc_center_median()
        if f.normal.z > 0.5 and c.y > 0.45:
            k.slot([f], 12)
    # diagonal stripe graphic
    k.slot(k.box((0, 0.02, 0.0215), (0.31, 0.10, 0.004), "ffffff", rot=(0, 0, 24), taper=(0.80, 1)), 12)
    k.slot(k.box((0, -0.12, 0.0215), (0.30, 0.045, 0.004), "ffffff", rot=(0, 0, 24), taper=(0.80, 1)), 15)
    for y, a in ((0.26, 14), (-0.26, -10)):  # bindings
        k.at((0, y, 0), (0, 0, 0))
        k.slot(k.box((0, 0, 0.032), (0.27, 0.13, 0.028), "ffffff", rot=(0, 0, a)), 14)
        k.slot(k.box((-0.115, 0, 0.115), (0.030, 0.13, 0.16), "ffffff", rot=(0, 12, a), taper=(1, 0.75)), 14)
        k.slot(k.box((0.045, 0, 0.12), (0.05, 0.145, 0.03), "ffffff", rot=(0, 25, a)), 12)
        k.at()
    return k.to_object()


def pole(name):
    """Origin in the fist; the shaft runs down -Z."""
    k = MeshKit(name)
    k.slot(k.tube([(0, 0, 0.085), (0, 0, -0.075)], [0.021, 0.019], 6, "ffffff"), 14)
    k.slot(k.tube([(0, 0, -0.075), (0, 0, -0.98)], [0.0125, 0.0095], 5, "ffffff"), 12, 1.0, shiny=True)
    k.slot(k.tube([(0, 0, -0.90), (0, 0, -0.915)], 0.055, 8, "ffffff"), 14)
    k.slot(k.tube([(0, 0, 0.085), (0, 0, 0.098)], 0.026, 6, "ffffff"), 11)
    return k.to_object()


def snow_chunk(name):
    k = MeshKit(name)
    k.blob((0, 0, 0), (0.5, 0.46, 0.44), 1, [P.SNOW, P.SNOW_SHADE], rough=0.5, freq=1.3, jitter=0.02, seed=3.3)
    return k.to_object()


def sitter(name):
    """Static chairlift passenger with skis, seen from afar; the jacket takes the instance tint."""
    k = MeshKit(name)
    k.box((0, 0.0, 0.42), (0.40, 0.26, 0.56), P.CORAL, taper=(0.88, 0.85), tint=True)
    k.blob((0, 0.01, 0.86), (0.155, 0.165, 0.165), 1, P.NAVY)
    k.box((0, 0.135, 0.875), (0.20, 0.05, 0.08), P.BLACK)
    for s in (-1, 1):
        k.box((s * 0.10, 0.24, 0.16), (0.155, 0.48, 0.17), P.NAVY)
        k.box((s * 0.10, 0.45, -0.12), (0.13, 0.15, 0.46), P.NAVY)
        k.box((s * 0.10, 0.50, -0.38), (0.13, 0.28, 0.14), P.BLACK)
        k.box((s * 0.10, 0.56, -0.47), (0.10, 1.60, 0.03), P.YELLOW, rot=(-7, 0, 0))
        k.box((s * 0.24, 0.14, 0.42), (0.11, 0.30, 0.12), P.CORAL, rot=(-18, 0, 0), tint=True)
    return k.to_object()


ASSETS = {"ski": ski, "snowboard": snowboard, "pole": pole, "snow_chunk": snow_chunk, "sitter": sitter}
