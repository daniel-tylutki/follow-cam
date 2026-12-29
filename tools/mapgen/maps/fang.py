"""The Fang: steep glacier country at last light. 1.5 km wide, 3 km long, ~1200 m of vertical, no groomers.

West: a wall of spines. Middle: the glacier with its crevasses and an ice cave. East: a couloir between rock teeth
that opens onto an old moraine. Everything meets in the last trees above the refuge.
"""
import numpy as np
from canvas import Canvas, Run
from geom import smoothstep, lerp
from layout import Layout
from noise import fbm, ridged, perlin

# crossings of the glacier run: z, tilt of the slot (+ falls to the east), depth
SLOTS = [(560, 1, 9.0), (880, -1, 10.5), (1890, 1, 9.0)]
CAVE = (204.0, 1408.0)            # upper mouth of the ice cave
CAVE_DIR = np.array([-0.10, 1.0]) / np.hypot(0.10, 1.0)
BAYS = 10
WRECK = (446.0, 1690.0)


def terrain():
    c = Canvas("fang", 1536, 3072, 2.0, seed=41)
    X, Z = c.X, c.Z
    c.profile([0, 70, 300, 700, 1100, 1240, 1360, 1700, 2100, 2500, 2820, 2960, 3072], [1330, 1322, 1236, 1056, 882, 822, 752, 612, 452, 306, 204, 172, 160], smooth=46)
    wx, wz = 55 * perlin(X / 280, Z / 280, 71), 55 * perlin(X / 280, Z / 280, 72)
    edge = smoothstep(520, 762, np.abs(X + 30 * np.sin(Z / 370.0)))
    crest = ridged((X + wx) / 300, (Z + wz) / 300, 4, 5)
    c.H += edge * (90 + 270 * crest) * smoothstep(60, 520, Z) * (1 - 0.66 * smoothstep(2200, 2950, Z))
    # the tooth that gives the place its name, on the skyline right above the start
    r = np.hypot((X + 176) / 1.0, (Z - 66) / 0.86)
    c.H += 250 * np.clip(1 - r / 150, 0, 1) ** 1.45 * (0.86 + 0.32 * ridged(X / 60, Z / 60, 3, 13))
    c.H += 74 * np.clip(1 - np.hypot((X - 150) / 120, (Z - 34) / 70), 0, 1) ** 1.2 * (0.8 + 0.5 * crest)
    c.H -= smoothstep(210, 640, np.abs(X)) * 96 * smoothstep(520, 60, Z)
    c.H += 17 * fbm((X + wx) / 360, (Z + wz) / 360, 3, 21) + 4.2 * fbm(X / 110, Z / 130, 3, 33)
    # spines: long sharp ribs running straight down the west face
    west = smoothstep(-232, -300, X) * smoothstep(-690, -610, X) * smoothstep(240, 400, Z) * smoothstep(1330, 1180, Z)
    rib = ridged(X / 92 + 0.55 * perlin(X / 260, Z / 330, 3), Z / 620, 2, 9)
    c.H += west * (27 * rib ** 1.25 - 9) + smoothstep(-240, -300, X) * 26 * smoothstep(1500, 1150, Z) * smoothstep(300, 700, Z)
    # the glacier: a broad smooth trough between two moraines
    gx = 34 * np.sin(Z / 330.0)
    trough = np.exp(-((X - gx - 30) / 175.0) ** 2) * smoothstep(240, 420, Z) * smoothstep(2150, 1900, Z)
    c.H -= 26 * trough
    rough = 0.5 * (ridged(X / 120, Z / 120, 2, 51) - 0.4)
    c.ridge([(-196, 420), (-214, 760), (-190, 1100), (-150, 1420), (-190, 1700)], 34, 44, taper=170, rough=rough)
    c.ridge([(268, 560), (290, 860), (262, 1120), (300, 1400), (262, 1760), (300, 2060)], 30, 46, taper=150, rough=rough)
    # rock teeth around the couloir
    tooth = 0.8 * (ridged(X / 74, Z / 74, 3, 61) - 0.35)
    c.ridge([(372, 330), (404, 500), (432, 700), (412, 900), (386, 1040)], 74, 27, taper=70, sharp=2.4, rough=tooth)
    c.ridge([(470, 300), (534, 470), (552, 700), (536, 920), (500, 1070)], 86, 29, taper=70, sharp=2.4, rough=tooth)
    # moraine country: rolling wind lips facing down the hill
    mor = smoothstep(300, 360, X) * smoothstep(640, 560, X) * smoothstep(1250, 1400, Z) * smoothstep(2350, 2200, Z)
    ph = Z / 118.0 + 0.8 * np.sin(X / 62.0) + 0.5 * perlin(X / 130, Z / 170, 19)
    saw = np.mod(ph, 1.0)
    c.H += mor * 6.4 * (smoothstep(0.0, 0.70, saw) * smoothstep(1.0, 0.78, saw) - 0.35)
    c.flatten(0, 2972, 96, 40, 0.06, 70)
    return c


