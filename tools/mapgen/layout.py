"""Places everything that sits on the terrain and writes the map files the game loads.

Outputs per map in world/maps/data/: <id>.json (placements), <id>.height.bin, <id>.splat.bin, <id>.scatter.bin,
and <id>_map.png (trail map picture). Binary formats are documented in world/map_loader.gd.
"""
import json
import os
import struct
import zlib
import numpy as np
from geom import smoothstep, lerp, blur2d, write_png
import feature_defs as fd

HEIGHT_Q = 256.0  # heights are stored in 1/256 m steps
LEVEL = 9 if os.environ.get("FC_FINAL") else 4  # set FC_FINAL=1 for the smallest shipping files


# lamp light that comes with a prop: radius, strength, distance in front of it
LAMPS = {"lamp_post": (12, 1.0, 0), "flood_light": (34, 1.15, 15), "campfire": (9, 1.1, 0), "light_string": (12, 0.75, 0), "chalet_a": (15, 0.55, 0),
         "chalet_b": (14, 0.55, 0), "lodge": (26, 0.7, 0), "patrol_hut": (11, 0.5, 0), "station": (13, 0.6, 0), "ice_hut": (7, 0.7, 0), "mine": (13, 0.4, 0),
         "bus": (11, 0.6, 0), "stage": (20, -0.9, 6), "neon_ring": (13, -0.8, 0), "neon_star": (18, 0.6, 0), "neon_arrow": (8, -0.7, 1),
         "ledge": (6, -0.6, 0), "billboard": (8, 0.4, 2)}


# props that stand square on the slope instead of level: half the length they are measured over
TILTED = {"bus": 4.5, "ledge": 4.0, "container": 3.0, "picnic_table": 1.0, "crate": 0.5}


def yaw_of(d):
    """Godot yaw (radians) whose forward (-Z) points along the horizontal direction d."""
    return float(np.arctan2(-d[0], -d[1]))


