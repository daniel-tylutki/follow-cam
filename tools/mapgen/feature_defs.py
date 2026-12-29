"""Single source of truth for rideable feature shapes.

Shared by the map generator (placement, pads), the Blender builders (meshes) and, through the exported
map JSON, by physics/surface_patch.gd. Every profile is a height ABOVE the terrain at local (u, v):
u runs downhill from the start edge (0) to the lip (L); v is lateral, right positive.
"""
import math

KICKERS = {
    # name: length, width, height, profile power, side berm width, deck hump height, flat gap, landing length
    "kicker_xs": dict(L=3.6, W=3.0, H=0.55, p=1.35, berm=0.8, deck=0.0, gap=0.0, land=0.0),
    "kicker_s": dict(L=7.0, W=5.0, H=1.35, p=1.6, berm=1.4, deck=0.7, gap=7.0, land=16.0),
    "kicker_m": dict(L=11.0, W=7.0, H=2.45, p=1.7, berm=2.0, deck=1.4, gap=12.0, land=24.0),
    "kicker_l": dict(L=15.0, W=8.5, H=3.9, p=1.8, berm=2.6, deck=2.2, gap=18.0, land=34.0),
    "kicker_xl": dict(L=20.0, W=10.0, H=5.8, p=1.9, berm=3.2, deck=3.2, gap=27.0, land=46.0),
}
RAMPS = {
    # a snow drift leading up to something rideable: straight, without a lip that throws people over it
    "drift": dict(L=18.0, W=3.4, H=2.35, p=1.0, berm=3.0, deck=0.0, gap=0.0, land=0.0),
}
ROLLERS = {
    "roller_s": dict(L=9.0, W=9.0, H=0.9, berm=2.5),
    "roller_m": dict(L=14.0, W=12.0, H=1.6, berm=3.0),
}
PIPES = {
    # flat half width, transition radius, wall height, deck width, outer berm, taper at the entrance
    "halfpipe": dict(L=132.0, F=3.6, R=6.2, H=5.4, deck=3.0, berm=9.0, taper=14.0),
    "minipipe": dict(L=84.0, F=2.6, R=4.0, H=3.2, deck=2.2, berm=6.0, taper=10.0),
}
SHAPES = {}
SHAPES.update({k: dict(kind="kicker", **v) for k, v in KICKERS.items()})
SHAPES.update({k: dict(kind="kicker", **v) for k, v in RAMPS.items()})
SHAPES.update({k: dict(kind="roller", **v) for k, v in ROLLERS.items()})
SHAPES.update({k: dict(kind="pipe", **v) for k, v in PIPES.items()})


def _ss(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3.0 - 2.0 * t)


def pipe_half_width(d):
    """Distance from the centre line to the coping."""
    return d["F"] + math.sqrt(max(0.0, d["R"] ** 2 - (d["R"] - d["H"]) ** 2))


def height(name, u, v):
    d = SHAPES[name]
    a = abs(v)
    if u < 0.0 or u > d["L"]:
        return 0.0
    if d["kind"] == "kicker":
        side = 1.0 - _ss(d["W"] * 0.5, d["W"] * 0.5 + d["berm"], a)
        return d["H"] * (u / d["L"]) ** d["p"] * side
    if d["kind"] == "roller":
        side = 1.0 - _ss(d["W"] * 0.5, d["W"] * 0.5 + d["berm"], a)
        return d["H"] * math.sin(math.pi * u / d["L"]) ** 2 * side
    hw = pipe_half_width(d)
    tap = _ss(0.0, d["taper"], u) * (1.0 - _ss(d["L"] - 5.0, d["L"], u))
    if a <= d["F"]:
        h = 0.0
    elif a <= hw:
        h = d["R"] - math.sqrt(max(0.0, d["R"] ** 2 - (a - d["F"]) ** 2))
    elif a <= hw + d["deck"]:
        h = d["H"]
    else:
        h = d["H"] * (1.0 - _ss(hw + d["deck"], hw + d["deck"] + d["berm"], a))
    return h * tap


# ---- grindables ---------------------------------------------------------------------------------------------
# pts: (u, height above the snow plane) along the rail; half: rideable half width (0 = round rail)
def _arc(n, length, h0, peak):
    return [(length * i / n, h0 + (peak - h0) * (1.0 - (2.0 * i / n - 1.0) ** 2)) for i in range(n + 1)]


