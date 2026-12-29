"""Starlight Park: a compact hill that comes alive after dark. 1 km wide, 2 km long, ~440 m of vertical.

Everything drains into the plaza at the bottom. West to east: tree run, main piste, chairlift, jump line, banked slalom.
Lamps and neon are baked into the snow (Canvas.light / edge_light) and only show when the sun is down.
"""
import numpy as np
from canvas import Canvas, Run
from geom import smoothstep
from layout import Layout
from noise import fbm, ridged, perlin

PIPE = (246.0, 1440.0)
MINI = (286.0, 1456.0)


def terrain():
    c = Canvas("starlight", 1024, 2048, 2.0, seed=23)
    X, Z = c.X, c.Z
    c.profile([0, 60, 180, 420, 800, 1290, 1420, 1600, 1780, 1880, 1960, 2048], [500, 496, 467, 412, 326, 212, 179, 131, 86, 68, 59, 54], smooth=40)
    wx, wz = 40 * perlin(X / 210, Z / 210, 71), 40 * perlin(X / 210, Z / 210, 72)
    edge = smoothstep(352, 508, np.abs(X + 22 * np.sin(Z / 250.0)))
    crest = ridged((X + wx) / 230, (Z + wz) / 230, 4, 5)
    c.H += edge * (40 + 130 * crest) * smoothstep(40, 360, Z) * (1 - 0.55 * smoothstep(1500, 1950, Z))
    c.H += 11 * fbm((X + wx) / 270, (Z + wz) / 270, 3, 21) + 3.2 * fbm(X / 90, Z / 110, 3, 33)
    c.H += 20 * np.exp(-(X / 150) ** 2) * smoothstep(330, 50, Z)
    c.H -= smoothstep(120, 470, np.abs(X)) * 46 * smoothstep(330, 40, Z)
    c.H += 26 * np.clip(1 - np.hypot(X / 110, (Z - 4) / 52), 0, 1) ** 1.2                # knoll behind the start
    west = smoothstep(-170, -230, X) * smoothstep(-450, -400, X) * smoothstep(220, 420, Z) * smoothstep(1600, 1450, Z)
    c.H += west * (4.5 * fbm(X / 44, Z / 60, 3, 41) + 3.0 * np.sin(Z / 21.0) * smoothstep(0.1, 0.5, perlin(X / 90, Z / 130, 9)))
    c.flatten(0, 1945, 150, 46, 0.05, 74)
    return c


def runs(c):
    mile = Run("mile", "Neon Mile", "blue", [(2, 78), (-58, 210), (-146, 360), (-108, 560), (-52, 750), (-132, 950), (-84, 1150), (-26, 1350), (-62, 1550), (-26, 1730), (0, 1870), (0, 1990)], 38)
    c.carve(mile, margin=28, smooth=34, smin=0.05, roll=0.5, roll_len=66)
    prime = Run("prime", "Prime Time", "park", [(22, 112), (92, 250), (132, 420), (134, 800), (132, 1190), (134, 1290)], 62)
    c.carve(prime, margin=26, smooth=60, smin=0.18, smax=0.31)
    jib = Run("jib", "Jib Alley", "park", [(134, 1270), (142, 1400), (138, 1600), (104, 1740), (44, 1860), (10, 1920)], 46)
    c.carve(jib, margin=20, smooth=50, smin=0.08, smax=0.28, taper=20)
    snake = Run("snake", "The Snake", "red", [(40, 128), (180, 205), (292, 320), (246, 430), (330, 530), (250, 640), (334, 750), (252, 860), (336, 970), (256, 1080), (332, 1190), (262, 1300), (264, 1412)], 15)
    c.carve(snake, margin=15, smooth=20, smin=0.08, bank=1.5, bank_max=0.50, roll=0.85, roll_len=31)
    woods = Run("firefly", "Firefly Woods", "black", [(-40, 168), (-210, 280), (-332, 450), (-290, 650), (-372, 860), (-298, 1060), (-366, 1270), (-262, 1450), (-140, 1590), (-52, 1700)], 14, groomed=False)
    c.carve(woods, margin=13, smooth=17, smin=0.08, strength=0.88, bank=0.7)
    last = Run("lastcall", "Last Call", "green", [(262, 1600), (222, 1690), (130, 1790), (44, 1880)], 26)
    c.carve(last, margin=20, smooth=36, smin=0.05, taper=24)
    c.cliff([(-420, 700), (-330, 690), (-235, 716)], 5.5, 46)
    c.cliff([(-430, 1110), (-330, 1098), (-240, 1122)], 6.5, 50)
    return {r.id: r for r in c.runs}