def runs(c):
    kw = dict(groomed=False)
    glacier = Run("glacier", "Blue Tongue", "red", [(0, 112), (42, 300), (-6, 520), (58, 760), (10, 1000), (76, 1240), (34, 1480), (66, 1720), (4, 1960), (58, 2200), (12, 2450), (-26, 2700), (0, 2900), (0, 2990)], 40, **kw)
    c.carve(glacier, margin=36, smooth=30, smin=0.05, strength=0.86, roll=0.7, roll_len=84)
    spines = Run("spines", "The Spines", "black", [(-24, 128), (-190, 236), (-372, 380), (-452, 620), (-428, 880), (-470, 1120), (-388, 1340), (-256, 1560), (-130, 1780), (-10, 1980)], 15, **kw)
    c.carve(spines, margin=12, smooth=14, smin=0.10, smax=0.95, strength=0.62, bank=0.2)
    needle = Run("needle", "Needle Couloir", "black", [(30, 118), (210, 196), (372, 276), (446, 400), (484, 560), (492, 720), (474, 900), (446, 1060), (418, 1240)], 13, **kw)
    c.carve(needle, margin=12, smooth=16, smin=0.12, smax=0.95, strength=0.96, bank=0.4)
    moraine = Run("moraine", "Old Moraine", "blue", [(418, 1240), (470, 1420), (440, 1600), (466, 1800), (420, 2010), (330, 2200), (220, 2400), (110, 2600), (24, 2790)], 26, **kw)
    c.carve(moraine, margin=30, smooth=13, smin=0.06, strength=0.62)
    throat = Run("throat", "The Throat", "red", [(64, 1210), (150, 1300), (204, 1400), (190, 1540), (150, 1660), (84, 1790)], 11, **kw)
    c.carve(throat, margin=12, smooth=26, smin=0.12, strength=1.0, bank=0.5, taper=24)
    trees = Run("trees", "Last Trees", "red", [(-14, 1990), (-190, 2130), (-296, 2330), (-236, 2540), (-150, 2730), (-24, 2880)], 15, **kw)
    c.carve(trees, margin=14, smooth=17, smin=0.08, strength=0.88, bank=0.7)
    c.cliff([(420, 742), (486, 730), (548, 744)], 8.5, 40)                            # the needle's eye
    c.cliff([(-640, 1216), (-520, 1196), (-400, 1206), (-300, 1236)], 8.0, 60)        # foot of the spines
    c.cliff([(-640, 700), (-540, 690), (-468, 706)], 7.0, 46)
    return {r.id: r for r in c.runs}


def slot_line(run, z, tilt):
    p = run.at(run.s_at_z(z))
    a = np.array([[-62, -44], [-24, -15], [0, 0], [30, 15], [84, 46]], float)
    return [(p[0] + q[0] * tilt, p[1] + q[1]) for q in a]