class Layout:
    def __init__(self, canvas, mid, title, tagline, **meta):
        self.c, self.id, self.title = canvas, mid, title
        self.meta = dict(id=mid, title=title, tagline=tagline, **meta)
        self.features, self.rails, self.props, self.lifts = [], [], [], []
        self.zones, self.missions, self.reels, self.gaps, self.spawns = [], [], [], [], []
        self.blocks = []
        self.trees, self.rocks = [], []
        self.run_outs = []                            # (x, z, radius) without trees and rocks
        self.rng = np.random.default_rng(canvas.seed)

    # ---- helpers ----------------------------------------------------------------------------------------
    def y(self, x, z):
        return float(self.c.sample(x, z))

    @staticmethod
    def rot(d, deg):
        a = np.radians(deg)
        c, s = np.cos(a), np.sin(a)
        return np.array([d[0] * c - d[1] * s, d[0] * s + d[1] * c])

    # ---- park features ----------------------------------------------------------------------------------
    def shape(self, name, x, z, d, look="park", deck=True, margin=8.0):
        """Kicker, roller or pipe starting at (x, z) and running along d."""
        s = fd.SHAPES[name]
        d = np.asarray(d, float) / np.linalg.norm(d)
        if s["kind"] == "pipe":
            hw = fd.pipe_half_width(s) + s["deck"] + s["berm"]
        else:
            hw = s["W"] * 0.5 + s["berm"]
        tail = s.get("gap", 0.0) + s.get("land", 0.0) * 0.4 if deck else 3.0
        y0, k = self.c.pad(x, z, d, -8.0, s["L"] + tail, hw, margin)
        if deck and s["kind"] == "kicker" and s["deck"] > 0:
            self.c.hump(x, z, d, s["L"], s["gap"], s["land"], s["deck"], s["W"] * 0.5 + 1.0)
        f = dict(t=name, x=float(x), y=y0, z=float(z), dx=float(d[0]), dz=float(d[1]), k=k, look=look)
        self.features.append(f)
        if s["kind"] == "pipe":                       # the last air comes down behind the end
            self.run_outs += [(x + d[0] * (s["L"] + u), z + d[1] * (s["L"] + u), max(hw + 2.0, 22.0)) for u in range(0, 56, 8)]
        return f

    def on_run(self, run, s, name, lateral=0.0, turn=0.0, **kw):
        p, d = run.frame(s, lateral)
        return self.shape(name, p[0], p[1], self.rot(d, turn), **kw)

    def rail(self, kind, x, z, d, ramp=True, lift=0.0, pad=True, paint=0, ends=None):
        """ends=(h0, h1): span freely between the ground at both ends, h metres above it, instead of levelling the snow."""
        r = fd.RAILS[kind]
        d = np.asarray(d, float) / np.linalg.norm(d)
        L = r["pts"][-1][0]
        y0, k = self.c.pad(x, z, d, -9.0, L + 7.0, 2.4 + r["half"], 5.0) if pad else (self.y(x, z), 0.0)
        if ends:
            a, b = r["pts"][0][1], r["pts"][-1][1]
            g0, g1 = self.y(x, z) + ends[0], self.y(x + d[0] * L, z + d[1] * L) + ends[1]
            y0, k = g0 - a, (g1 - g0 - (b - a)) / L
            self.c.undercut(x, z, d, L, g0, g1, 3.4)
            us = np.linspace(0, L, 13)
            over = np.array([g0 + (g1 - g0) * u / L - self.y(x + d[0] * u, z + d[1] * u) for u in us])
            print("  %s clearance %.1f..%.1f m" % (kind, over.min(), over.max()))
            for u in us:
                self.clear(x + d[0] * u, z + d[1] * u, 5.5)
        if ramp:
            rs = fd.SHAPES["kicker_xs"]
            q = np.array([x, z]) - d * (rs["L"] + 0.9)
            self.features.append(dict(t="kicker_xs", x=float(q[0]), y=y0 - k * (rs["L"] + 0.9), z=float(q[1]),
                                      dx=float(d[0]), dz=float(d[1]), k=k, look="park"))
        pts = [[float(x + d[0] * u), float(y0 + k * u + h + lift), float(z + d[1] * u)] for u, h in r["pts"]]
        self.rails.append(dict(t=kind, x=float(x), y=y0 + lift, z=float(z), dx=float(d[0]), dz=float(d[1]), k=k, p=pts,
                               half=r["half"], paint=paint))
        return self.rails[-1]

    def rail_on(self, run, s, kind, lateral=0.0, turn=0.0, **kw):
        p, d = run.frame(s, lateral)
        return self.rail(kind, p[0], p[1], self.rot(d, turn), **kw)

    # ---- props ------------------------------------------------------------------------------------------
    def prop(self, model, x, z, yaw=0.0, scale=1.0, dy=0.0, y=None, clear=0.0):
        """yaw in degrees, 0 faces uphill (-Z)."""
        self.props.append(dict(m=model, x=float(x), y=None if y is None else float(y), z=float(z), yaw=float(yaw), s=float(scale), dy=float(dy)))
        if clear:
            self.clear(x, z, clear)
        return self.props[-1]

    def block(self, x, z, r, h):
        """Invisible solid post (radius, height), for the body of things that are rails to the game."""
        self.blocks.append([float(x), self.y(x, z), float(z), float(r), float(h)])

    def clear(self, x, z, r):
        w = self.c._win(x - r, x + r, z - r, z + r)
        m = np.hypot(self.c.X[w] - x, self.c.Z[w] - z) < r
        self.c.notree[w] = np.where(m, 1.0, self.c.notree[w])

    def lift(self, lid, name, bottom, top, spacing=118.0):
        """Chairlift. Tower heights are chosen so the cable always clears the snow and trees."""
        c = self.c
        b, t = np.array(bottom, float), np.array(top, float)
        for p in (b, t):
            c.flatten(p[0], p[1], 9, 12, 0.04, 20)
            self.clear(p[0], p[1], 24)
        d = (t - b) / np.linalg.norm(t - b)
        L = float(np.linalg.norm(t - b))
        n = max(2, int(round(L / spacing)))
        at = [L * i / n for i in range(n + 1)]
        for i in range(1, n):                       # towers step aside for the runs they cross
            def room(q):
                p = b + d * q
                return min([float(np.min(np.hypot(u.pts[:, 0] - p[0], u.pts[:, 1] - p[1]))) - u.width * 0.5 for u in c.runs] + [99.0])
            tries = sorted(np.arange(-0.44, 0.45, 0.04) * L / n, key=abs)
            good = [q for q in tries if room(at[i] + q) > 5.0]
            at[i] += good[0] if good else max(tries, key=lambda q: room(at[i] + q))
            if not good:
                print("  lift %s: tower %d stands %.1f m from a run" % (lid, i, room(at[i])))
        pts = [b + d * q for q in at]
        us = np.linspace(0, L, int(L / 4))
        line = b[None, :] + d[None, :] * us[:, None]
        for q in line[::3]:
            self.clear(q[0], q[1], 9.0)
        ground = c.sample(line[:, 0], line[:, 1])
        hs = [5.6] + [10.0] * (n - 1) + [5.6]
        ty = np.array([self.y(*p) for p in pts])
        for _ in range(40):
            cab = np.interp(us, at, ty + hs)
            low = cab - ground
            changed = False
            for i in range(n):
                m = (us > at[i] + 14) & (us < at[i + 1] - 14)
                if m.any() and low[m].min() < 7.0:
                    for j in (i, i + 1):
                        if 0 < j < n and hs[j] < 24:
                            hs[j] += 0.8
                            changed = True
            if not changed:
                break
        self.lifts.append(dict(id=lid, name=name, p=[[float(p[0]), float(y), float(p[1]), float(h)] for p, y, h in zip(pts, ty, hs)]))
        return self.lifts[-1]

    def move_lift(self, lid, posts):
        """Puts a finished lift somewhere else without touching terrain, trees or anything else on the map.
        posts: (x, z, height) from the bottom station to the top one."""
        l = next(q for q in self.lifts if q["id"] == lid)
        l["p"] = [[float(x), self.y(x, z), float(z), float(h)] for x, z, h in posts]

    # ---- gameplay ---------------------------------------------------------------------------------------
    def zone(self, zid, name, sub, poly):
        self.zones.append(dict(id=zid, name=name, sub=sub, poly=[[float(a), float(b)] for a, b in poly]))

    def spawn(self, sid, name, x, z, d):
        self.spawns.append(dict(id=sid, name=name, x=float(x), z=float(z), yaw=yaw_of(d)))

    def spawn_on(self, sid, name, run, s, lateral=0.0):
        p, d = run.frame(s, lateral)
        self.spawn(sid, name, p[0], p[1], d)

    def gap(self, name, a, b, ra=9.0, rb=14.0, pts=1500):
        """Named gap: leave the ground inside circle a, land inside circle b."""
        self.gaps.append(dict(name=name, a=[float(a[0]), float(a[1])], b=[float(b[0]), float(b[1])], ra=ra, rb=rb, pts=pts))

    def reel(self, x, z, h=1.2):
        self.reels.append([float(x), float(z), float(h)])

    def gates(self, run, s0, s1, n, swing=0.0, half=4.0):
        """Race gates down a run; swing > 0 alternates them left and right."""
        out = []
        for i, s in enumerate(np.linspace(s0, s1, n)):
            lat = swing * (1 if i % 2 else -1) if 0 < i < n - 1 else 0.0
            p, d = run.frame(s, lat)
            out.append([float(p[0]), float(p[1]), float(d[0]), float(d[1]), float(half if 0 < i < n - 1 else max(half, 7.0))])
        return out

    def path(self, run, s0, s1, step=14.0, lateral=0.0):
        n = max(2, int(abs(s1 - s0) / step))
        return [[float(v) for v in run.frame(s, lateral)[0]] for s in np.linspace(s0, s1, n)]

    def start(self, run, s, lateral=0.0):
        p, d = run.frame(s, lateral)
        return dict(x=float(p[0]), z=float(p[1]), yaw=yaw_of(d), run=run.id)

    def at(self, run, s, lateral=0.0):
        """A point on a run with its direction, for mission aim spots."""
        p, d = run.frame(s, lateral)
        return dict(x=float(p[0]), z=float(p[1]), dx=float(d[0]), dz=float(d[1]))

    def mission(self, mid, kind, name, brief, start, **kw):
        self.missions.append(dict(id=mid, type=kind, name=name, brief=brief, start=start, **kw))

    # ---- scatter ----------------------------------------------------------------------------------------
    def scatter_trees(self, spacing=7.0, amber=0.05, snowline=900.0, max_slope=0.95):
        c, rng = self.c, self.rng
        gx, gz = int(c.W / spacing), int(c.L / spacing)
        i, j = np.meshgrid(np.arange(gx), np.arange(gz))
        x = c.x0 + (i + 0.5 + rng.uniform(-0.42, 0.42, i.shape)) * spacing
        z = c.z0 + (j + 0.5 + rng.uniform(-0.42, 0.42, i.shape)) * spacing
        x, z = x.ravel(), z.ravel()
        sl = c.sample(x, z, c.slope())
        keep = (rng.random(x.size) < c.sample(x, z, c.density)) & (c.sample(x, z, c.notree) < 0.25) \
            & (sl < max_slope) & (c.sample(x, z, c.rock) < 0.45)
        x, z = x[keep], z[keep]
        y = c.sample(x, z)
        r = rng.random(x.size)
        dens = c.sample(x, z, c.density)
        t = np.zeros(x.size, int)                                   # pine_tall
        t[r > 0.45] = 1                                             # pine_wide
        t[(r > 0.80) | ((dens < 0.25) & (r > 0.55))] = 2            # pine_young, mostly on forest edges
        hi = smoothstep(snowline - 160, snowline + 60, y)
        t[rng.random(x.size) < hi * 0.85] = 3                       # pine_snow near the tree line
        t[rng.random(x.size) < 0.018] = 4                           # tree_dead
        t[(rng.random(x.size) < amber) & (y < snowline - 120)] = 5  # larch, the warm accent colour
        s = rng.uniform(0.78, 1.28, x.size) * lerp(1.0, 0.72, hi)
        yaw = rng.uniform(0, 2 * np.pi, x.size)
        self.trees = self._open(np.stack([x, y - 0.12, z, s, yaw, t.astype(float)], 1))

    def scatter_rocks(self, spacing=11.0, base=0.012, rocky=0.42, spires=0.12):
        c, rng = self.c, self.rng
        gx, gz = int(c.W / spacing), int(c.L / spacing)
        i, j = np.meshgrid(np.arange(gx), np.arange(gz))
        x = (c.x0 + (i + 0.5 + rng.uniform(-0.45, 0.45, i.shape)) * spacing).ravel()
        z = (c.z0 + (j + 0.5 + rng.uniform(-0.45, 0.45, i.shape)) * spacing).ravel()
        rk = blur2d(c.rock, 3.0)
        p = base + rocky * c.sample(x, z, rk)
        keep = (rng.random(x.size) < p) & (c.sample(x, z, c.groom) < 0.05) & (c.sample(x, z, c.ice) < 0.2)
        run_clear = np.zeros(x.size, bool)
        for run in c.runs:
            q = run.pts[::3]
            d2 = np.min((x[:, None] - q[None, :, 0]) ** 2 + (z[:, None] - q[None, :, 1]) ** 2, 1)
            run_clear |= d2 < (run.width * 0.5 + 2.5) ** 2
        for f in self.features:
            run_clear |= (x - f["x"]) ** 2 + (z - f["z"]) ** 2 < 30 ** 2
        for f in self.rails + self.props:
            run_clear |= (x - f["x"]) ** 2 + (z - f["z"]) ** 2 < 14 ** 2
        keep &= ~run_clear
        x, z = x[keep], z[keep]
        t = rng.choice([0, 1, 2], x.size, p=[0.4, 0.27, 0.33])
        t[(rng.random(x.size) < spires) & (c.sample(x, z, rk) > 0.4)] = 3
        s = rng.uniform(0.7, 1.5, x.size)
        self.rocks = self._open(np.stack([x, c.sample(x, z) - 0.25 * s, z, s, rng.uniform(0, 6.283, x.size), t.astype(float)], 1))

    def _open(self, items):
        """Takes out what stands in a run-out. Done last, so everything else on the map stays where it was."""
        free = np.ones(len(items), bool)
        for x, z, r in self.run_outs:
            free &= (items[:, 0] - x) ** 2 + (items[:, 2] - z) ** 2 > r * r
        return items[free]

    # ---- export -----------------------------------------------------------------------------------------
    def shade_forest(self):
        """Bake soft occlusion under tree cover into the splat map (cheap ambient occlusion)."""
        c = self.c
        a = np.zeros_like(c.H)
        for x, _, z, s, _, _ in self.trees:
            i, j = int((x - c.x0) / c.cell + 0.5), int((z - c.z0) / c.cell + 0.5)
            if 0 <= i < c.nx and 0 <= j < c.nz:
                a[j, i] += s
        a = blur2d(a, 1.7) * 9.0
        c.shade = np.clip(1.0 - 0.42 * np.clip(a, 0, 1), 0, 1).astype(np.float32)

    def bake_lights(self):
        for p in self.props:
            if p["m"] in LAMPS:
                r, g, ahead = LAMPS[p["m"]]
                a = np.radians(p["yaw"])
                self.c.light(p["x"] - np.sin(a) * ahead, p["z"] - np.cos(a) * ahead, r * p["s"], g)
        self.c.glow = np.clip(self.c.glow, -1.3, 1.5).astype(np.float32)

    def export(self, out_dir):
        c = self.c
        os.makedirs(out_dir, exist_ok=True)
        self.shade_forest()
        self.bake_lights()
        H = c.H.astype(np.float64)
        q = np.round(H * HEIGHT_Q).astype(np.int64)
        base = int(q[0, 0])
        q0 = np.pad(q - base, ((1, 0), (1, 0)))
        r = q0[1:, 1:] - q0[:-1, 1:] - q0[1:, :-1] + q0[:-1, :-1]  # 2D prediction residual
        assert np.abs(r).max() < 32767, np.abs(r).max()
        r = r.astype("<i4")  # stored wide so the game can decode it with one native cast
        node = 32  # min/max per 64 m block for terrain culling
        bx, bz = (c.nx - 1) // node, (c.nz - 1) // node
        mm = np.zeros((bz, bx, 2), "<f4")
        for j in range(bz):
            for i in range(bx):
                b = H[j * node:(j + 1) * node + 1, i * node:(i + 1) * node + 1]
                mm[j, i] = b.min(), b.max()
        blob = zlib.compress(r.tobytes() + mm.tobytes(), LEVEL)
        with open(os.path.join(out_dir, self.id + ".height.bin"), "wb") as f:
            f.write(struct.pack("<4sIIfffiII", b"FCH1", c.nx, c.nz, c.cell, c.x0, c.z0, base, r.nbytes + mm.nbytes, len(blob)))
            f.write(blob)
        # splat at half resolution: groomed, rock, ice, shade / lane offset (half floats) / glow
        s = slice(None, None, 2)
        sp = np.stack([c.groom[s, s], c.rock[s, s], c.ice[s, s], c.shade[s, s]], -1)
        sp = np.clip(sp * 255 + 0.5, 0, 255).astype(np.uint8)
        lane = np.stack([c.lane[s, s], c.glow[s, s]], -1).astype("<f2")
        raw = sp.tobytes() + lane.tobytes()
        blob = zlib.compress(raw, LEVEL)
        with open(os.path.join(out_dir, self.id + ".splat.bin"), "wb") as f:
            f.write(struct.pack("<4sIIII", b"FCS1", sp.shape[1], sp.shape[0], len(raw), len(blob)))
            f.write(blob)
        tr = np.asarray(self.trees, "<f4").reshape(-1, 6)
        rk = np.asarray(self.rocks, "<f4").reshape(-1, 6)
        raw = tr.tobytes() + rk.tobytes()
        blob = zlib.compress(raw, LEVEL)
        with open(os.path.join(out_dir, self.id + ".scatter.bin"), "wb") as f:
            f.write(struct.pack("<4sIIII", b"FCT1", len(tr), len(rk), len(raw), len(blob)))
            f.write(blob)
        for p in self.props:
            if p["m"] in TILTED and p["y"] is None:
                q, a = TILTED[p["m"]] * p["s"], np.radians(p["yaw"])
                f, b = self.y(p["x"] - np.sin(a) * q, p["z"] - np.cos(a) * q), self.y(p["x"] + np.sin(a) * q, p["z"] + np.cos(a) * q)
                p["y"], p["k"] = (f + b) / 2, (f - b) / (2 * q)
            if p["y"] is None:
                p["y"] = self.y(p["x"], p["z"])
            p["y"] += p.pop("dy", 0.0)
        data = dict(self.meta, size=[c.W, c.L], runs=[
            dict(id=u.id, name=u.name, diff=u.diff, width=u.width, groomed=u.groomed,
                 pts=[[round(float(a), 1), round(float(b), 1)] for a, b in u.pts[::4]] + [[round(float(v), 1) for v in u.pts[-1]]]) for u in c.runs],
            features=self.features, rails=self.rails, props=self.props, lifts=self.lifts, zones=self.zones,
            missions=self.missions, reels=[[a, self.y(a, b) + h, b] for a, b, h in self.reels], gaps=self.gaps,
            spawns=self.spawns, blocks=self.blocks)
        with open(os.path.join(out_dir, self.id + ".json"), "w", newline="\n") as f:
            json.dump(_round(data), f, separators=(",", ":"))
        self.trail_map(os.path.join(out_dir, self.id + "_map.png"))
        return dict(trees=len(tr), rocks=len(rk), features=len(self.features), rails=len(self.rails), props=len(self.props),
                    drop=round(float(H.max() - H.min())), kb={e: os.path.getsize(os.path.join(out_dir, self.id + e)) // 1024
                                                              for e in (".height.bin", ".splat.bin", ".scatter.bin", ".json", "_map.png")})

    def hillshade(self, step=1):
        c = self.c
        H = c.H[::step, ::step]
        gz, gx = np.gradient(H, c.cell * step)
        n = np.stack([-gx, np.ones_like(gx), -gz], -1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        sun = np.array([-0.62, 0.62, -0.42]); sun /= np.linalg.norm(sun)
        return np.clip((n * sun).sum(-1), 0, 1), n

    def trail_map(self, path, step=2):
        """Painted picture for the in-game trail map (runs and icons are drawn on top by the UI)."""
        c = self.c
        l, n = self.hillshade(step)
        l = np.clip((l - 0.25) / 0.6, 0, 1)[..., None]
        s = slice(None, None, step)
        img = lerp(np.array([0.50, 0.62, 0.86]), np.array([0.97, 0.985, 1.0]), l)
        rock = c.rock[s, s][..., None]
        img = lerp(img, np.array([0.40, 0.42, 0.52]) * (0.55 + 0.7 * l), np.clip(rock, 0, 1) * 0.85)
        ice = c.ice[s, s][..., None]
        img = lerp(img, np.array([0.62, 0.84, 0.95]), ice * 0.8)
        dens = 1.0 - c.shade[s, s][..., None]
        img = lerp(img, np.array([0.16, 0.38, 0.40]) * (0.75 + 0.45 * l), np.clip(dens * 2.1, 0, 0.9))
        groom = c.groom[s, s][..., None]
        img = lerp(img, np.clip(img * 1.04 + 0.03, 0, 1), groom)
        glow = np.clip(c.glow[s, s], 0, 1)[..., None]
        if self.meta.get("night"):
            neon = np.clip(-c.glow[s, s], 0, 1)[..., None]
            img = img * np.array([0.34, 0.41, 0.74]) + glow * np.array([0.52, 0.40, 0.22]) + neon * np.array([0.42, 0.16, 0.42])
        write_png(path, np.clip(img * 255, 0, 255).astype(np.uint8))


def _round(o):
    if isinstance(o, float):
        return round(o, 3)
    if isinstance(o, dict):
        return {k: _round(v) for k, v in o.items()}
    if isinstance(o, (list, tuple)):
        return [_round(v) for v in o]
    if isinstance(o, np.floating):
        return round(float(o), 3)
    if isinstance(o, np.integer):
        return int(o)
    return o
