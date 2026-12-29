"""Mount Kestrel: the open-world mountain. 2 km wide, 4.1 km long, ~1100 m of vertical, seven linked zones."""
import numpy as np
from canvas import Canvas, Run
from geom import smoothstep, lerp, blur2d
from layout import Layout
from noise import fbm, ridged, perlin

GULCH = [(330, 480), (470, 700), (575, 930), (480, 1180), (610, 1440), (520, 1720), (630, 2020), (600, 2320), (655, 2560)]


def terrain():
    c = Canvas("kestrel", 2048, 4096, 2.0, seed=11)
    X, Z = c.X, c.Z
    c.profile([0, 60, 260, 520, 1000, 1500, 2000, 2600, 3100, 3500, 3780, 3960, 4096],
              [1172, 1170, 1090, 975, 806, 652, 522, 372, 262, 170, 118, 98, 90], smooth=60)
    wx, wz = 60 * perlin(X / 310, Z / 310, 71), 60 * perlin(X / 310, Z / 310, 72)
    # boundary: rocky aretes left and right that fall away toward the valley
    edge = smoothstep(690, 985, np.abs(X + 40 * np.sin(Z / 430.0)))
    crest = ridged((X + wx) / 330, (Z + wz) / 330, 4, 5)
    c.H += edge * (70 + 190 * crest) * smoothstep(120, 700, Z) * (1 - 0.62 * smoothstep(3000, 4000, Z))
    # summit pyramid behind the start, dome, and shoulders that drop away
    c.H += 62 * np.clip(1 - np.hypot((X + 20) / 150, (Z - 6) / 78), 0, 1) ** 1.25 * (0.8 + 0.5 * crest)
    c.H += 26 * np.exp(-((X + 20) / 260) ** 2) * smoothstep(700, 120, Z)
    c.H -= smoothstep(260, 900, np.abs(X)) * 78 * smoothstep(620, 60, Z)
    # broad rolling everywhere, ridged relief up high, spines in the west, bumps in the woods
    c.H += 20 * fbm((X + wx) / 420, (Z + wz) / 420, 3, 21) + 6.0 * fbm(X / 130, Z / 150, 3, 33)
    c.H += smoothstep(1700, 500, Z) * smoothstep(380, 640, np.abs(X)) * 70 * (ridged((X + wx) / 250, (Z + wz) / 290, 4, 7) - 0.35)
    west = smoothstep(-250, -520, X) * smoothstep(1950, 1350, Z) * smoothstep(180, 420, Z)
    c.H += west * 44 * (ridged(X / 96 + 0.25 * perlin(X / 200, Z / 200, 3), Z / 430, 3, 9) - 0.3)
    woods = smoothstep(-170, -330, X) * smoothstep(1350, 1650, Z) * smoothstep(3500, 3200, Z)
    c.H += woods * 5.0 * fbm(X / 46, Z / 62, 3, 41)
    rough = 0.55 * (ridged(X / 170, Z / 170, 2, 51) - 0.4)
    c.ridge([(-250, 360), (-335, 800), (-255, 1300), (-300, 1800), (-250, 2250)], 40, 72, rough=rough)
    c.ridge([(262, 640), (288, 900), (250, 1300), (332, 1750), (362, 2240)], 46, 76, rough=rough)
    c.gully(GULCH, 27, 8, 44, taper=150)
    # benches: lake, mid station, mine, village
    c.lake(655, 2850, 108, 148, margin=72)
    c.flatten(335, 2110, 58, 34, 0.09, 60)
    c.flatten(452, 2466, 30, 26, 0.10, 44)
    c.flatten(0, 3800, 190, 175, 0.125, 90)
    c.flatten(0, 4040, 250, 60, 0.03, 60)
    return c


