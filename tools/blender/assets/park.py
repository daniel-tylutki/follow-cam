"""Rideable features. Shapes come from tools/mapgen/feature_defs.py, the same numbers the physics uses."""
import math
from mathutils import Vector
from lib.meshkit import MeshKit
from lib import palette as P
import feature_defs as fd


def _lin(a, b, n):
    return [a + (b - a) * i / (n - 1) for i in range(n)]


def kicker(shape, park, neon=False):
    """park: painted lip and edges; neon: the same edges as light strips for the night park."""
    d = fd.SHAPES[shape]

    def make(name):
        k = MeshKit(name)
        L, hw, b = d["L"], d["W"] / 2, d["berm"]
        lip = min(0.5, L * 0.09)
        us = _lin(0, L - lip, 6 + int(L / 2.2)) + [L]
        vs = [-(hw + b), -(hw + b * 0.62), -(hw + b * 0.3), -hw, -hw + 0.28, -hw * 0.45, 0, hw * 0.45, hw - 0.28, hw, hw + b * 0.3, hw + b * 0.62, hw + b]
        h = lambda u, v: fd.height(shape, min(u, L - 1e-6), v) + 0.025
        k.surface(h, us, vs, P.SNOW, 0.012)
        if park:
            k.bm.faces.ensure_lookup_table()
            for f in k.bm.faces:
                c = f.calc_center_median()
                if abs(c.x) < hw and c.y > L - lip:
                    if neon:
                        k.paint([f], P.GLOW_PINK, glow=True)
                    else:
                        k.paint([f], P.CORAL if int((c.x + hw) / (hw * 0.45)) % 2 == 0 else P.WHITE)
                elif hw - 0.28 < abs(c.x) < hw and c.y > L * 0.22:
                    k.paint([f], P.GLOW_CYAN if neon else P.BLUE, glow=neon)
        # wall under the lip
        top = [(v, L, h(L, v)) for v in vs]
        n = len(vs)
        v = top + [(x, L, -0.6) for x, _, _ in top]
        fs = k._add(v, [(i, i + 1, i + 1 + n, i + n) for i in range(n - 1)], P.NAVY if park else P.SNOW_SHADE, 0.03, fix=False)
        for f in fs:
            if f.normal.y < 0:
                f.normal_flip()
        if park:
            k.box((0, L + 0.03, d["H"] * 0.62), (d["W"] * 0.55, 0.05, d["H"] * 0.24), P.GLOW_WARM if neon else P.YELLOW, glow=neon)
        return k.to_object()
    return make


def roller(shape, park, neon=False):
    d = fd.SHAPES[shape]

    def make(name):
        k = MeshKit(name)
        hw, b = d["W"] / 2, d["berm"]
        vs = [-(hw + b), -(hw + b * 0.5), -hw, -hw * 0.5, 0, hw * 0.5, hw, hw + b * 0.5, hw + b]
        fs = k.surface(lambda u, v: fd.height(shape, u, v) + 0.02, _lin(0, d["L"], 13), vs, P.SNOW, 0.012)
        if park:
            k.paint([f for f in fs if abs(f.calc_center_median().y - d["L"] / 2) < d["L"] / 22 and abs(f.calc_center_median().x) < hw], P.GLOW_CYAN if neon else P.BLUE, glow=neon)
        return k.to_object()
    return make


def pipe(shape, neon=False):
    d = fd.SHAPES[shape]

    def make(name):
        k = MeshKit(name)
        F, hw = d["F"], fd.pipe_half_width(d)
        half = [0, F] + [F + (hw - F) * t for t in (0.22, 0.42, 0.60, 0.75, 0.87, 0.955, 1.0)] + [hw + 0.30, hw + d["deck"], hw + d["deck"] + d["berm"] * 0.33,
                                                                                               hw + d["deck"] + d["berm"] * 0.66, hw + d["deck"] + d["berm"]]
        vs = [-v for v in reversed(half[1:])] + half
        us = _lin(0, d["taper"], 6)[:-1] + _lin(d["taper"], d["L"] - 5, int(d["L"] / 7)) + _lin(d["L"] - 5, d["L"], 4)[1:]
        fs = k.surface(lambda u, v: fd.height(shape, u, v) + 0.03, us, vs, P.SNOW, 0.010)
        for f in fs:
            c = f.calc_center_median()
            a = abs(c.x)
            if F < a < hw:
                k.paint([f], [P.SNOW, P.SNOW_SHADE], 0.01)
            if hw < a < hw + 0.3 and d["taper"] * 0.8 < c.y < d["L"] - 4:
                k.paint([f], (P.GLOW_CYAN if c.x > 0 else P.GLOW_PINK) if neon else P.BLUE, glow=neon)
        return k.to_object()
    return make