def glacier_ice(c, r):
    """Crevasses, the cave trench and bare blue ice; after drain(), which would fill them."""
    X, Z = c.X, c.Z
    for z, tilt, depth in SLOTS:
        c.crevasse(slot_line(r["glacier"], z, tilt), depth)
    for pts, depth in [([(150, 640), (190, 672), (226, 712), (246, 790)], 7.0), ([(-140, 730), (-100, 756), (-64, 800), (-50, 870)], 7.0), ([(150, 1010), (118, 1040), (96, 1086), (92, 1160)], 7.0)]:
        c.crevasse(pts, depth, half=5.0, lip=0.8)
    n = fbm(X / 80, Z / 120, 3, 91)
    bare = smoothstep(0.20, 0.34, n) * np.exp(-((X - 40) / 130.0) ** 4) * smoothstep(420, 520, Z) * smoothstep(1950, 1800, Z)
    c.ice = np.maximum(c.ice, 0.95 * bare * (1 - np.clip(c.rock * 2, 0, 1))).astype(np.float32)
    # the floor of the cave is polished
    U = (X - CAVE[0]) * CAVE_DIR[0] + (Z - CAVE[1]) * CAVE_DIR[1]
    V = np.abs((X - CAVE[0]) * -CAVE_DIR[1] + (Z - CAVE[1]) * CAVE_DIR[0])
    inside = (1 - smoothstep(4.0, 6.5, V)) * smoothstep(-6, 4, U) * smoothstep(BAYS * 14 + 6, BAYS * 14 - 4, U)
    c.ice = np.maximum(c.ice, inside).astype(np.float32)
    c.notree = np.maximum(c.notree, ((V < 30) & (U > -30) & (U < BAYS * 14 + 30)).astype(np.float32))


def forest(c):
    X, Z = c.X, c.Z
    clump = smoothstep(-0.05, 0.2, fbm(X / 95, Z / 95, 3, 61))
    line = smoothstep(1980, 2330, Z)
    d = (0.02 + 0.52 * clump) * line
    d = np.maximum(d, 0.06 * clump * smoothstep(1500, 1900, Z))
    d *= 1 - 0.9 * smoothstep(2860, 2920, Z) * smoothstep(170, 110, np.abs(X))
    c.density = d.astype(np.float32)


def heading(d):
    return np.degrees(np.arctan2(-d[0], -d[1]))