def forest(c):
    X, Z = c.X, c.Z
    clump = smoothstep(-0.05, 0.2, fbm(X / 90, Z / 90, 3, 61))
    d = 0.02 + 0.42 * clump * smoothstep(150, 420, Z)
    west = smoothstep(-185, -240, X) * smoothstep(230, 400, Z) * smoothstep(1660, 1560, Z)
    d = np.maximum(d, west * (0.46 + 0.32 * clump))
    d = np.maximum(d, 0.5 * clump * smoothstep(340, 400, np.abs(X)))
    d *= 1 - 0.9 * smoothstep(1780, 1850, Z) * smoothstep(230, 170, np.abs(X))
    c.density = d.astype(np.float32)


def heading(d):
    return np.degrees(np.arctan2(-d[0], -d[1]))


def place(L, r):
    c = L.c
    mile, prime, jib, snake, woods, last = (r[k] for k in ("mile", "prime", "jib", "snake", "firefly", "lastcall"))
    kw = dict(look="neon")
    # --- Prime Time: jumps in the middle, jibs skier's left, small line skier's right
    for s, k in [(300, "kicker_m"), (430, "kicker_l"), (575, "kicker_l"), (740, "kicker_xl"), (930, "kicker_m"), (1030, "kicker_m")]:
        L.on_run(prime, s, k, 0, **kw)
    for i, (s, k) in enumerate([(110, "box_flat"), (180, "rail_flat"), (262, "box_arch"), (340, "rail_rainbow"), (420, "rail_kink"), (505, "box_wide"), (585, "rail_long"),
                                (670, "rail_rainbow"), (752, "rail_kink"), (838, "box_arch"), (915, "rail_long"), (1000, "box_flat"), (1075, "rail_rainbow")]):
        L.rail_on(prime, s, k, -22, paint=i % 6)
    for s, k in [(120, "roller_m"), (200, "kicker_s"), (300, "roller_m"), (390, "kicker_s"), (480, "roller_s"), (560, "kicker_s"), (660, "kicker_m"), (800, "roller_m"), (880, "kicker_s"), (980, "roller_m")]:
        L.on_run(prime, s, k, 22, **kw)
    p, d = prime.frame(300 + 19, 0)                                       # hoop over the landing of the first jump
    L.prop("neon_ring", p[0], p[1], yaw=heading(d))
    p, d = prime.frame(208, 0)
    L.prop("neon_ring", p[0], p[1], yaw=heading(d))
    # --- Jib Alley: street furniture
    p, d = jib.frame(96, -9)
    L.prop("bus", p[0], p[1], yaw=heading(d), clear=8)
    q = p - d * 24.5
    L.shape("kicker_m", q[0], q[1], d, deck=False, **kw)
    for s, lat in [(30, 10), (62, 3), (190, -12), (262, 6)]:
        p, d = jib.frame(s, lat)
        L.c.pad(p[0], p[1], d, -9, 9, 1.4, 5.0)
        L.prop("ledge", p[0], p[1], yaw=heading(d))
    for s, k, lat, i in [(24, "handrail", -13, 1), (118, "rail_kink", 12, 2), (160, "box_wide", 2, 4), (212, "rail_rainbow", 13, 0), (232, "handrail", -1, 5), (300, "box_arch", -10, 3), (318, "rail_long", 10, 1), (372, "rail_flat", 0, 2), (420, "box_wide", -9, 4)]:
        L.rail_on(jib, s, k, lat, paint=i)
    for k, (s, lat) in enumerate([(176, 12), (183.4, 12.4)]):
        p, d = jib.frame(s, lat)
        L.prop("container", p[0], p[1], yaw=heading(d), clear=5)
    p, d = jib.frame(176 - 3.2 - 18, 12)
    L.shape("kicker_m", p[0], p[1], d, deck=False, **kw)
    for s, lat in [(272, -14), (278, -14), (284, -14)]:
        p, d = jib.frame(s, lat)
        L.prop("picnic_table", p[0], p[1], yaw=heading(d))
    for s in range(20, 520, 62):
        p, d = jib.frame(s, 0)
        L.prop("light_string", *(jib.frame(s, 17)[0]), yaw=heading(d)); L.prop("light_string", *(jib.frame(s + 30, -18)[0]), yaw=heading(d))
    # --- twin pipes and their gather
    c.flatten(264, 1418, 34, 9, 0.10, 16)
    L.shape("halfpipe", PIPE[0], PIPE[1], (0, 1), margin=10, **kw)
    L.shape("minipipe", MINI[0], MINI[1], (0, 1), margin=6, **kw)
    for z in (1436, 1580):
        L.prop("neon_ring", PIPE[0], z, yaw=0)
    # --- the mile: side hits
    for s, lat, k in [(210, 13, "kicker_s"), (520, -13, "kicker_s"), (760, 13, "kicker_m"), (1130, -13, "kicker_s"), (1440, 12, "kicker_m")]:
        L.on_run(mile, s, k, lat, **kw)
    for s in (330, 1010, 1640):
        p, d = mile.frame(s, 0)
        L.prop("neon_ring", p[0], p[1], yaw=heading(d))
    # --- woods: drops, logs, lanterns
    for s, lat, k in [(330, 0, "kicker_s"), (760, 2, "kicker_s"), (1220, -2, "kicker_s")]:
        L.on_run(woods, s, k, lat, look="natural")
    for s, lat, k in [(250, 3, "log"), (560, -3, "log_long"), (880, 3, "log"), (1000, -2, "log_long"), (1390, 0, "log")]:
        L.rail_on(woods, s, k, lat)
    for i, s in enumerate(range(90, 1640, 64)):
        p, d = woods.frame(s, 9.5 if i % 2 else -9.5)
        L.prop("lamp_post", p[0], p[1], yaw=heading(d))
    # --- lifts
    # moved later to just past the finish line: the first call shapes the ground and clears the trees, so keep it as it is
    L.lift("owl", "Night Owl Express", (64, 1846), (52, 92), 126)
    L.move_lift("owl", [
        (15, 1944, 5.6), (17.467, 1820.533, 14), (19.933, 1697.067, 11.2), (22.4, 1573.6, 21.2), (24.867, 1450.133, 13.6),
        (27.333, 1326.667, 17.2), (29.8, 1203.2, 12), (32.267, 1079.733, 17.6), (34.733, 956.267, 16), (37.2, 832.8, 10),
        (39.667, 709.333, 10), (42.133, 585.867, 13.6), (44.6, 462.4, 17.6), (47.067, 338.933, 16.8), (49.089, 237.691, 26),
        (52, 92, 5.6)])
    L.lift("tow", "Pipe Tow", (196, 1602), (196, 1392), 84)
    # --- the plaza
    L.prop("lodge", -84, 1944, yaw=78, dy=-0.4, clear=26)
    L.prop("stage", 66, 1962, yaw=14, dy=-0.1, clear=12)
    L.prop("neon_star", 0, 2012, yaw=0, scale=1.25)
    L.prop("finish_arch", 0, 1902, clear=12)
    for x, z, yw, m in [(-128, 1862, 70, "chalet_a"), (-150, 1908, 80, "chalet_b"), (-146, 1960, 95, "chalet_a"), (128, 1902, -80, "chalet_a"), (136, 1948, -95, "chalet_b"), (116, 1992, -60, "chalet_a"), (-104, 1994, 40, "chalet_b"), (-52, 2004, 14, "chalet_b")]:
        L.prop(m, x, z, yaw=yw, dy=-0.4, clear=13)
    for x, z, yw in [(-30, 1930, 8), (-30, 1952, -6), (30, 1930, 4), (-20, 1974, 0), (22, 1980, -8), (40, 1948, 90)]:
        L.prop("light_string", x, z, yaw=yw)
    for x, z, yw in [(-40, 1940, 0), (-46, 1950, 30), (-38, 1962, -20), (36, 1944, 10), (44, 1938, -30)]:
        L.prop("picnic_table", x, z, yaw=yw)
    L.prop("campfire", 24, 1962); L.prop("bench", 20, 1965, yaw=50); L.prop("bench", 28, 1965, yaw=-50); L.prop("bench", 24, 1957, yaw=180)
    L.prop("snowman", -14, 1990, yaw=170); L.prop("ski_rack", -58, 1926, yaw=78); L.prop("ski_rack", -56, 1934, yaw=78); L.prop("bus", 176, 1880, yaw=70, clear=9)
    L.prop("billboard", -34, 1846, yaw=-14); L.prop("billboard", 182, 1330, yaw=10); L.prop("billboard", 84, 366, yaw=-6)
    for x in range(-60, 61, 12):
        if abs(x) > 8:
            L.prop("fence", x, 2030 + abs(x) * 0.1)
    # --- the balcony at the top
    p, d = mile.frame(24)
    L.prop("start_arch", p[0], p[1], yaw=heading(d))
    L.prop("neon_star", 34, 44, yaw=10, scale=0.8)
    L.prop("patrol_hut", -34, 70, yaw=20, clear=12); L.prop("campfire", -20, 86); L.prop("bench", -24, 88, yaw=70); L.prop("light_string", -16, 72, yaw=20)
    # --- corner signs, edge posts, floodlights
    for s in np.arange(210, 1260, 124.0):
        p, d = snake.frame(s + 26, 0)
        turn = np.cross(np.append(snake.dir_at(s), 0), np.append(snake.dir_at(s + 60), 0))[2]        # > 0 bends to the right
        side = -1 if turn > 0 else 1
        p, d = snake.frame(s + 34, side * 12.5)
        L.prop("neon_arrow", p[0], p[1], yaw=heading(d) + (0 if turn > 0 else 180))
    for run, step in ((mile, 26), (snake, 30), (last, 26)):
        for i, s in enumerate(np.arange(30, run.length - 30, step)):
            for side in (-1, 1):
                p, d = run.frame(s, side * (run.width * 0.5 + 1.2))
                L.prop("neon_post_a" if (i // 4) % 2 else "neon_post_b", p[0], p[1], yaw=0)
    for i, s in enumerate(range(60, 1200, 92)):
        side = 1 if i % 2 else -1
        p, d = prime.frame(s, side * 35)
        L.prop("flood_light", p[0], p[1], yaw=heading(np.array([-d[1], d[0]]) * -side - d * 0.35), clear=6)
    for i, s in enumerate(range(70, 1900, 118)):
        side = 1 if i % 2 else -1
        p, d = mile.frame(s, side * 23.5)
        L.prop("flood_light", p[0], p[1], yaw=heading(np.array([-d[1], d[0]]) * -side - d * 0.35), clear=6)
    for z in (1446, 1492, 1538):
        L.prop("flood_light", 221, z, yaw=heading((1, 0.1)), clear=5); L.prop("flood_light", 306, z, yaw=heading((-1, 0.1)), clear=5)
    for s in (60, 200, 340, 470):
        p, d = jib.frame(s, 26)
        L.prop("flood_light", p[0], p[1], yaw=heading((-1, 0.2)), clear=5)
    for run, st in ((prime, -0.75), (mile, -0.42), (snake, -0.8), (jib, -0.7), (last, -0.4)):
        c.edge_light(run, st, 6.0)


def gameplay(L, r):
    mile, prime, jib, snake, woods, last = (r[k] for k in ("mile", "prime", "jib", "snake", "firefly", "lastcall"))
    L.spawn_on("top", "The Balcony", mile, 6)
    L.spawn_on("prime", "Prime Time", prime, 60)
    L.spawn_on("snake", "The Snake", snake, 60)
    L.spawn_on("firefly", "Firefly Woods", woods, 40)
    L.spawn("pipes", "Twin Pipes", 262, 1408, (0, 1))
    L.spawn_on("jib", "Jib Alley", jib, 14)
    L.spawn("plaza", "The Plaza", 0, 1840, (0, 1))
    L.zone("plaza", "THE PLAZA", "Music till two", [(-240, 1810), (240, 1810), (260, 2048), (-260, 2048)])
    L.zone("pipes", "TWIN PIPES", "Big one, small one", [(212, 1395), (330, 1395), (330, 1600), (212, 1600)])
    L.zone("jib", "JIB ALLEY", "Yes, you can grind the bus", [(100, 1282), (180, 1282), (180, 1700), (60, 1810), (40, 1810)])
    L.zone("prime", "PRIME TIME", "Everybody's watching", [(60, 230), (200, 230), (196, 1282), (92, 1282)])
    L.zone("snake", "THE SNAKE", "Banked and fast", [(200, 200), (400, 260), (400, 1395), (206, 1395)])
    L.zone("firefly", "FIREFLY WOODS", "Follow the lanterns", [(-512, 240), (-180, 240), (-180, 1560), (-120, 1700), (-512, 1700)])
    L.zone("balcony", "THE BALCONY", "City lights below", [(-300, 0), (300, 0), (200, 230), (-180, 240)])
    L.zone("mile", "NEON MILE", "Fast and glowing", [(-180, 240), (60, 230), (92, 1282), (40, 1810), (-160, 1810), (-180, 1560)])
    q = lambda run, s, lat=0: run.frame(s, lat)[0]
    L.gap("THE BIG DIPPER", q(prime, 758), q(prime, 822), 10, 24, 3000)
    L.gap("RING TOSS", q(prime, 310), q(prime, 357), 8, 26, 1500)
    L.gap("BUS PASS", q(jib, 79, -9), q(jib, 122, -9), 10, 21, 2500)
    L.gap("BOX OFFICE", q(jib, 164, 12), q(jib, 207, 12), 9, 19, 2200)
    for run, s, lat, h in [(mile, 420, 0, 1.2), (mile, 1330, -16, 1.2), (prime, 740 + 34, 0, 9.0), (prime, 1110, 22, 1.2), (snake, 520, 0, 1.2), (snake, 1090, 0, 1.2), (woods, 420, 0, 1.2), (woods, 820, 0, 2.4),
                           (woods, 1330, 0, 1.2), (jib, 96, -9, 4.0), (last, 120, 0, 1.2)]:
        p = q(run, s, lat)
        L.reel(p[0], p[1], h)
    L.reel(PIPE[0], 1510, 1.4); L.reel(0, 40, 1.4); L.reel(66, 1962, 2.4)
    # --- missions (medal values are [gold, silver, bronze])
    L.mission("s_reel", "trick", "Show Reel", "Four clips for the edit. Any order, bails are fine.", L.start(prime, 60), goal=dict(z=1300), forgiving=True,
              tasks=[dict(do="grab", min=0.6), dict(do="spin", min=360), dict(do="grind", min=8), dict(do="butter", min=0.8)], medals=[1, 2, 4])
    L.mission("s_mile", "race", "Lights Out", "Beat the timer down the Neon Mile.", L.start(mile, 20), gates=L.gates(mile, 130, 1810, 18, 5, 8), medals=[80, 90, 108])
    L.mission("s_snake", "race", "Snake Bite", "Stay high on the banks.", L.start(snake, 60), gates=L.gates(snake, 170, 1470, 14, 0, 8), medals=[70, 80, 96])
    L.mission("s_prime", "score", "Prime Time", "One lap of the jump line, everyone's watching.", L.start(prime, 60), goal=dict(z=1300), time=90, medals=[50000, 26000, 10000])
    L.mission("s_ring", "trick", "Main Event", "Spin 540 or more over the Big Dipper and ride it out.", L.start(prime, 640), goal=dict(z=1080), spot=L.at(prime, 736), tasks=[dict(do="spin", min=540), dict(do="land", grade=2)], medals=[1, 3, 6])
    L.mission("s_pipe", "score", "Double Pipe", "Two pipes, one take. Pick your walls.", dict(x=262.0, z=1404.0, yaw=float(np.pi)), goal=dict(z=1598), time=60, medals=[42000, 20000, 6000])
    L.mission("s_jib", "grind", "Ticket To Slide", "Grind anything that isn't snow.", L.start(jib, 10), goal=dict(z=1790), time=70, medals=[62, 42, 20])
    L.mission("s_bus", "trick", "Bus Pass", "Clear the bus, then the containers.", L.start(jib, 6), goal=dict(z=1640), spot=L.at(jib, 70, -9), tasks=[dict(do="gap", count=2)], medals=[1, 3, 6])
    L.mission("s_woods", "collect", "Fireflies", "Every film can between the lanterns.", L.start(woods, 40), path=L.path(woods, 130, 1560, 105), time=170, medals=[92, 108, 136])
    L.mission("s_follow", "follow", "Juno After Dark", "Keep the pro in frame all the way to the plaza.", L.start(mile, 20), path=L.path(mile, 34, 1800, 12), speed=21, medals=[90, 78, 60])


def build(preview=False):
    c = terrain()
    r = runs(c)
    if preview:
        return c, r
    c.auto_rock(noise=0.14 * fbm(c.X / 24, c.Z / 24, 2, 81))
    c.soften(1.0, smoothstep(0.9, 1.5, c.slope()) * (1 - c.groom))
    c.drain()
    forest(c)
    L = Layout(c, "starlight", "Starlight Park", "Neon, big jumps and a very loud plaza.", conditions="night", order=2, vert="440 m", kind="Night park", music="night_shift", night=True)
    place(L, r)
    c.auto_rock(noise=0.14 * fbm(c.X / 24, c.Z / 24, 2, 81))
    gameplay(L, r)
    L.scatter_trees(spacing=8.2, snowline=2000, amber=0.03)
    L.scatter_rocks(spacing=13, base=0.004, rocky=0.24)
    return L