RAILS = {
    "rail_flat": dict(pts=[(0, 0.55), (9, 0.55)], half=0.0),
    "rail_long": dict(pts=[(0, 0.7), (17, 0.7)], half=0.0),
    "rail_kink": dict(pts=[(0, 0.6), (5.5, 0.6), (9.5, 1.5), (15, 1.5)], half=0.0),
    "rail_rainbow": dict(pts=_arc(10, 13.0, 0.35, 2.1), half=0.0),
    "box_flat": dict(pts=[(0, 0.5), (8, 0.5)], half=0.32),
    "box_wide": dict(pts=[(0, 0.6), (9, 0.6)], half=0.75),
    "box_arch": dict(pts=_arc(8, 11.0, 0.4, 1.5), half=0.32),
    "log": dict(pts=[(0, 0.72), (10, 0.72)], half=0.12),
    "log_long": dict(pts=[(0, 0.9), (21, 0.9)], half=0.16),
    "handrail": dict(pts=[(0, 0.95), (9, 0.95)], half=0.0),
    "trestle": dict(pts=[(0, 3.2), (60, 4.6)], half=0.7),
    "wreck": dict(pts=[(0, 2.42), (13.4, 2.42)], half=0.16),
}

# ---- buildings and set dressing -----------------------------------------------------------------------------
# plat: rideable top. kind "gable" (ridge along local z) or "flat"; hw/hl half sizes; eave/ridge heights;
# solid: everything below the top is a wall (False = you can pass underneath, e.g. a bridge)
# cyls: [x, z, radius, height] poles. rails: extra grind lines in local space.
PROPS = {
    "chalet_a": dict(plat=dict(kind="gable", hw=5.2, hl=6.0, eave=3.1, ridge=6.4, solid=True),
                     rails=[[[0, 6.45, -6.0], [0, 6.45, 6.0]]]),
    "chalet_b": dict(plat=dict(kind="gable", hw=4.4, hl=5.0, eave=2.7, ridge=5.5, solid=True),
                     rails=[[[0, 5.55, -5.0], [0, 5.55, 5.0]]]),
    "lodge": dict(plat=dict(kind="gable", hw=9.0, hl=12.0, eave=5.2, ridge=10.6, solid=True),
                  rails=[[[0, 10.7, -12.0], [0, 10.7, 12.0]]]),
    "station": dict(plat=dict(kind="flat", hw=4.6, hl=6.2, eave=6.4, ridge=6.4, solid=False),
                    cyls=[[-3.4, -4.4, 0.45, 6.2], [3.4, -4.4, 0.45, 6.2], [0.0, 4.2, 0.8, 6.2]]),
    "tower": dict(cyls=[[0, 0, 0.55, 12.0]]),
    "patrol_hut": dict(plat=dict(kind="gable", hw=3.3, hl=3.6, eave=2.4, ridge=4.4, solid=True),
                       rails=[[[0, 4.45, -3.6], [0, 4.45, 3.6]]]),
    "mine": dict(plat=dict(kind="gable", hw=5.5, hl=7.0, eave=5.4, ridge=8.4, solid=True),
                 rails=[[[0, 8.5, -7.0], [0, 8.5, 7.0]]]),
    "bridge": dict(plat=dict(kind="flat", hw=2.6, hl=15.0, eave=0.0, ridge=0.0, solid=False),
                   rails=[[[-2.6, 1.0, -15.0], [-2.6, 1.0, 15.0]], [[2.6, 1.0, -15.0], [2.6, 1.0, 15.0]]]),
    "container": dict(plat=dict(kind="flat", hw=1.25, hl=3.05, eave=2.6, ridge=2.6, solid=True),
                      rails=[[[-1.2, 2.65, -3.05], [-1.2, 2.65, 3.05]], [[1.2, 2.65, -3.05], [1.2, 2.65, 3.05]]]),
    "groomer": dict(plat=dict(kind="flat", hw=1.9, hl=2.8, eave=3.0, ridge=3.0, solid=True)),
    "snow_gun": dict(cyls=[[0, 0, 0.5, 3.4]]),
    "lamp_post": dict(cyls=[[0, 0, 0.18, 5.5]]),
    "flood_light": dict(cyls=[[0, 0, 0.32, 13.0]]),
    "sign_post": dict(cyls=[[0, 0, 0.14, 2.6]]),
    "trail_sign": dict(cyls=[[0, 0, 0.14, 3.0]]),
    "snowman": dict(cyls=[[0, 0, 0.7, 1.9]]),
    "flag": dict(),
    "banner": dict(),
    "start_arch": dict(cyls=[[-5.2, 0, 0.45, 5.0], [5.2, 0, 0.45, 5.0]]),
    "finish_arch": dict(cyls=[[-8.0, 0, 0.6, 6.0], [8.0, 0, 0.6, 6.0]]),
    "fence": dict(rails=[[[-3.0, 1.05, 0], [3.0, 1.05, 0]]]),
    "bench": dict(rails=[[[-0.9, 0.5, 0], [0.9, 0.5, 0]]]),
    "picnic_table": dict(plat=dict(kind="flat", hw=0.45, hl=1.1, eave=0.85, ridge=0.85, solid=True),
                         rails=[[[0, 0.9, -1.1], [0, 0.9, 1.1]]]),
    "campfire": dict(cyls=[[0, 0, 0.6, 0.6]]),
    "tent": dict(plat=dict(kind="gable", hw=1.5, hl=1.7, eave=0.2, ridge=1.7, solid=True)),
    "ice_hut": dict(plat=dict(kind="gable", hw=1.3, hl=1.4, eave=1.9, ridge=2.7, solid=True)),
    "dock": dict(plat=dict(kind="flat", hw=1.5, hl=7.0, eave=0.55, ridge=0.55, solid=True),
                 rails=[[[-1.45, 0.65, -7.0], [-1.45, 0.65, 7.0]], [[1.45, 0.65, -7.0], [1.45, 0.65, 7.0]]]),
    "arch_rock": dict(cyls=[[-7.0, 0, 2.6, 8.0], [7.0, 0, 2.6, 8.0]]),
    "serac_a": dict(cyls=[[0, 0, 3.2, 9.0]]),
    "serac_b": dict(cyls=[[0, 0, 2.2, 5.5]]),
    "ski_rack": dict(rails=[[[-1.4, 1.0, 0], [1.4, 1.0, 0]]]),
    "crate": dict(plat=dict(kind="flat", hw=0.6, hl=0.6, eave=1.1, ridge=1.1, solid=True)),
    "billboard": dict(cyls=[[-2.6, 0, 0.2, 5.0], [2.6, 0, 0.2, 5.0]]),
    "water_tower": dict(cyls=[[0, 0, 2.4, 11.0]]),
    # night park
    "neon_ring": dict(cyls=[[-4.9, 0, 0.7, 2.6], [4.9, 0, 0.7, 2.6]]),
    "neon_star": dict(cyls=[[0, 0, 0.28, 12.0]]),
    "neon_arrow": dict(cyls=[[-1.1, 0, 0.12, 2.6], [1.1, 0, 0.12, 2.6]]),
    "neon_post_a": dict(),
    "neon_post_b": dict(),
    "light_string": dict(cyls=[[-6.0, 0, 0.14, 5.0], [6.0, 0, 0.14, 5.0]]),
    "ledge": dict(plat=dict(kind="flat", hw=0.92, hl=4.0, eave=0.62, ridge=0.62, solid=True),
                  rails=[[[-0.88, 0.67, -4.0], [-0.88, 0.67, 4.0]], [[0.88, 0.67, -4.0], [0.88, 0.67, 4.0]]]),
    "bus": dict(plat=dict(kind="flat", hw=1.28, hl=4.55, eave=2.74, ridge=2.74, solid=True),
                rails=[[[-1.24, 2.79, -4.55], [-1.24, 2.79, 4.55]], [[1.24, 2.79, -4.55], [1.24, 2.79, 4.55]]]),
    "stage": dict(plat=dict(kind="flat", hw=4.5, hl=2.6, eave=1.03, ridge=1.03, solid=True),
                  cyls=[[-4.9, -2.0, 0.2, 6.6], [4.9, -2.0, 0.2, 6.6], [-4.9, 2.0, 0.2, 6.6], [4.9, 2.0, 0.2, 6.6]]),
    # glacier
    "flag_line": dict(cyls=[[-5.0, 0, 0.08, 3.6], [5.0, 0, 0.08, 3.6]]),
    "ice_tunnel": dict(),
    "ice_mouth": dict(),
    "wreck_tail": dict(cyls=[[0, 0, 1.0, 2.2]]),
}

# scatter instances: collision radius at scale 1 (0 = no collision) and height for near-miss checks
TREES = {
    "pine_tall": dict(r=0.42, h=11.0), "pine_wide": dict(r=0.46, h=8.5), "pine_young": dict(r=0.25, h=4.0),
    "pine_snow": dict(r=0.45, h=9.5), "tree_dead": dict(r=0.32, h=7.0), "larch": dict(r=0.36, h=9.0),
}
ROCKS = {
    "rock_a": dict(r=1.15, h=1.5), "rock_b": dict(r=1.7, h=2.2), "rock_c": dict(r=0.8, h=0.8), "rock_spire": dict(r=1.5, h=5.5),
}
TREE_IDS = list(TREES)
ROCK_IDS = list(ROCKS)


def as_json():
    return dict(shapes=SHAPES, rails={k: dict(pts=[[float(a), float(b)] for a, b in v["pts"]], half=v["half"]) for k, v in RAILS.items()},
                props=PROPS, trees=TREES, rocks=ROCKS, tree_ids=TREE_IDS, rock_ids=ROCK_IDS)
