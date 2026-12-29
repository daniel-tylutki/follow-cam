"""Terrain canvas: a height grid plus material masks, and the sculpting operations maps are written with.

Conventions: x is across the slope, z grows DOWNHILL, y is up. Rows of every array follow z, columns follow x.
"right" of a direction d=(dx, dz) is (-dz, dx), matching Godot (forward x up).
"""
import numpy as np
from geom import smoothstep, lerp, catmull, arclen, gauss1d, blur2d
import feature_defs as fd


class Run:
    """A named piste: a spline with a width, carved into the terrain and later used by missions and the AI."""

    def __init__(self, rid, name, diff, pts, width, groomed=True, step=3.0):
        self.id, self.name, self.diff = rid, name, diff
        self.width, self.groomed = width, groomed
        self.pts = catmull(pts, step)
        self.s = arclen(self.pts)
        self.length = float(self.s[-1])
        self.prof = None

    def at(self, s):
        s = np.clip(s, 0, self.length)
        return np.array([np.interp(s, self.s, self.pts[:, 0]), np.interp(s, self.s, self.pts[:, 1])])

    def dir_at(self, s, span=8.0):
        d = self.at(s + span) - self.at(s - span)
        return d / max(1e-6, np.linalg.norm(d))

    def frame(self, s, lateral=0.0):
        p, d = self.at(s), self.dir_at(s)
        return p + np.array([-d[1], d[0]]) * lateral, d

    def s_at_z(self, z):
        """Arc length where the run crosses a given downhill distance (runs are monotonic enough in z)."""
        return float(np.interp(z, self.pts[:, 1], self.s))