def place(L, r):
    c = L.c
    glacier, spines, needle, moraine, throat, trees = (r[k] for k in ("glacier", "spines", "needle", "moraine", "throat", "trees"))
    kw = dict(look="natural")
    # --- a ramp before each big crevasse
    for z, tilt, _ in SLOTS:
        s = glacier.s_at_z(z)
        L.on_run(glacier, s - 24.5, "kicker_m", 0, deck=False, margin=5.0, **kw)
    # --- natural hits
    for run, s, lat, k in [(glacier, 1190, -8, "kicker_m"), (glacier, 1540, 9, "kicker_m"), (glacier, 2290, -8, "kicker_l"), (glacier, 2560, 8, "kicker_m"),
                           (moraine, 120, 0, "kicker_m"), (moraine, 760, -4, "kicker_l"), (moraine, 1090, 4, "kicker_m"), (moraine, 1330, 0, "kicker_m"),
                           (trees, 300, 0, "kicker_s"), (trees, 720, 0, "kicker_m")]:
        L.on_run(run, s, k, lat, **kw)
    for s, lat, k in [(190, 3, "log_long"), (470, -3, "log"), (560, 3, "log_long"), (880, 0, "log_long")]:
        L.rail_on(trees, s, k, lat)
    for s, lat, k in [(960, 7, "log_long"), (1230, -7, "log")]:
        L.rail_on(moraine, s, k, lat)
    # --- the ice cave
    for i in range(BAYS):
        p = np.array(CAVE) + CAVE_DIR * (7 + 14 * i)
        a, b = c.sample(*(p - CAVE_DIR * 7)), c.sample(*(p + CAVE_DIR * 7))
        L.prop("ice_tunnel", p[0], p[1], yaw=heading(CAVE_DIR), y=(a + b) / 2, clear=14)
        L.props[-1]["k"] = float((b - a) / 14.0)
    for u in (-1.0, BAYS * 14 + 1.0):
        p = np.array(CAVE) + CAVE_DIR * u
        L.prop("ice_mouth", p[0], p[1], yaw=heading(CAVE_DIR), dy=-0.4)
    # --- seracs along the icefall and beside the crevasses
    rng = np.random.default_rng(5)
    for x, z in [(-60, 1190), (-96, 1240), (-120, 1300), (130, 1190), (-40, 1330), (-88, 1360), (128, 560), (-86, 600), (140, 900), (-94, 860), (-110, 1880), (142, 1920), (170, 1230), (250, 1370), (160, 1450), (252, 1490)]:
        L.prop("serac_a" if rng.random() < 0.5 else "serac_b", x, z, yaw=rng.uniform(0, 360), scale=rng.uniform(0.8, 1.3), clear=6)
    # --- rock gates
    p, d = moraine.frame(640, 0)
    L.prop("arch_rock", p[0], p[1], yaw=heading(d), scale=1.5, dy=-0.8, clear=12)
    p, d = glacier.frame(glacier.s_at_z(2080), 0)
    L.prop("arch_rock", p[0], p[1], yaw=heading(d), scale=1.9, dy=-1.2, clear=16)
    # --- the wreck: a snow ramp leads onto the spine
    d = np.array([-0.06, 1.0]); d /= np.hypot(*d)
    c.pad(WRECK[0], WRECK[1], d, -30, 20, 3.4, 10.0)
    L.rail("wreck", WRECK[0], WRECK[1], d, ramp=False, pad=False)
    L.rails[-1]["k"] = k = (L.y(*(np.array(WRECK) + d * 13.4)) - L.y(*WRECK)) / 13.4
    for i, q in enumerate(L.rails[-1]["p"]):
        q[1] += k * 13.4 * i
    for u in np.arange(0.6, 13.6, 1.6):
        q = np.array(WRECK) + d * u
        L.block(q[0], q[1], 1.1, 1.9)
    q = np.array(WRECK) + d * 8.5 + np.array([-d[1], d[0]]) * -4.4
    L.block(q[0], q[1], 0.8, 1.6)
    L.clear(WRECK[0], WRECK[1] + 7, 18)
    q = np.array(WRECK) - d * (18.0 + 1.0)
    L.shape("drift", q[0], q[1], d, look="natural", deck=False, margin=5.0)
    L.prop("wreck_tail", WRECK[0] - 13, WRECK[1] - 10, yaw=-50, clear=5)
    for x, z in [(-9, 16), (11, 20), (7, -15), (-15, 3)]:
        L.prop("crate", WRECK[0] + x, WRECK[1] + z, yaw=x * 9)
    # --- high camp
    L.prop("patrol_hut", 62, 104, yaw=-24, clear=12)
    for x, z, yw in [(36, 84, 30), (44, 92, 80), (28, 94, -20)]:
        L.prop("tent", x, z, yaw=yw)
    L.prop("campfire", 36, 100); L.prop("flag", 10, 84); L.prop("flag", -14, 92)
    for x, z, yw in [(0, 98, 0), (52, 116, 60), (-36, 108, -40)]:
        L.prop("flag_line", x, z, yaw=yw)
    # --- old expedition camp on the moraine
    for x, z, yw in [(404, 1980, 30), (396, 1988, 120)]:
        L.prop("tent", x, z, yaw=yw)
    L.prop("flag_line", 408, 1972, yaw=20); L.prop("campfire", 402, 1996)
    # --- the refuge
    L.prop("lodge", -58, 2978, yaw=72, dy=-0.4, clear=24)
    for x, z, yw, m in [(64, 2952, -70, "chalet_b"), (74, 2996, -96, "chalet_a"), (-86, 2932, 60, "chalet_b")]:
        L.prop(m, x, z, yaw=yw, dy=-0.4, clear=13)
    L.prop("finish_arch", 0, 2944, clear=12)
    L.prop("campfire", 22, 2990); L.prop("bench", 18, 2993, yaw=50); L.prop("bench", 26, 2993, yaw=-50); L.prop("snowman", 30, 2976, yaw=-150)
    for x, z, yw in [(24, 2960, 10), (-20, 2964, -8)]:
        L.prop("flag_line", x, z, yaw=yw)
    for z in (2930, 2966, 3000):
        L.prop("lamp_post", -19, z); L.prop("lamp_post", 19, z)
    L.prop("ski_rack", -30, 2966, yaw=72)
    # --- lift and markers
    # moved later to just past the finish line: the first call shapes the ground and clears the trees, so keep it as it is
    L.lift("goat", "Old Goat Chair", (-104, 2950), (-70, 150), 150)
    L.move_lift("goat", [
        (-39, 2956, 5.6), (-40.632, 2808.316, 10), (-42.753, 2616.326, 16), (-43.895, 2512.947, 14.8), (-45.526, 2365.263, 21.2),
        (-47.158, 2217.579, 14.8), (-48.789, 2069.895, 14.4), (-50.258, 1936.979, 10), (-52.053, 1774.526, 11.6), (-53.684, 1626.842, 10),
        (-55.316, 1479.158, 10), (-56.947, 1331.474, 10), (-58.579, 1183.789, 12), (-60.211, 1036.105, 10), (-61.842, 888.421, 10),
        (-63.474, 740.737, 10), (-65.105, 593.053, 10), (-66.737, 445.368, 10), (-69.543, 191.352, 23.6), (-70, 150, 5.6)])
    for run in (glacier, needle, spines, moraine):
        for i, s in enumerate(np.arange(60, run.length - 60, 150.0)):
            p, d = run.frame(s, (run.width * 0.5 + 3.0) * (1 if i % 2 else -1))
            L.prop("sign_post", p[0], p[1])