def runs(c):
    main = Run("main", "Kestrel Main", "blue",
               [(16, 104), (-40, 330), (52, 620), (-46, 930), (44, 1230), (-34, 1540), (58, 1850), (-18, 2130),
                (-120, 2420), (-178, 2740), (-150, 3060), (-60, 3330), (10, 3600), (0, 3850), (0, 4015)], 46)
    c.carve(main, margin=34, smooth=40, smin=0.055, roll=0.55, roll_len=74)
    yard = Run("yard", "The Yard", "park", [(-8, 2085), (104, 2210), (142, 2420), (146, 2700), (142, 2980), (112, 3190), (26, 3400), (4, 3560)], 62)
    c.carve(yard, margin=30, smooth=60, smin=0.17, smax=0.33)
    g = Run("gulch", "Frost Gulch", "red", [(24, 150), (160, 300)] + GULCH + [(655, 2690)], 20, groomed=False)
    c.carve(g, margin=16, smooth=30, smin=0.07, bank=1.0, strength=0.95)
    lk = Run("lakeside", "Lakeside", "blue", [(650, 3000), (612, 3170), (470, 3330), (270, 3470), (110, 3620), (30, 3800)], 30)
    c.carve(lk, margin=26, smooth=36, smin=0.05, roll=0.5)
    ch = Run("chutes", "Shatter Chutes", "black",
             [(-6, 140), (-190, 262), (-400, 430), (-560, 660), (-590, 900), (-540, 1130), (-640, 1380), (-610, 1640), (-560, 1840)], 20, groomed=False)
    c.carve(ch, margin=14, smooth=16, smin=0.12, smax=0.95, strength=0.80, bank=0.2)
    w = Run("woods", "Whisperwood", "black",
            [(-52, 1500), (-210, 1640), (-420, 1800), (-545, 2040), (-470, 2290), (-585, 2560), (-500, 2830), (-560, 3060), (-420, 3270), (-210, 3440), (-40, 3600)],
            19, groomed=False)
    c.carve(w, margin=14, smooth=17, smin=0.08, strength=0.88, bank=0.6)
    sk = Run("skyline", "Skyline Traverse", "green", [(-10, 1240), (130, 1330), (300, 1440), (430, 1530), (512, 1606)], 18)
    c.carve(sk, margin=18, smooth=34, smin=0.05, taper=22)
    mr = Run("mine_road", "Old Mine Road", "blue", [(330, 2130), (392, 2250), (440, 2380), (474, 2500), (560, 2640), (628, 2720)], 16)
    c.carve(mr, margin=16, smooth=30, smin=0.06, taper=20)
    # cliff bands across the chutes; the run goes straight over them
    c.cliff([(-700, 640), (-600, 628), (-480, 652), (-410, 676)], 6.5, 60)
    c.cliff([(-700, 985), (-590, 968), (-480, 992)], 9.0, 70)
    c.cliff([(-760, 1300), (-640, 1276), (-520, 1300), (-440, 1330)], 9.5, 80)
    c.cliff([(-330, 470), (-250, 452), (-170, 470)], 5.0, 55)
    return {r.id: r for r in c.runs}


def forest(c):
    X, Z = c.X, c.Z
    n = fbm(X / 105, Z / 105, 3, 61)
    clump = smoothstep(-0.02, 0.22, n)
    line = smoothstep(860, 1250, Z)
    d = (0.012 + 0.46 * clump) * line
    woods = smoothstep(-190, -300, X) * smoothstep(-860, -720, X) * smoothstep(1380, 1650, Z) * smoothstep(3480, 3300, Z)
    d = np.maximum(d, woods * (0.40 + 0.34 * clump))
    d = np.maximum(d, line * 0.30 * smoothstep(640, 820, np.abs(X)) * clump)
    d *= 1 - 0.8 * smoothstep(3560, 3700, Z) * smoothstep(300, 220, np.abs(X))
    c.density = d.astype(np.float32)


