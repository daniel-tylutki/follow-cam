"""One Take: a valley without an end. One lap is 2 km long and joins up with itself, DROP metres lower each time.

The lap is baked once: valley shape, forest on the banks and level pads ("slots") for features. What stands on the
slots, and every tree and rock on the line itself, is dealt anew in the game by world/endless/endless_world.gd.
"""
import numpy as np
from canvas import Canvas, Run
from geom import smoothstep, gauss1d
from layout import Layout
from noise import fbm, ridged
import feature_defs as fd

LAP, DROP = 2048.0, 560.0

# start of each section: z, name, subtitle, half width of the floor, radius of the banks, steepest bank, bank height before it eases off
SECTIONS = [
    (0, "OPEN BOWL", "Room to breathe", 60, 80, 0.62, 400),
    (400, "LARCH GULLY", "Pick a line", 38, 46, 0.72, 400),
    (790, "THE NARROWS", "Blue ice, hard walls", 21, 11, 1.90, 34),
    (1090, "THE STAIRCASE", "Three steps down", 58, 70, 0.66, 400),
    (1590, "THE TROUGH", "Use the walls", 23, 25, 0.86, 400),
]
LEDGES = [(1172, 3.0), (1312, 4.2), (1452, 3.4)]
# z, lateral place as a share of the half width, size: S/M/L kicker, R rail
SLOTS = [(66, -0.4, "M"), (104, 0.35, "R"), (160, 0.0, "S"), (214, 0.45, "R"), (262, -0.35, "M"), (330, 0.1, "L"),
         (420, 0.3, "R"), (468, -0.3, "S"), (532, 0.2, "R"), (590, -0.1, "M"), (668, 0.35, "R"), (722, -0.25, "S"),
         (812, 0.35, "S"), (862, -0.3, "R"), (938, 0.25, "M"), (1010, -0.25, "R"), (1062, 0.2, "S"),
         (1118, -0.3, "R"), (1212, 0.35, "M"), (1248, -0.35, "R"), (1352, 0.0, "L"), (1404, 0.45, "R"), (1500, -0.3, "R"), (1536, 0.3, "M"),
         (1622, 0.2, "R"), (1680, -0.2, "M"), (1748, 0.3, "R"), (1800, -0.35, "S"), (1856, 0.0, "L"), (1936, 0.3, "R"), (1980, -0.3, "S")]


def wave(z, table, col, sigma=26.0):
    """A per-section value as a smooth function of z that also matches across the seam."""
    zz = np.arange(-LAP, 2 * LAP, 4.0)
    starts = np.array([s[0] for s in table] + [LAP])
    vals = np.array([s[col] for s in table], float)
    v = gauss1d(vals[np.clip(np.searchsorted(starts, np.mod(zz, LAP), side="right") - 1, 0, len(vals) - 1)], sigma / 4.0)
    return np.interp(z, zz, v)


def centre(z):
    return 50 * np.sin(2 * np.pi * 2 * z / LAP) + 20 * np.sin(2 * np.pi * 5 * z / LAP + 1.1)


