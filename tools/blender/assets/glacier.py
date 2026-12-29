"""Pieces for the glacier map: the ice cave and the wreck of the mail plane."""
import math
from mathutils import Vector
from lib.meshkit import MeshKit
from lib import palette as P
from assets.rocks import rough_arch


def tunnel(length=14.0, half=8.4, height=8.2, n=13, seed=4):
    """One bay of an ice cave, open at both ends and at the floor. Both end rings match, so bays can be chained."""
    def make(name):
        k = MeshKit(name, seed)
        rows = 5
        off = [[k.rng.uniform(-0.75, 0.75) for _ in range(n)] for _ in range(rows - 1)]
        off.append(off[0])

        def ring(i, grow):
            y = -length / 2 + length * i / (rows - 1)
            out = []
            for j in range(n):
                a = math.pi * (-0.06 + 1.12 * j / (n - 1))
                r = 1.0 + (off[i][j] + grow) / half
                out.append((math.cos(a) * half * r, y, math.sin(a) * height * r - 0.6))
            return out
        for grow, inside in ((0.0, True), (2.3, False)):
            rs = [ring(i, grow) for i in range(rows)]
            v = [p for r in rs for p in r]
            polys = [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for i in range(rows - 1) for j in range(n - 1)]
            for f in k._add(v, polys, P.ICE, 0.07, fix=False, shiny=True):
                c = f.calc_center_median()
                out = Vector((c.x, 0, c.z - 1.0))
                if (f.normal.dot(out) > 0) == inside:
                    f.normal_flip()
                f.normal_update()
                if not inside and f.normal.z > 0.45:
                    k.paint([f], P.SNOW, 0.012)
                elif inside and c.z > height * 0.72 and k.rng.random() < 0.30:
                    k.paint([f], "d9f6ff", 0.02, glow=True)      # thin ice, daylight behind it
        for i in range(9):                                     # icicles
            a = math.radians(k.rng.uniform(35, 145))
            p = (math.cos(a) * half * 0.97, k.rng.uniform(-length / 2 + 0.6, length / 2 - 0.6), math.sin(a) * height * 0.97 - 0.6)
            k.cone(p, 1.0, k.rng.uniform(0.14, 0.30), 5, P.ICE, tip=(0, 0, -k.rng.uniform(0.9, 2.4)), jitter=0.05, shiny=True)
        return k.to_object()
    return make


def mouth(name):
    """Ragged portal that hides the open edge of the first and last bay."""
    k = MeshKit(name, 9)
    rough_arch(k, 9.8, 9.5, 1.5, 2.3, P.ICE, 0.55, shiny=True)
    for i in range(13):
        a = math.radians(24 + 11 * i)
        for y in (-0.9, 0.9):
            k.cone((math.cos(a) * 8.9, y, math.sin(a) * 8.6 - 0.4), 1.0, k.rng.uniform(0.16, 0.30), 5, P.ICE, tip=(0, 0, -k.rng.uniform(0.8, 2.6)), jitter=0.05, shiny=True)
    return k.to_object()


def plane(name):
    """Crashed mail plane. A rail to the game: it starts at the torn tail and runs along +Y to the nose
    (feature_defs.RAILS["wreck"]); the parts below are written nose-first and turned round here."""
    k = MeshKit(name)
    k.at((0, 6.7, 0), (0, 0, 180))
    prof = [(6.9, 0.98, 1.22), (4.0, 1.18, 1.10), (0.5, 1.25, 1.05), (-3.5, 1.25, 1.05), (-5.6, 1.02, 1.0), (-6.7, 0.55, 0.92), (-7.1, 0.12, 0.88)]
    rings = []
    for y, r, z in prof:
        rings.append([(math.cos(a) * r, y, z + math.sin(a) * r * 1.02) for a in (2 * math.pi * (i + 0.5) / 12 for i in range(12))])
    fs = k.loft(rings, P.WHITE, jitter=0.03, shiny=True)
    k.paint([f for f in fs if abs(f.calc_center_median().z - 1.35) < 0.22], P.CORAL, 0.02, shiny=True)
    k.paint([f for f in fs if f.calc_center_median().y > 6.8], P.BLACK)                                      # torn open tail end
    k.box((0, 0.0, 2.30), (0.20, 13.2, 0.14), P.METAL_L, shiny=True)                                         # spine
    for s in (-1, 1):
        for i in range(5):
            k.box((s * 1.19, 4.2 - i * 1.55, 1.62), (0.08, 0.52, 0.44), P.NAVY, shiny=True)
        k.box((s * 0.62, -5.75, 1.72), (0.62, 0.7, 0.44), P.NAVY, rot=(18, 0, s * -14), shiny=True)            # cockpit glass
    # one wing still on, the other gone
    k.prism([(1.3, 0.72), (9.4, 1.55), (9.4, 1.72), (1.3, 1.10)], -2.9, -0.5, P.WHITE, jitter=0.02, shiny=True)
    k.prism([(6.6, 1.27), (9.45, 1.54), (9.45, 1.74), (6.6, 1.50)], -2.95, -0.45, P.CORAL, jitter=0.02, shiny=True)
    k.prism([(-1.1, 0.72), (-2.7, 0.62), (-2.4, 0.92), (-2.9, 1.0), (-1.1, 1.10)], -2.9, -0.5, P.METAL, jitter=0.05)
    k.tube([(4.3, -1.0, 1.05), (4.3, -3.6, 1.0), (4.3, -4.1, 0.98)], [0.55, 0.52, 0.25], 9, P.CORAL, shiny=True)
    for a in (25, 145, 265):
        q = math.radians(a)
        k.box((4.3 + math.cos(q) * 0.75, -4.15, 0.98 + math.sin(q) * 0.75), (1.3, 0.06, 0.18), P.BLACK, rot=(0, -a, 0))
    for x, y, r in ((0.9, 1.5, 2.0), (-1.3, -1.0, 1.8), (-0.9, 4.6, 1.5), (0.8, -5.8, 1.4), (5.6, -1.2, 1.7)):
        k.blob((x, y, -0.25), (r, r * 1.5, 0.85), 2, P.SNOW, rough=0.3, flat=-0.5, jitter=0.012, seed=x + y)
    k.at()
    return k.to_object()


def plane_tail(name):
    """The tail section, a few metres away from the rest."""
    k = MeshKit(name)
    k.at((0, 0, 0.5), (14, 24, 0))
    fs = k.tube([(0, -2.2, 0.4), (0, 1.0, 0.55), (0, 3.0, 0.8)], [0.95, 0.62, 0.22], 10, P.WHITE, jitter=0.03, shiny=True)
    k.paint([f for f in fs if f.calc_center_median().y < -2.1], P.BLACK)
    k.prism([(1.2, 0.9), (3.0, 1.0), (3.3, 3.1), (2.5, 3.1)], -0.07, 0.07, P.CORAL, axis="x", shiny=True)
    k.prism([(-2.6, 0.72), (2.6, 0.72), (2.6, 0.82), (-2.6, 0.82)], 2.0, 2.9, P.WHITE, shiny=True)
    k.at()
    k.blob((0.2, -1.2, -0.1), (1.9, 2.0, 0.8), 2, P.SNOW, rough=0.3, flat=-0.5, jitter=0.012)
    return k.to_object()


ASSETS = {"ice_tunnel": tunnel(), "ice_mouth": mouth, "wreck": plane, "wreck_tail": plane_tail}
