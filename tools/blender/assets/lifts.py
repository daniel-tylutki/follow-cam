"""Chairlift parts: station, a 1 m pole that is stretched to the tower height, cross arm and chair."""
import math
from lib.meshkit import MeshKit
from lib import palette as P


def station(name):
    k = MeshKit(name)
    # machinery hall on legs; front (+Y) is where chairs leave
    k.box((0, 0.2, 5.35), (6.2, 10.4, 1.5), P.CORAL, taper=(0.9, 0.94), jitter=0.02)
    k.box((0, 0.2, 4.72), (6.5, 10.8, 0.26), P.WHITE)
    k.snow(k.box((0, 0, 6.22), (8.4, 11.8, 0.36), P.SNOW, taper=(0.93, 0.95)), 0.5)
    k.box((0, 0, 6.0), (9.0, 12.3, 0.14), P.METAL_D)
    for x in (-3.4, 3.4):
        k.box((x, 4.4, 2.2), (0.6, 0.6, 5.4), P.METAL, jitter=0.02)
    k.box((0, -4.2, 2.2), (1.3, 1.3, 5.4), P.METAL, jitter=0.02)
    k.tube([(0, 0.6, 4.15), (0, 0.6, 4.45)], 3.0, 14, P.METAL_D)       # bullwheel
    k.tube([(0, 0.6, 4.10), (0, 0.6, 4.50)], 0.7, 8, P.YELLOW)
    k.box((4.6, -3.6, 1.35), (2.2, 2.6, 2.9), P.WOOD, jitter=0.04)       # operator hut
    k.snow(k.box((4.6, -3.6, 2.98), (2.8, 3.2, 0.36), P.SNOW, taper=(0.9, 0.9)), 0.5)
    k.box((4.6, -2.27, 1.75), (1.5, 0.06, 0.9), P.GLOW_WARM, glow=True)
    k.box((3.48, -3.6, 1.75), (0.06, 1.6, 0.9), P.GLOW_WARM, glow=True)
    for y in (5.46,):
        k.box((0, y, 5.4), (3.4, 0.08, 0.72), P.NAVY)
        for x in (-1.1, -0.35, 0.4, 1.1):
            k.box((x, y + 0.06, 5.4), (0.42, 0.05, 0.36), P.WHITE)
    return k.to_object()


def pole(name):
    k = MeshKit(name)
    k.tube([(0, 0, -0.12), (0, 0, 1.0)], [0.50, 0.34], 8, P.METAL, cap=False, jitter=0.015)
    return k.to_object()


def head(name):
    """Origin at the cable height; the cables run 3 m either side."""
    k = MeshKit(name)
    k.box((0, 0, 0.18), (6.6, 0.42, 0.40), P.METAL, jitter=0.02)
    k.box((0, 0, -0.35), (0.62, 0.62, 1.1), P.METAL_D)
    for s in (-1, 1):
        k.box((s * 3.0, 0, 0.02), (0.22, 2.7, 0.24), P.YELLOW)
        for y in (-1.05, -0.35, 0.35, 1.05):
            k.tube([(s * 3.0 - 0.13, y, -0.12), (s * 3.0 + 0.13, y, -0.12)], 0.19, 7, P.BLACK)
    k.snow(k.box((0, 0, 0.45), (6.4, 0.44, 0.16), P.SNOW), 0.5)
    k.box((0, 0.24, -1.4), (0.9, 0.05, 0.9), P.WHITE)
    k.box((0, 0.28, -1.4), (0.5, 0.05, 0.16), P.CORAL)
    return k.to_object()


def chair(name):
    """Origin at the cable grip; riders sit 2.75 m below facing +Y."""
    k = MeshKit(name)
    k.box((0, 0, 0.0), (0.16, 0.5, 0.2), P.METAL_D)
    k.tube([(0, 0, 0), (0, -0.25, -1.0), (0, -0.30, -1.55)], 0.055, 5, P.METAL_D)
    k.tube([(-1.15, -0.30, -1.55), (1.15, -0.30, -1.55)], 0.055, 5, P.METAL_D)
    for s in (-1.15, 1.15):
        k.tube([(s, -0.30, -1.55), (s, -0.34, -2.55), (s, 0.45, -2.85)], 0.045, 5, P.METAL_D)
    k.box((0, 0.08, -2.80), (2.2, 0.62, 0.12), P.TEAL, rot=(8, 0, 0))
    k.box((0, -0.30, -2.35), (2.2, 0.12, 0.74), P.TEAL, rot=(-8, 0, 0))
    k.tube([(-1.1, 0.42, -2.28), (1.1, 0.42, -2.28)], 0.04, 5, P.YELLOW)
    k.snow(k.box((0, 0.08, -2.72), (2.0, 0.5, 0.05), P.SNOW), 0.5)
    return k.to_object()


ASSETS = {"station": station, "tower_pole": pole, "tower_head": head, "chair": chair}