def gameplay(L, r):
    glacier, spines, needle, moraine, throat, trees = (r[k] for k in ("glacier", "spines", "needle", "moraine", "throat", "trees"))
    q = lambda run, s, lat=0: run.frame(s, lat)[0]
    L.spawn_on("top", "The Shoulder", glacier, 8)
    L.spawn_on("spines", "The Spines", spines, 330)
    L.spawn_on("needle", "Needle Couloir", needle, 330)
    L.spawn_on("throat", "The Throat", throat, 40)
    L.spawn_on("moraine", "Old Moraine", moraine, 60)
    L.spawn_on("trees", "Last Trees", trees, 40)
    L.spawn("refuge", "The Refuge", 0, 2880, (0, 1))
    L.zone("refuge", "THE REFUGE", "Soup's on", [(-200, 2880), (200, 2880), (220, 3072), (-220, 3072)])
    L.zone("throat", "THE THROAT", "Mind the icicles", [(168, 1340), (250, 1340), (240, 1600), (150, 1600)])
    L.zone("trees", "LAST TREES", "Home stretch", [(-768, 2050), (330, 2180), (260, 2880), (-768, 2880)])
    L.zone("moraine", "OLD MORAINE", "Wind lips for days", [(300, 1180), (768, 1180), (768, 2500), (330, 2300)])
    L.zone("needle", "NEEDLE COULOIR", "No room for doubt", [(280, 200), (768, 200), (768, 1180), (300, 1180)])
    L.zone("spines", "THE SPINES", "Pick one and commit", [(-768, 200), (-230, 230), (-215, 1500), (-120, 1800), (-768, 2050)])
    L.zone("shoulder", "THE SHOULDER", "High camp", [(-420, 0), (420, 0), (280, 330), (-230, 330)])
    L.zone("glacier", "BLUE TONGUE", "Jump the cracks", [(-230, 330), (280, 330), (300, 1180), (300, 2150), (-120, 2050), (-215, 1500)])
    for (z, _, _), name in zip(SLOTS, ("COLD SHOULDER", "THE BIG BLUE", "LAST GASP")):
        s = glacier.s_at_z(z)
        L.gap(name, q(glacier, s - 13), q(glacier, s + 44), 13, 35, 2000)
    s = needle.s_at_z(731)
    L.gap("NEEDLE'S EYE", q(needle, s - 4), q(needle, s + 46), 14, 40, 3000)
    for run, s, lat, h in [(glacier, 380, 0, 1.2), (glacier, 1330, 0, 1.2), (spines, 620, 0, 1.2), (spines, 1010, 0, 1.2), (spines, 1290, 0, 3.0), (needle, 560, 0, 1.2), (needle, 880, 0, 1.2),
                           (moraine, 470, 0, 1.2), (moraine, 940, -10, 1.2), (trees, 420, 0, 1.2), (trees, 820, 4, 1.2)]:
        p = q(run, s, lat)
        L.reel(p[0], p[1], h)
    p = np.array(CAVE) + CAVE_DIR * 74; L.reel(p[0], p[1], 1.4)
    L.reel(WRECK[0], WRECK[1] + 7, 3.6)
    p = np.array(slot_line(glacier, *SLOTS[1][:2])[3]); L.reel(p[0], p[1], 1.2)           # down in the big crevasse
    L.reel(-96, 116, 1.4)
    d = np.array([-0.06, 1.0]); d /= np.hypot(*d)
    # --- missions (medal values are [gold, silver, bronze])
    L.mission("f_first", "descent", "First Descent", "Shoulder to refuge. One take, no bails.", L.start(glacier, 12), goal=dict(z=2940), medals=[112, 134, 172])
    L.mission("f_gaps", "trick", "Mind The Gap", "Clear all three crevasses in one run.", L.start(glacier, 330), goal=dict(z=2050), spot=L.at(glacier, glacier.s_at_z(SLOTS[0][0]) - 26), tasks=[dict(do="gap", count=3)], medals=[1, 3, 6])
    L.mission("f_spines", "race", "Spine Reader", "Link the ribs from top to bottom.", L.start(spines, 300), gates=L.gates(spines, 400, 1500, 11, 0, 9), medals=[52, 62, 80])
    L.mission("f_needle", "trick", "Eye Of The Needle", "Drop the choke in the couloir and ride it out.", L.start(needle, 420), goal=dict(z=1150), spot=L.at(needle, needle.s_at_z(726)), tasks=[dict(do="gap", count=1, name="the Needle's Eye"), dict(do="land", grade=2)], medals=[1, 2, 5])
    L.mission("f_throat", "collect", "Swallowed", "Film cans, all the way through the ice cave.", L.start(throat, 20), path=L.path(throat, 90, throat.length - 20, 42), time=60, medals=[28, 34, 44])
    L.mission("f_wreck", "trick", "Air Mail", "Grind the spine of the old mail plane.", L.start(moraine, 270), goal=dict(z=1900), spot=dict(x=q(moraine, 0)[0], z=0, dx=d[0], dz=d[1]), tasks=[dict(do="grind", min=9)], medals=[1, 3, 6])
    L.missions[-1]["spot"].update(x=float(WRECK[0] - d[0] * 20), z=float(WRECK[1] - d[1] * 20))
    L.mission("f_lips", "score", "Wind Lips", "Style your way down the moraine.", L.start(moraine, 40), goal=dict(z=2500), time=85, medals=[42000, 22000, 8000])
    L.mission("f_lost", "collect", "Lost Expedition", "Their film is still up here. All of it.", L.start(trees, 20), path=L.path(trees, 90, 1010, 76), time=100, medals=[52, 62, 80])
    L.mission("f_follow", "follow", "Juno's Secret Line", "Keep up through the couloir and over the moraine.", L.start(needle, 300), path=L.path(needle, 312, needle.length - 10, 12) + L.path(moraine, 20, 1500, 12), speed=21, medals=[88, 76, 58])
    L.mission("f_slide", "avalanche", "The Whole Face", "That was the entire slope. Go.", L.start(glacier, 60), path=L.path(glacier, 16, 2300, 14), speed=20.5, medals=[70, 48, 8])


def build(preview=False):
    c = terrain()
    r = runs(c)
    if preview:
        return c, r
    noise = 0.16 * fbm(c.X / 24, c.Z / 24, 2, 81)
    c.auto_rock(noise=noise)
    c.soften(1.0, smoothstep(0.9, 1.5, c.slope()))
    c.drain()
    glacier_ice(c, r)
    forest(c)
    L = Layout(c, "fang", "The Fang", "Steep, blue and nobody's groomed it.", conditions="alpenglow", order=3, vert="1,160 m", kind="Glacier")
    place(L, r)
    c.auto_rock(noise=noise)
    gameplay(L, r)
    L.scatter_trees(spacing=8.6, snowline=760, amber=0.10)
    L.scatter_rocks(spacing=13, base=0.007, rocky=0.30, spires=0.2)
    return L