def place(L, r):
    c = L.c
    main, yard, g, lk, ch, w, sk, mr = (r[k] for k in ("main", "yard", "gulch", "lakeside", "chutes", "woods", "skyline", "mine_road"))
    # --- The Yard: jump line in the middle, jib line skier's left, mellow line skier's right
    for s, k in [(150, "kicker_s"), (268, "kicker_m"), (408, "kicker_m"), (556, "kicker_l"), (724, "kicker_l"), (905, "kicker_xl")]:
        L.on_run(yard, s, k, 0)
    for i, (s, k, t) in enumerate([(165, "box_flat", 0), (232, "rail_flat", 0), (302, "box_arch", 0), (378, "rail_kink", 0), (458, "box_wide", 0),
                                   (536, "rail_rainbow", 0), (622, "rail_long", 0), (706, "box_flat", 0), (782, "rail_kink", 0), (866, "rail_long", 0)]):
        L.rail_on(yard, s, k, -21, t, paint=i % 3)
    for s, k in [(180, "roller_m"), (262, "roller_s"), (276, "roller_s"), (352, "kicker_s"), (470, "roller_m"), (560, "kicker_s"), (690, "kicker_m"), (838, "roller_m")]:
        L.on_run(yard, s, k, 21)
    L.rail_on(yard, 1075, "rail_rainbow", 0, paint=1)
    L.rail_on(yard, 1075, "box_wide", 10, paint=2)
    L.prop("container", *yard.frame(1150, -14)[0], yaw=8)
    L.shape("halfpipe", 238, 2480, (0, 1), margin=12)
    # --- natural hits
    for s, lat, k in [(560, 15, "kicker_s"), (1010, -16, "kicker_s"), (1420, 14, "kicker_m"), (1890, -14, "kicker_s"), (2620, 15, "kicker_m"), (3080, -15, "kicker_s")]:
        L.on_run(main, s, k, lat, look="natural")
    for s, lat, k in [(330, 0, "kicker_s"), (760, 3, "kicker_s"), (1190, -3, "kicker_m"), (1660, 0, "kicker_s"), (2080, 2, "kicker_s")]:
        L.on_run(w, s, k, lat, look="natural")
    for s, lat, k in [(480, -4, "log"), (905, 4, "log_long"), (1390, -3, "log"), (1530, 3, "log_long"), (1880, -2, "log"), (2260, 0, "log_long")]:
        L.rail_on(w, s, k, lat, ramp=True)
    for s, lat in [(640, 0), (1260, 0), (1900, 0)]:
        L.on_run(g, s, "roller_m", lat, look="natural")
    L.on_run(lk, 260, "kicker_m", 6, look="natural")
    L.on_run(lk, 640, "kicker_s", -7, look="natural")
    # --- Old Mine: building, trestle grind down to the lake
    L.prop("mine", 452, 2462, yaw=20, clear=20)
    L.prop("water_tower", 418, 2442, clear=9)
    d = np.array([-14.0, 118.0]); d /= np.hypot(*d)
    L.shape("kicker_s", 702 - d[0] * 7.6, 2612 - d[1] * 7.6, d, look="natural", deck=False)
    L.rail("trestle", 702, 2612, d, ramp=False, pad=False, ends=(1.15, 3.2))
    # --- Mirror Lake dressing
    for x, z, yw in [(610, 2800, 20), (692, 2880, -35), (640, 2925, 70)]:
        L.prop("ice_hut", x, z, yaw=yw)
    L.prop("dock", 566, 2868, yaw=90, y=None)
    L.prop("campfire", 700, 2800); L.prop("bench", 697, 2803, yaw=40); L.prop("bench", 703, 2797, yaw=220)
    # --- lifts
    # moved later to just past the finish line: the first call shapes the ground and clears the trees, so keep it as it is
    L.lift("village", "Village Express", (150, 3850), (372, 2092))
    L.move_lift("village", [
        (42, 3985, 5.6), (61.412, 3873.647, 24.8), (80.824, 3762.294, 10), (93.635, 3688.801, 10), (119.647, 3539.588, 10),
        (139.059, 3428.235, 20.8), (158.471, 3316.882, 22.4), (177.882, 3205.529, 16), (197.294, 3094.176, 10), (216.706, 2982.824, 17.6),
        (236.118, 2871.471, 17.2), (255.529, 2760.118, 15.6), (274.941, 2648.765, 14.4), (294.353, 2537.412, 10), (313.765, 2426.059, 10),
        (333.176, 2314.706, 10), (362.294, 2147.676, 16), (372, 2092, 5.6)])
    L.lift("summit", "Summit Chair", (296, 2128), (118, 156))
    L.lift("park", "Yard Chair", (42, 3180), (34, 2196))
    for l in L.lifts:
        a, b = l["p"][0], l["p"][-1]
        yw = np.degrees(np.arctan2(-(b[0] - a[0]), -(b[2] - a[2])))
        L.prop("station", a[0], a[2], yaw=yw); L.prop("station", b[0], b[2], yaw=yw + 180)
    # --- summit camp and mid mountain
    L.prop("patrol_hut", 62, 128, yaw=-30, clear=14); L.prop("flag", 30, 92); L.prop("flag", 2, 90)
    L.prop("tent", -36, 118, yaw=40); L.prop("tent", -44, 126, yaw=100); L.prop("campfire", -37, 128)
    p, d = main.frame(31)
    L.prop("start_arch", p[0], p[1], yaw=np.degrees(np.arctan2(-d[0], -d[1])))
    L.prop("patrol_hut", 338, 2092, yaw=200, clear=14); L.prop("groomer", -48, 2170, yaw=24); L.prop("groomer", 96, 1312, yaw=-40)
    # --- Alder Village: a roof line skier's right, lodge plaza at the bottom
    roofs = [(-47, 3651), (-48, 3678), (-49, 3705), (-50, 3732)]
    for i, (x, z) in enumerate(roofs):
        L.prop("chalet_a" if i % 2 == 0 else "chalet_b", x, z, yaw=0, dy=-0.7 if i else -1.2, clear=16)
    L.shape("kicker_m", -46.5, 3617, (0, 1), look="natural", deck=False)
    for x, z, yw, m in [(52, 3660, 6, "chalet_b"), (60, 3706, -8, "chalet_a"), (96, 3672, 80, "chalet_b"), (108, 3730, 84, "chalet_a"), (-96, 3672, 95, "chalet_a"),
                        (-104, 3724, 90, "chalet_b"), (-92, 3790, 100, "chalet_a"), (62, 3776, -4, "chalet_b"), (100, 3800, 78, "chalet_b"), (-58, 3826, 12, "chalet_b"),
                        (-140, 3700, 70, "chalet_b"), (150, 3690, -70, "chalet_a"), (-128, 3850, 60, "chalet_a"), (52, 3930, -20, "chalet_a"), (104, 3940, 30, "chalet_b"),
                        (-150, 3920, 80, "chalet_b"), (180, 3780, 95, "chalet_a")]:
        L.prop(m, x, z, yaw=yw, dy=-0.4, clear=13)
    L.prop("lodge", -62, 3968, yaw=70, dy=-0.4, clear=26)
    L.prop("finish_arch", 0, 3972, clear=12)
    for z in range(3636, 3960, 36):
        L.prop("lamp_post", -27, z); L.prop("lamp_post", 27, z + 14)
    L.rail("handrail", 17, 3690, (0, 1), ramp=True, paint=1); L.rail("handrail", 17, 3716, (0, 1), ramp=False, paint=1)
    L.rail("rail_long", -17, 3800, (0, 1), ramp=True, paint=2); L.rail("handrail", 14, 3850, (0, 1), ramp=True, paint=0)
    for x, z, yw in [(22, 3990, 0), (30, 3996, 30), (16, 4002, -20)]:
        L.prop("picnic_table", x, z, yaw=yw)
    L.prop("snowman", -20, 3996, yaw=160); L.prop("snowman", 40, 3872, yaw=-150); L.prop("ski_rack", -36, 3962, yaw=70); L.prop("ski_rack", -34, 3954, yaw=70)
    L.prop("campfire", 24, 4012); L.prop("bench", 21, 4014, yaw=60); L.prop("bench", 27, 4014, yaw=-60)
    # --- signs, banners, snow guns, fences
    for run, s, lat, yw in [(main, 1470, 27, 0), (main, 1190, -27, 0), (main, 2050, -27, 0), (main, 40, 24, 0), (yard, 60, 30, 0), (main, 2700, -28, 0)]:
        p, d = run.frame(s, lat)
        L.prop("trail_sign", p[0], p[1], yaw=np.degrees(np.arctan2(-d[0], -d[1])) + yw)
    for s in range(120, 1040, 115):
        for lat in (-32, 32):
            p, d = yard.frame(s, lat)
            L.prop("banner", p[0], p[1], yaw=np.degrees(np.arctan2(-d[0], -d[1])))
    for s in range(1560, 3300, 210):
        p, d = main.frame(s, 27 if (s // 210) % 2 else -27)
        L.prop("snow_gun", p[0], p[1], yaw=np.degrees(np.arctan2(-d[0], -d[1])) + 90)
    for x, z in [(-30, 4052), (-18, 4054), (-6, 4055), (6, 4055), (18, 4054), (30, 4052)]:
        L.prop("fence", x * 1.02, z)
    for s in range(200, 1300, 100):
        p, d = main.frame(s, 25)
        L.prop("sign_post", p[0], p[1])


def gameplay(L, r):
    d = np.array([-14.0, 118.0]); d /= np.hypot(*d)      # direction of the mine trestle
    main, yard, g, lk, ch, w, sk, mr = (r[k] for k in ("main", "yard", "gulch", "lakeside", "chutes", "woods", "skyline", "mine_road"))
    L.spawn_on("summit", "The Crown", main, 14)
    L.spawn("mid", "Ridge House", 330, 2136, (-0.75, 0.66))
    L.spawn_on("yard", "The Yard", yard, 70)
    L.spawn("pipe", "Superpipe", 238, 2456, (0, 1))
    L.spawn_on("gulch", "Frost Gulch", g, 420)
    L.spawn_on("chutes", "Shatter Chutes", ch, 330)
    L.spawn_on("woods", "Whisperwood", w, 90)
    L.spawn("mine", "Old Mine", 672, 2520, (0.22, 0.97))
    L.spawn("village", "Alder Village", 0, 3600, (0, 1))
    L.zone("village", "ALDER VILLAGE", "Roofs, rails and hot chocolate", [(-240, 3590), (240, 3590), (260, 4096), (-260, 4096)])
    L.zone("yard", "THE YARD", "Terrain park", [(70, 2170), (290, 2170), (300, 2900), (200, 3260), (70, 3240)])
    L.zone("lake", "MIRROR LAKE", "Glare ice. Hands steady", [(520, 2690), (800, 2690), (800, 3020), (520, 3020)])
    L.zone("mine", "OLD MINE", "The trestle still holds", [(390, 2380), (760, 2380), (760, 2690), (390, 2690)])
    L.zone("gulch", "FROST GULCH", "Nature's half pipe", [(300, 440), (760, 440), (760, 2380), (420, 2380), (400, 1500), (330, 900)])
    L.zone("chutes", "SHATTER CHUTES", "Cliffs. Mind the gap", [(-1000, 330), (-250, 330), (-330, 900), (-280, 1500), (-300, 1700), (-1000, 1700)])
    L.zone("woods", "WHISPERWOOD", "Tight trees, soft snow", [(-1000, 1700), (-280, 1700), (-220, 2300), (-230, 3440), (-1000, 3440)])
    L.zone("crown", "THE CROWN", "Summit bowl", [(-400, 0), (400, 0), (330, 560), (-300, 560)])
    L.zone("main", "KESTREL MAIN", "Fresh corduroy", [(-250, 560), (270, 560), (300, 2100), (70, 2170), (70, 3240), (240, 3590), (-240, 3590), (-230, 2300)])
    # --- named gaps
    L.gap("ROOFTOP HOP", (-47, 3651), (-48, 3678), 9, 9, 2500)
    L.gap("CHIMNEY SWEEP", (-48, 3678), (-49, 3705), 9, 9, 2500)
    L.gap("LAST TILE", (-49, 3705), (-50, 3732), 9, 9, 2500)
    p = ch.at(ch.s_at_z(1276)); L.gap("THE WIDOW DROP", p, p + np.array([-6, 42]), 16, 32, 4000)
    p = yard.frame(905 + 20)[0]; q = yard.frame(905 + 78)[0]; L.gap("XL FLYOVER", p, q, 9, 22, 3000)
    # --- film reels, hidden along interesting lines
    for run, s, lat, h in [(main, 700, 0, 1.2), (g, 900, 26, 1.5), (g, 2150, -24, 1.5), (w, 620, 0, 1.2), (w, 1700, 8, 1.2), (ch, 1000, 0, 1.2), (ch, 1480, 0, 3.0),
                           (lk, 420, 0, 1.2), (sk, 260, 0, 1.2), (yard, 940, 0, 6.5)]:
        q = run.frame(s, lat)[0]
        L.reel(q[0], q[1], h)
    L.reel(-49, 3705, 6.6); L.reel(655, 2850, 1.2); L.reel(-20, 60, 1.4); L.reel(696, 2664, 5.2); L.reel(238, 2560, 1.4)
    # --- missions (medal values are [gold, silver, bronze])
    L.mission("k_warmup", "race", "First Tracks", "Follow the gates down the upper piste.", L.start(main, 24), gates=L.gates(main, 130, 1500, 15, 0, 9), medals=[62, 74, 92])
    L.mission("k_slalom", "race", "Corduroy Kings", "Giant slalom. Every missed gate costs 2 seconds.", L.start(main, 2180), gates=L.gates(main, 2280, 3420, 22, 9.5, 5), medals=[60, 70, 86])
    L.mission("k_gulch", "race", "Frost Gulch GP", "Carry speed through the banked walls.", L.start(g, 380), gates=L.gates(g, 500, 2500, 17, 0, 9), medals=[93, 106, 128])
    L.mission("k_slope", "score", "Slopestyle Open", "One lap of The Yard. Make it count.", L.start(yard, 70), goal=dict(z=3330), time=95, medals=[45000, 24000, 9000])
    L.mission("k_reel", "trick", "Highlight Reel", "Four clips from The Yard. Any order, bails are fine.", L.start(yard, 70), goal=dict(z=3330), forgiving=True,
              tasks=[dict(do="grab", min=0.5), dict(do="spin", min=360), dict(do="grind", min=6), dict(do="flip", min=1)], medals=[1, 2, 4])
    L.mission("k_pipe", "score", "Superpipe Session", "Score as much as you can before the pipe runs out.", dict(x=238.0, z=2456.0, yaw=float(np.pi)), goal=dict(z=2640), time=45, medals=[42000, 20000, 6000])
    L.mission("k_cliff", "trick", "Widow Maker", "Drop the big cliff in Shatter Chutes and ride it out.", L.start(ch, ch.s_at_z(1140)), goal=dict(z=1700), spot=L.at(ch, ch.s_at_z(1268)), tasks=[dict(do="drop", min=14), dict(do="land", grade=2)], medals=[1, 2, 4])
    L.mission("k_woods", "collect", "Lost Footage", "Grab every film can in Whisperwood.", L.start(w, 90), path=L.path(w, 190, 2300, 150), time=230, medals=[140, 162, 200])
    L.mission("k_timber", "grind", "Timber!", "Grind the fallen logs of Whisperwood.", L.start(w, 400), goal=dict(z=3400), time=150, medals=[70, 45, 20])
    L.mission("k_trestle", "trick", "The Trestle", "Grind the old mine trestle to the lake.", dict(x=690.0, z=2500.0, yaw=float(np.arctan2(-0.05, -1.0))), goal=dict(z=2800), spot=dict(x=702 - d[0] * 14, z=2612 - d[1] * 14, dx=d[0], dz=d[1]), tasks=[dict(do="grind", min=40)], medals=[1, 2, 5])
    L.mission("k_roofs", "trick", "Rooftop Hop", "Link two village roofs without touching the snow.", dict(x=-46.5, z=3520.0, yaw=float(np.pi)), goal=dict(z=3880), spot=dict(x=-46.5, z=3608, dx=0, dz=1), tasks=[dict(do="gap", count=2)], medals=[1, 3, 6])
    L.mission("k_follow", "follow", "Keep Up With Juno", "Stay within filming distance of the pro.", L.start(main, 96), path=L.path(main, 110, 2700, 12), speed=21, medals=[90, 78, 60])
    L.mission("k_avalanche", "avalanche", "It's Letting Go!", "The slab broke. Outrun it to the trees.", L.start(ch, 160), path=L.path(ch, 60, 1950, 14), speed=18.5, medals=[70, 48, 8])
    L.mission("k_descent", "descent", "Top To Bottom", "Summit to village in one take. No bails.", L.start(main, 24), goal=dict(z=3968), medals=[168, 198, 245])


def build(preview=False):
    c = terrain()
    r = runs(c)
    if preview:
        return c, r
    c.auto_rock(noise=0.16 * fbm(c.X / 24, c.Z / 24, 2, 81))
    c.soften(1.0, smoothstep(0.9, 1.5, c.slope()) * (1 - c.groom))  # rounds off serrated cliff edges
    c.drain()
    forest(c)
    L = Layout(c, "kestrel", "Mount Kestrel", "The whole mountain. Go anywhere.", conditions="golden", order=1, vert="1,090 m", kind="Open world")
    place(L, r)
    c.auto_rock(noise=0.16 * fbm(c.X / 24, c.Z / 24, 2, 81))
    gameplay(L, r)
    L.scatter_trees(spacing=8.6, snowline=905)
    L.scatter_rocks(spacing=13, base=0.006, rocky=0.30)
    return L