def terrain():
    c = Canvas("onetake", 512, LAP, 2.0, seed=77)
    X, Z = c.X, c.Z
    cx = centre(Z)
    hw, rad, smax, cap = (wave(Z, SECTIONS, k) for k in (3, 4, 5, 6))
    v = np.abs(X - cx)
    t = np.clip(v - hw, 0, None)
    bank = np.where(t < rad * smax, t * t / (2 * rad), smax * t - rad * smax * smax / 2)
    top = cap + 0.62 * np.clip(t - 14, 0, None)
    bank = -8.0 * np.log(np.exp(-np.clip(bank, 0, 600) / 8.0) + np.exp(-top / 8.0))      # smooth minimum
    crag = ridged(X / 128.0, Z / 128.0, 4, 5, wrap_y=16)
    c.H = (-DROP * Z / LAP + bank + smoothstep(16, 90, t) * 34 * crag).astype(np.float32)
    c.H += (2.0 * fbm(X / 96.0, Z / 64.0, 2, 21, wrap_y=32)).astype(np.float32)
    rolls = smoothstep(120, 200, Z) * smoothstep(420, 340, Z) + smoothstep(1640, 1700, Z) * smoothstep(1990, 1930, Z)
    c.H += (0.55 * np.sin(2 * np.pi * 32 * Z / LAP) * rolls * (1 - smoothstep(0, 12, t))).astype(np.float32)
    for z0, h in LEDGES:
        zz = z0 + 9 * np.sin(X / 26.0 + z0)
        up = zz - Z
        g = smoothstep(-1.2, 1.2, up) * np.exp(-np.clip(up, 0, None) / 60.0) * (1 - smoothstep(6, 30, t))
        c.H += (h * g).astype(np.float32)
        face = (np.abs(up) < 2.6) & (t < 16)
        c.rock = np.maximum(c.rock, face.astype(np.float32))
    # a frozen creek through the narrows
    creek = cx + 7 * np.sin(Z / 31.0)
    w = smoothstep(800, 850, Z) * smoothstep(1086, 1040, Z)
    d = np.abs(X - creek)
    c.H -= (0.9 * (1 - smoothstep(2.5, 8.0, d)) * w).astype(np.float32)
    c.ice = np.maximum(c.ice, ((1 - smoothstep(3.0, 4.6, d)) * w)).astype(np.float32)
    c.rock = np.maximum(c.rock, smoothstep(3, 9, t) * smoothstep(52, 36, t) * smoothstep(800, 830, Z) * smoothstep(1086, 1050, Z)).astype(np.float32)
    # corduroy in the bowl and the trough
    piste = (1 - smoothstep(13.0, 15.0, np.abs(X - cx))) * np.maximum(smoothstep(30, 60, Z) * smoothstep(400, 360, Z), smoothstep(1620, 1660, Z) * smoothstep(2030, 1990, Z))
    c.groom = piste.astype(np.float32)
    c.lane = (X - cx).astype(np.float32)
    return c, t, hw


def build(preview=False):
    c, t, hw = terrain()
    zs = np.arange(0, LAP + 1, 16.0)
    lane = [[float(z), float(centre(z)), float(wave(z, SECTIONS, 3))] for z in zs]
    L = Layout(c, "onetake", "One Take", "It ends when you do.", conditions="golden", order=9, vert="endless", kind="Endless",
               period=LAP, period_drop=DROP, lane=lane, sections=[[s[0], s[1], s[2]] for s in SECTIONS])
    slots = []
    for z, share, size in SLOTS:
        x = float(centre(z)) + share * float(wave(z, SECTIONS, 3))
        a, b = centre(z + 14), centre(z - 6)
        d = np.array([(a - b) * 0.8, 20.0]); d /= np.linalg.norm(d)
        if size == "R":
            L.rail("log_long", x, z, d, ramp=False)
            f = L.rails.pop()
        else:
            f = L.shape({"S": "kicker_s", "M": "kicker_m", "L": "kicker_l"}[size], x, z, d, deck=False)
            L.features.pop()
        slots.append(dict(size=size, x=f["x"], y=f["y"], z=f["z"], dx=f["dx"], dz=f["dz"], k=f["k"]))
    L.meta["slots"] = slots
    L.spawn("start", "One Take", centre(130.0), 130.0, (centre(140.0) - centre(130.0), 10.0))
    c.auto_rock(noise=(0.14 * fbm(c.X / 24, c.Z / 32, 2, 81, wrap_y=64)))
    n = fbm(c.X / 96, c.Z / 128, 3, 61, wrap_y=16)
    clump = smoothstep(-0.05, 0.2, n)
    gully = smoothstep(400, 450, c.Z) * smoothstep(800, 740, c.Z)
    narrow = smoothstep(780, 820, c.Z) * smoothstep(1100, 1060, c.Z)
    c.density = ((0.10 + 0.50 * clump) * smoothstep(10 - 6 * gully + 26 * narrow, 40 - 16 * gully + 20 * narrow, t) + 0.12 * gully * smoothstep(0, 8, t)).astype(np.float32)
    c.notree = np.maximum(c.notree, (t <= 0).astype(np.float32))
    L.scatter_trees(spacing=7.6, snowline=1e6, amber=0.10, max_slope=1.05)
    L.scatter_rocks(spacing=12, base=0.004, rocky=0.26, spires=0.16)
    # baked rocks stay off the line; the game places its own there
    keep = np.array([c.sample(x, z, t) > 9 for x, _, z, *_ in L.rocks])
    L.rocks = L.rocks[keep]
    c.H[-1] = c.H[0] - DROP                              # the seam is exact
    for m in (c.rock, c.groom, c.ice, c.lane, c.glow):
        m[-1] = m[0]
    return L