class Canvas:
    def __init__(self, name, width, length, cell=2.0, seed=1):
        self.name, self.cell, self.W, self.L, self.seed = name, cell, width, length, seed
        self.x0, self.z0 = -width / 2.0, 0.0
        self.nx, self.nz = int(round(width / cell)) + 1, int(round(length / cell)) + 1
        self.xs = self.x0 + np.arange(self.nx) * cell
        self.zs = self.z0 + np.arange(self.nz) * cell
        X, Z = np.meshgrid(self.xs, self.zs)
        self.X, self.Z = X.astype(np.float32), Z.astype(np.float32)
        z = lambda v=0.0: np.full((self.nz, self.nx), v, np.float32)
        self.H, self.groom, self.rock, self.ice, self.glow = z(), z(), z(), z(), z()
        self.shade = z(1.0)
        self.notree = z()
        self.lane, self._lane_d = z(), z(1e9)
        self.density = z()
        self.runs = []

    # ---- sampling ---------------------------------------------------------------------------------------
    def sample(self, x, z, arr=None):
        a = self.H if arr is None else arr
        fx = np.clip((np.asarray(x, np.float64) - self.x0) / self.cell, 0, self.nx - 1.001)
        fz = np.clip((np.asarray(z, np.float64) - self.z0) / self.cell, 0, self.nz - 1.001)
        i, j = np.floor(fx).astype(int), np.floor(fz).astype(int)
        u, v = fx - i, fz - j
        return ((a[j, i] * (1 - u) + a[j, i + 1] * u) * (1 - v) + (a[j + 1, i] * (1 - u) + a[j + 1, i + 1] * u) * v)

    def _win(self, xa, xb, za, zb):
        i0 = max(0, int((min(xa, xb) - self.x0) / self.cell)); i1 = min(self.nx, int((max(xa, xb) - self.x0) / self.cell) + 2)
        j0 = max(0, int((min(za, zb) - self.z0) / self.cell)); j1 = min(self.nz, int((max(za, zb) - self.z0) / self.cell) + 2)
        return slice(j0, max(j0, j1)), slice(i0, max(i0, i1))

    def polyline_field(self, pts, maxd):
        """Distance, signed lateral offset and arc length to a dense polyline (inf outside maxd)."""
        D = np.full(self.H.shape, 1e9, np.float32)
        S, V = np.zeros_like(D), np.zeros_like(D)
        s = arclen(pts)
        for k in range(len(pts) - 1):
            a, b = pts[k], pts[k + 1]
            w = self._win(min(a[0], b[0]) - maxd, max(a[0], b[0]) + maxd, min(a[1], b[1]) - maxd, max(a[1], b[1]) + maxd)
            px, pz = self.X[w] - a[0], self.Z[w] - a[1]
            if px.size == 0:
                continue
            d = b - a
            L = max(1e-6, np.hypot(*d))
            ux, uz = d / L
            t = np.clip(px * ux + pz * uz, 0, L)
            ex, ez = px - t * ux, pz - t * uz
            d2 = ex * ex + ez * ez
            m = d2 < D[w]
            D[w][m] = d2[m]
            S[w][m] = (s[k] + t)[m]
            V[w][m] = np.where(px * -uz + pz * ux >= 0, 1.0, -1.0)[m]
        far = D > maxd * maxd
        D = np.sqrt(D)
        D[far] = 1e9
        return D, V * np.where(far, 0, D), S

    # ---- large shapes -----------------------------------------------------------------------------------
    def profile(self, zs, hs, smooth=60.0):
        """Base fall line: elevation as a function of z."""
        zz = np.arange(self.nz) * self.cell
        h = gauss1d(np.interp(zz, zs, hs), smooth / self.cell)
        self.H += h[:, None].astype(np.float32)

    def ridge(self, pts, height, width, taper=140.0, sharp=2.0, rough=None):
        p = catmull(pts, 12.0)
        D, _, S = self.polyline_field(p, width * 2.4)
        L = arclen(p)[-1]
        env = smoothstep(0, taper, S) * smoothstep(0, taper, L - S)
        g = np.where(D < 1e8, np.exp(-(D / width) ** sharp), 0.0)
        if rough is not None:
            g = g * (1.0 + rough)
        self.H += (height * g * env).astype(np.float32)

    def gully(self, pts, depth, flat, half, taper=120.0):
        """U-shaped channel; its walls are the natural half pipe."""
        p = catmull(pts, 6.0)
        D, _, S = self.polyline_field(p, half * 1.3)
        L = arclen(p)[-1]
        env = smoothstep(0, taper, S) * smoothstep(0, taper, L - S)
        w = np.where(D < 1e8, 1.0 - smoothstep(flat, half, D), 0.0)
        self.H -= (depth * w * env).astype(np.float32)

    def cliff(self, pts, drop, back=70.0, seed=0):
        """Cliff band: the uphill side is raised into a bench so the landing keeps the natural pitch."""
        p = catmull(pts, 4.0)
        D, V, S = self.polyline_field(p, back * 2.5)
        L = arclen(p)[-1]
        d = p[-1] - p[0]
        # "right" of the band has z component d[0]: positive means the right side is downhill
        s_up = np.where(D < 1e8, -V if d[0] > 0 else V, 0.0)
        env = smoothstep(0, 26, S) * smoothstep(0, 26, L - S)
        g = smoothstep(-1.2, 1.2, s_up) * np.exp(-np.clip(s_up, 0, None) / back)
        self.H += np.where(D < 1e8, drop * g * env, 0.0).astype(np.float32)
        face = np.where((D < 4.0) & (env > 0.35), 1.0, 0.0)
        self.rock = np.maximum(self.rock, face.astype(np.float32))
        self.notree = np.maximum(self.notree, np.where(D < 26, 1.0, 0.0).astype(np.float32))

    def crevasse(self, pts, depth=9.0, half=6.5, lip=1.6, taper=46.0):
        """Open slot in the ice, listed from its high end to its low end. The floor always runs down to the low end and
        out into the open slope, so falling in is a detour and never a trap. Call after drain()."""
        p = catmull(pts, 2.0)
        D, V, S = self.polyline_field(p, 60.0)
        L = arclen(p)[-1]
        s = np.linspace(0, L, len(p))
        h = gauss1d(self.sample(p[:, 0], p[:, 1]), 4.0)
        f = h - depth * smoothstep(0, 26, s) * smoothstep(0, taper, L - s)
        for i in range(1, len(f)):
            f[i] = min(f[i], f[i - 1] - 0.05 * (s[1] - s[0]))
        d = p[-1] - p[0]
        up = np.where(D < 1e8, -V if d[0] > 0 else V, 0.0)                       # > 0 on the uphill side
        env = smoothstep(6, 34, S) * smoothstep(6, taper, L - S)
        self.H += np.where(D < 1e8, lip * env * smoothstep(half - 1, half + 3, up) * np.exp(-np.clip(up - half, 0, None) / 17.0), 0).astype(np.float32)
        w = np.where(D < 1e8, 1.0 - smoothstep(half - 2.6, half, D), 0.0) * smoothstep(0, 10, S)
        self.H = lerp(self.H, np.minimum(self.H, np.interp(S, s, f)), w).astype(np.float32)
        near = np.where(D < half + 1.0, 1.0, 0.0) * smoothstep(8, 24, S) * smoothstep(8, 30, L - S)
        self.ice = np.maximum(self.ice, near.astype(np.float32))
        self.notree = np.maximum(self.notree, (D < 24).astype(np.float32))
        self.rock *= (1.0 - (D < half + 4)).astype(np.float32)

    def lake(self, cx, cz, rx, rz, level=None, margin=46.0):
        """Flat frozen water with a natural shore."""
        a = np.arctan2(self.Z - cz, self.X - cx)
        wob = 1.0 + 0.10 * np.sin(a * 3 + 1.3) + 0.06 * np.sin(a * 5 + 0.4)
        r = np.sqrt(((self.X - cx) / rx) ** 2 + ((self.Z - cz) / rz) ** 2) / wob
        d = (r - 1.0) * min(rx, rz)
        if level is None:
            level = float(np.mean(self.H[r < 1.0]))
        w = 1.0 - smoothstep(0.0, margin, d)
        self.H = lerp(self.H, level, w).astype(np.float32)
        self.ice = np.maximum(self.ice, (1.0 - smoothstep(-3.0, 1.0, d)).astype(np.float32))
        self.notree = np.maximum(self.notree, (d < 7).astype(np.float32))
        return level

    def flatten(self, cx, cz, rx, rz, slope_z=0.0, margin=40.0, level=None, yaw=0.0):
        """Building bench: a plane (optionally tilted downhill) blended into its surroundings."""
        c, s = np.cos(yaw), np.sin(yaw)
        lx = (self.X - cx) * c + (self.Z - cz) * s
        lz = -(self.X - cx) * s + (self.Z - cz) * c
        qx, qz = np.abs(lx) - rx, np.abs(lz) - rz
        d = np.hypot(np.clip(qx, 0, None), np.clip(qz, 0, None)) + np.minimum(np.maximum(qx, qz), 0)
        if level is None:
            level = float(self.sample(cx, cz))
        tgt = level - slope_z * (self.Z - cz)
        w = 1.0 - smoothstep(0.0, margin, d)
        self.H = lerp(self.H, tgt, w).astype(np.float32)
        return level

    # ---- runs -------------------------------------------------------------------------------------------
    def carve(self, run, margin=26.0, smooth=34.0, smin=0.05, smax=0.75, strength=1.0, roll=0.0, roll_len=62.0,
              bank=0.5, taper=36.0, end_taper=True, bank_max=0.24):
        """Blend the terrain onto a smoothed, always-descending longitudinal profile along the run."""
        self.runs.append(run)
        p, s = run.pts, run.s
        ds = s[1] - s[0]
        h = gauss1d(self.sample(p[:, 0], p[:, 1]), smooth / ds)
        for i in range(1, len(h)):
            h[i] = min(h[i], h[i - 1] - smin * ds)
            h[i] = max(h[i], h[i - 1] - smax * ds)
        h = gauss1d(h, 12.0 / ds)
        if roll:
            h = h + roll * np.sin(2 * np.pi * s / roll_len + run.length) * smoothstep(0, 90, s) * smoothstep(0, 90, run.length - s)
        ang = np.unwrap(np.arctan2(np.gradient(p[:, 1]), np.gradient(p[:, 0])))
        curv = gauss1d(np.gradient(ang) / ds, 24.0 / ds)  # + turns toward "right"
        cam = np.clip(curv * 16.0 ** 2 / 9.8 * bank, -bank_max, bank_max)
        hw = run.width * 0.5
        D, V, S = self.polyline_field(p, hw + margin + 4)
        P = np.interp(S, s, h) - np.interp(S, s, cam) * np.clip(V, -hw - 8, hw + 8)
        w = np.where(D < 1e8, 1.0 - smoothstep(hw * 0.86, hw + margin, D), 0.0) * strength
        L = run.length
        if end_taper:
            w = w * smoothstep(0, taper, S) * smoothstep(0, taper, L - S)
        self.H = lerp(self.H, P, w).astype(np.float32)
        inside = np.where(D < 1e8, 1.0 - smoothstep(hw - 1.5, hw + 1.0, D), 0.0)
        if run.groomed:
            self.groom = np.maximum(self.groom, inside.astype(np.float32))
            m = D < np.minimum(self._lane_d, hw + 4)
            self.lane[m] = V[m]
            self._lane_d[m] = D[m]
        self.rock *= (1.0 - inside * (1.0 if run.groomed else 0.75)).astype(np.float32)
        clear = np.where(D < 1e8, 1.0 - smoothstep(hw + 1.0, hw + 7.0, D), 0.0)
        self.notree = np.maximum(self.notree, clear.astype(np.float32))
        run.prof = h

    def light(self, x, z, r, strength=1.0):
        """Lamp light on the snow after dark. Negative strength is neon."""
        w = self._win(x - r, x + r, z - r, z + r)
        g = np.clip(1.0 - np.hypot(self.X[w] - x, self.Z[w] - z) / r, 0, 1)
        self.glow[w] += (strength * g * g * (3 - 2 * g)).astype(np.float32)

    def edge_light(self, run, strength=-0.7, spread=5.0, s0=0.0, s1=1e9):
        """Neon wash along both edges of a run."""
        D, _, S = self.polyline_field(run.pts, run.width * 0.5 + spread * 3)
        g = np.where((D < 1e8) & (S > s0) & (S < s1), np.exp(-((D - run.width * 0.5) / spread) ** 2), 0.0)
        self.glow += (strength * g).astype(np.float32)

    def pad(self, x, z, d, u0, u1, half_w, margin=9.0):
        """Plane along direction d between u0..u1 so a rigid feature sits flush. Returns (height, slope) at u=0."""
        d = np.asarray(d, float)
        r = np.array([-d[1], d[0]])
        ext = max(abs(u0), abs(u1)) + half_w + margin + 6
        w = self._win(x - ext, x + ext, z - ext, z + ext)
        U = (self.X[w] - x) * d[0] + (self.Z[w] - z) * d[1]
        V = (self.X[w] - x) * r[0] + (self.Z[w] - z) * r[1]
        us = np.linspace(u0, u1, 24)
        hs = self.sample(x + d[0] * us, z + d[1] * us)
        k, h0 = np.polyfit(us, hs, 1)
        qx, qz = np.abs(V) - half_w, np.abs(U - (u0 + u1) / 2) - (u1 - u0) / 2
        dist = np.hypot(np.clip(qx, 0, None), np.clip(qz, 0, None))
        b = 1.0 - smoothstep(0.0, margin, dist)
        self.H[w] = lerp(self.H[w], h0 + k * U, b)
        self.notree[w] = np.maximum(self.notree[w], (dist < margin * 0.6).astype(np.float32))
        return float(h0), float(k)

    def undercut(self, x, z, d, L, y0, y1, depth, half_w=5.0, margin=16.0):
        """Dig the snow away under a span from height y0 at (x, z) to y1 after L metres, so nothing pokes through it."""
        d = np.asarray(d, float)
        r = np.array([-d[1], d[0]])
        ext = L + half_w + margin
        w = self._win(x - ext, x + ext, z - ext, z + ext)
        U = (self.X[w] - x) * d[0] + (self.Z[w] - z) * d[1]
        V = np.abs((self.X[w] - x) * r[0] + (self.Z[w] - z) * r[1])
        t = np.clip(U / L, 0, 1)
        floor = y0 + (y1 - y0) * t - depth * smoothstep(0.0, 0.16, t) * (1.0 - 0.35 * smoothstep(0.8, 1.0, t))
        b = smoothstep(0.5, 9.0, U) * (1.0 - smoothstep(L + 1.0, L + 14.0, U)) * (1.0 - smoothstep(half_w, half_w + margin, V))
        self.H[w] = lerp(self.H[w], np.minimum(self.H[w], floor), b).astype(np.float32)

    def hump(self, x, z, d, L, gap, land, deck, half_w):
        """Snow deck after a kicker lip: flat table, then a steeper landing that blends back out."""
        d = np.asarray(d, float)
        r = np.array([-d[1], d[0]])
        ext = L + gap + land + half_w + 8
        w = self._win(x - ext, x + ext, z - ext, z + ext)
        U = (self.X[w] - x) * d[0] + (self.Z[w] - z) * d[1]
        V = (self.X[w] - x) * r[0] + (self.Z[w] - z) * r[1]
        along = smoothstep(L - 0.4, L + 2.2, U) * (1.0 - smoothstep(L + gap, L + gap + land, U))
        side = 1.0 - smoothstep(half_w, half_w + 6.0, np.abs(V))
        self.H[w] += (deck * along * side).astype(np.float32)

    # ---- finishing --------------------------------------------------------------------------------------
    def drain(self, eps=0.05, step=4):
        """Fill closed pits so that every point of the mountain has a downhill way to the bottom edge.

        Priority flood on a coarse grid, starting from the last row; `eps` is the gentlest slope left behind
        (zero on ice). Without this a skier can glide into a hollow and never get out.
        """
        import heapq
        h = self.H[::step, ::step].astype(float)
        ice = self.ice[::step, ::step] > 0.4
        nz, nx = h.shape
        d = self.cell * step
        out = np.full(h.shape, np.inf)
        heap = [(h[-1, i], nz - 1, i) for i in range(nx)]
        for v, j, i in heap:
            out[j, i] = v
        heapq.heapify(heap)
        hl, il = h.tolist(), ice.tolist()
        ol = out.tolist()
        around = [(-1, 0, d), (1, 0, d), (0, -1, d), (0, 1, d), (-1, -1, d * 1.414), (-1, 1, d * 1.414), (1, -1, d * 1.414), (1, 1, d * 1.414)]
        while heap:
            v, j, i = heapq.heappop(heap)
            if v > ol[j][i]:
                continue
            for dj, di, w in around:
                a, b = j + dj, i + di
                if 0 <= a < nz and 0 <= b < nx:
                    e = 0.0 if il[a][b] or il[j][i] else eps * w
                    q = hl[a][b]
                    if v + e > q:
                        q = v + e
                    if q < ol[a][b] - 1e-6:
                        ol[a][b] = q
                        heapq.heappush(heap, (q, a, b))
        fill = np.maximum(np.array(ol) - h, 0.0)
        fill = blur2d(fill, 0.7)
        J, I = np.meshgrid(np.linspace(0, nz - 1, self.nz), np.linspace(0, nx - 1, self.nx), indexing="ij")
        j0, i0 = np.minimum(J.astype(int), nz - 2), np.minimum(I.astype(int), nx - 2)
        t, s = I - i0, J - j0
        up = (fill[j0, i0] * (1 - t) + fill[j0, i0 + 1] * t) * (1 - s) + (fill[j0 + 1, i0] * (1 - t) + fill[j0 + 1, i0 + 1] * t) * s
        self.H += up.astype(np.float32)
        return float(up.max())

    def slope(self):
        gz, gx = np.gradient(self.H, self.cell)
        return np.hypot(gx, gz)

    def auto_rock(self, lo=0.95, hi=1.25, noise=None):
        s = self.slope()
        if noise is not None:
            s = s + noise
        r = smoothstep(lo, hi, s) * (1.0 - np.clip(self.groom, 0, 1))
        self.rock = np.clip(np.maximum(self.rock, r), 0, 1).astype(np.float32)

    def soften(self, sigma=0.8, where=None):
        b = blur2d(self.H, sigma)
        self.H = b if where is None else lerp(self.H, b, where).astype(np.float32)