def _posts(k, pts, step=2.6, w=0.09, color=P.METAL_D):
    L = pts[-1][0]
    n = max(2, int(round(L / step)) + 1)
    for i in range(n):
        u = 0.35 + (L - 0.7) * i / (n - 1)
        h = next(a[1] + (b[1] - a[1]) * (u - a[0]) / (b[0] - a[0]) for a, b in zip(pts, pts[1:]) if u <= b[0] + 1e-6)
        k.box((0, u, (h - 0.6) / 2), (w, w, h + 0.6), color)
        k.box((0, u, 0.02), (0.5, 0.26, 0.10), color)


def round_rail(kind):
    pts = fd.RAILS[kind]["pts"]

    def make(name):
        k = MeshKit(name)
        _posts(k, pts)
        k.tube([(0, u, h - 0.075) for u, h in pts], 0.078, 7, P.CORAL, jitter=0.02, tint=True)
        for u, h in (pts[0], pts[-1]):
            k.tube([(0, u - 0.03, h - 0.075), (0, u + 0.03, h - 0.075)], 0.11, 7, P.METAL_L, shiny=True)
        return k.to_object()
    return make


def box(kind):
    r = fd.RAILS[kind]
    pts, hw = r["pts"], r["half"]

    def make(name):
        k = MeshKit(name)
        for (u0, h0), (u1, h1) in zip(pts, pts[1:]):
            v = [(-hw, u0, h0 - 0.12), (hw, u0, h0 - 0.12), (hw, u1, h1 - 0.12), (-hw, u1, h1 - 0.12), (-hw, u0, h0), (hw, u0, h0), (hw, u1, h1), (-hw, u1, h1)]
            polys = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)]
            fs = k._add(v, polys, P.METAL_L, 0.01, shiny=True)
            k.paint([fs[4]], P.WHITE, 0.02, shiny=True)
            w2 = hw - 0.05
            v = [(-w2, u0, -0.5), (w2, u0, -0.5), (w2, u1, -0.5), (-w2, u1, -0.5), (-w2, u0, h0 - 0.12), (w2, u0, h0 - 0.12), (w2, u1, h1 - 0.12), (-w2, u1, h1 - 0.12)]
            k._add(v, polys, P.TEAL, 0.03, tint=True)
        n = int(pts[-1][0] // 2)
        for i in range(n):  # chevrons on the deck
            u = 1.0 + i * 2.0
            h = next(a[1] + (b[1] - a[1]) * (u - a[0]) / (b[0] - a[0]) for a, b in zip(pts, pts[1:]) if u <= b[0] + 1e-6)
            k.box((0, u, h + 0.004), (hw * 1.1, 0.22, 0.01), P.NAVY)
        return k.to_object()
    return make


def log(kind, r):
    pts = fd.RAILS[kind]["pts"]

    def make(name):
        k = MeshKit(name)
        L, h = pts[-1][0], pts[0][1]
        n = max(4, int(L / 2.5))
        ps = [(k.rng.uniform(-0.05, 0.05), L * i / n, h - r) for i in range(n + 1)]
        fs = k.tube(ps, [r * k.rng.uniform(0.94, 1.05) for _ in ps], 8, [P.TRUNK, P.TRUNK_D], jitter=0.05)
        k.snow(fs, 0.80)
        for y in (0, L):
            k.tube([(0, y - 0.012, h - r), (0, y + 0.012, h - r)], r * 0.86, 8, P.WOOD_L, jitter=0.03)
        for i in range(int(L / 4)):
            y, s = 2 + i * 4 + k.rng.uniform(-0.6, 0.6), k.rng.choice((-1, 1))
            k.tube([(0, y, h - r), (s * 0.75, y + 0.3, h - r + 0.10)], [0.09, 0.035], 5, P.TRUNK_D)
        for y in (0.9, L - 0.9):  # cradle
            k.tube([(-0.55, y, 0.12), (0.55, y, 0.12)], 0.20, 6, P.TRUNK_D, jitter=0.04)
            k.box((0, y, -0.2), (0.7, 0.4, 0.9 if h > 0.8 else 0.6), P.SNOW_SHADE)
        return k.to_object()
    return make


def handrail(name):
    k = MeshKit(name)
    pts = fd.RAILS["handrail"]["pts"]
    _posts(k, pts, 1.6, 0.07)
    k.tube([(0, u, h - 0.06) for u, h in pts], 0.062, 6, P.CORAL, tint=True)
    for i in range(12):  # timber stair treads beside the rail
        k.box((1.25, 0.4 + i * 0.75, 0.05 + 0.02 * (i % 2)), (1.9, 0.62, 0.22), [P.WOOD, P.WOOD_L], jitter=0.05)
        k.box((1.25, 0.4 + i * 0.75, 0.175 + 0.02 * (i % 2)), (1.8, 0.5, 0.05), P.SNOW)
    return k.to_object()


def trestle(name):
    k = MeshKit(name)
    (u0, h0), (u1, h1) = fd.RAILS["trestle"]["pts"]
    H = lambda u: h0 + (h1 - h0) * (u - u0) / (u1 - u0)
    n = 11
    for i in range(n):
        u = u0 + (u1 - u0) * i / (n - 1)
        h = H(u)
        for s in (-1, 1):
            k.tube([(s * 1.9, u, -3.0), (s * 0.62, u, h - 0.35)], 0.15, 5, [P.WOOD_D, P.TRUNK], jitter=0.05)
        k.box((0, u, h - 0.42), (2.2, 0.3, 0.26), P.WOOD_D, jitter=0.05)
        k.box((0, u, h * 0.42), (3.0, 0.16, 0.2), P.WOOD_D, jitter=0.05)
        if i < n - 1:
            s = 1 if i % 2 else -1
            nu = u0 + (u1 - u0) * (i + 1) / (n - 1)
            k.tube([(s * 1.5, u, 0.2), (s * 0.7, nu, H(nu) - 0.4)], 0.085, 4, P.TRUNK_D)
    for i in range(48):
        u = u0 + (u1 - u0) * (i + 0.5) / 48
        k.box((0, u, H(u) - 0.20), (1.9, 0.42, 0.12), [P.WOOD_D, P.TRUNK, P.WOOD], jitter=0.06)
    for s in (-0.55, 0.55):
        k.tube([(s, u0 - 0.4, H(u0) - 0.08), (s, u1 + 0.4, H(u1) - 0.08)], 0.085, 4, P.METAL, shiny=True, twist=math.pi / 4)
    return k.to_object()


ASSETS = {}
for _s in fd.KICKERS:
    ASSETS[_s + "_park"] = kicker(_s, True)
    ASSETS[_s + "_neon"] = kicker(_s, True, True)
    ASSETS[_s + "_natural"] = kicker(_s, False)
for _s in fd.RAMPS:
    ASSETS[_s + "_natural"] = kicker(_s, False)
for _s in fd.ROLLERS:
    ASSETS[_s + "_park"] = roller(_s, True)
    ASSETS[_s + "_neon"] = roller(_s, True, True)
    ASSETS[_s + "_natural"] = roller(_s, False)
for _s in fd.PIPES:
    ASSETS[_s + "_park"] = pipe(_s)
    ASSETS[_s + "_neon"] = pipe(_s, True)
for _r in ("rail_flat", "rail_long", "rail_kink", "rail_rainbow"):
    ASSETS[_r] = round_rail(_r)
for _r in ("box_flat", "box_wide", "box_arch"):
    ASSETS[_r] = box(_r)
ASSETS.update({"log": log("log", 0.33), "log_long": log("log_long", 0.42), "handrail": handrail, "trestle": trestle})
