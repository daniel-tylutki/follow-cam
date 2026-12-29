"""MeshKit: tiny helper around bmesh for flat-shaded, vertex-coloured low-poly models.

Author in Blender space: +X right, +Y FORWARD, +Z up, metres, origin on the ground. The glTF export turns that into
Godot's +X right, -Z forward, +Y up. Faces painted with glow=True go to a second material that the game renders unlit.
Vertex alpha is a material tag: 1 matte, 0.5 shiny, 0.25 shiny and tinted per instance (see shaders/prop.gdshader).
"""
import math
import random
import bpy
import bmesh
from mathutils import Matrix, Vector, Euler, noise
from . import palette as P


def _mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
    return m


class MeshKit:
    def __init__(self, name, seed=0):
        self.name = name
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.float_color.new("Color")
        self.rng = random.Random(seed or name)
        self.xf = Matrix.Identity(4)   # current transform for new parts
        self.groups = []               # (first vertex, count, {bone: weight}) recorded for skinned meshes
        self.bone = None               # bone (or {bone: weight}) that new parts are bound to

    # ---- colour -----------------------------------------------------------------------------------------
    def paint(self, faces, color, jitter=0.0, shiny=False, glow=False, tint=False, far=False):
        """color: hex, or list of hex picked per face. tint=True surfaces take a per-instance colour in game.
        glow=True is unlit; far=True as well means a distant light that fog does not swallow."""
        for f in faces:
            c = self.rng.choice(color) if isinstance(color, (list, tuple)) else color
            r, g, b, a = P.lin(c)
            k = 1.0 + self.rng.uniform(-jitter, jitter)
            f.material_index = (2 if far else 1) if glow else 0
            f.smooth = False
            for l in f.loops:
                l[self.col] = (min(r * k, 1), min(g * k, 1), min(b * k, 1), 0.25 if tint else 0.5 if shiny else 1.0)
        return faces

    def slot(self, faces, index, shade=1.0, jitter=0.0, shiny=False):
        """Paint with a palette slot instead of a colour (see shaders/rider.gdshader): R = slot, G = brightness / 2."""
        for f in faces:
            f.smooth = False
            k = shade * (1.0 + self.rng.uniform(-jitter, jitter))
            for l in f.loops:
                l[self.col] = ((index + 0.5) / 16.0, min(k * 0.5, 1.0), 0.0, 0.5 if shiny else 1.0)
        return faces

    def paint_where(self, faces, test, color, jitter=0.0, **kw):
        return self.paint([f for f in faces if test(f)], color, jitter, **kw)

    def snow(self, faces, up=0.62, color=None, jitter=0.012):
        """Cover upward-facing faces with snow."""
        for f in faces:
            f.normal_update()
        return self.paint([f for f in faces if f.normal.z > up], color or P.SNOW, jitter)

    # ---- primitives -------------------------------------------------------------------------------------
    def _add(self, verts, polys, color, jitter=0.0, fix=True, **kw):
        if self.bone is not None:
            self.groups.append((len(self.bm.verts), len(verts), self.bone if isinstance(self.bone, dict) else {self.bone: 1.0}))
        vs = [self.bm.verts.new(self.xf @ Vector(v)) for v in verts]
        fs = []
        for p in polys:
            try:
                fs.append(self.bm.faces.new([vs[i] for i in p]))
            except ValueError:
                pass
        if fix:
            bmesh.ops.recalc_face_normals(self.bm, faces=fs)
        else:
            for f in fs:
                f.normal_update()
        self.paint(fs, color, jitter, **kw)
        return fs

    def box(self, c, s, color, rot=None, taper=(1.0, 1.0), shear=(0.0, 0.0), jitter=0.0, **kw):
        """c: centre, s: full size. taper scales the top in x/y, shear offsets it."""
        hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
        v = []
        for z, tx, ty, ox, oy in ((-hz, 1, 1, 0, 0), (hz, taper[0], taper[1], shear[0], shear[1])):
            for x, y in ((-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy)):
                v.append(Vector((x * tx + ox, y * ty + oy, z)))
        if rot:
            m = Euler([math.radians(a) for a in rot]).to_matrix()
            v = [m @ p for p in v]
        v = [p + Vector(c) for p in v]
        return self._add(v, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)], color, jitter, **kw)

    def tube(self, pts, radii, seg, color, cap=True, squash=None, twist=0.0, jitter=0.0, **kw):
        """Loft circles along a polyline. radii: number or list; squash=(sx, sy) flattens the section."""
        pts = [Vector(p) for p in pts]
        if not hasattr(radii, "__len__"):
            radii = [radii] * len(pts)
        rings = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            up = Vector((0, 0, 1)) if abs(d.z) < 0.95 else Vector((0, 1, 0))
            r = d.cross(up).normalized()
            u = r.cross(d).normalized()
            ring = []
            for k in range(seg):
                a = 2 * math.pi * k / seg + twist
                sx, sy = squash or (1, 1)
                ring.append(p + r * math.cos(a) * radii[i] * sx + u * math.sin(a) * radii[i] * sy)
            rings.append(ring)
        return self.loft(rings, color, cap, jitter, **kw)

    def loft(self, rings, color, cap=True, jitter=0.0, **kw):
        n = len(rings[0])
        v = [p for r in rings for p in r]
        polys = []
        for i in range(len(rings) - 1):
            for k in range(n):
                a, b = i * n + k, i * n + (k + 1) % n
                polys.append((a, b, b + n, a + n))
        if cap:
            polys.append(tuple(reversed(range(n))))
            polys.append(tuple(range((len(rings) - 1) * n, len(rings) * n)))
        return self._add(v, polys, color, jitter, **kw)

    def cone(self, base, h, r, seg, color, wob=0.0, tip=None, cap=True, jitter=0.0, **kw):
        b = Vector(base)
        a0 = self.rng.uniform(0, 6.28)
        v = [b + Vector((math.cos(a0 + 2 * math.pi * k / seg), math.sin(a0 + 2 * math.pi * k / seg), 0)) * r * (1 + self.rng.uniform(-wob, wob))
             for k in range(seg)]
        v.append(b + Vector(tip or (0, 0, h)))
        polys = [(k, (k + 1) % seg, seg) for k in range(seg)]
        if cap:
            polys.append(tuple(reversed(range(seg))))
        return self._add(v, polys, color, jitter, **kw)

    def blob(self, c, r, subdiv, color, rough=0.0, freq=1.0, flat=None, jitter=0.0, seed=0.0, **kw):
        """Noisy icosphere. r: (rx, ry, rz). flat: clamp everything below this z."""
        tmp = bmesh.new()
        bmesh.ops.create_icosphere(tmp, subdivisions=subdiv, radius=1.0)
        v = []
        for p in tmp.verts:
            q = p.co.copy()
            q *= 1.0 + rough * noise.noise(q * freq + Vector((seed, seed * 1.7, -seed)))
            q = Vector((q.x * r[0], q.y * r[1], q.z * r[2])) + Vector(c)
            if flat is not None and q.z < flat:
                q.z = flat
            v.append(q)
        tmp.verts.index_update()
        polys = [tuple(x.index for x in f.verts) for f in tmp.faces]
        tmp.free()
        return self._add(v, polys, color, jitter, **kw)

    def prism(self, outline, y0, y1, color, axis="y", jitter=0.0, **kw):
        """Extrude a 2D outline [(a, z)] along y (or x)."""
        n = len(outline)
        mk = (lambda a, t, z: (a, t, z)) if axis == "y" else (lambda a, t, z: (t, a, z))
        v = [mk(a, y0, z) for a, z in outline] + [mk(a, y1, z) for a, z in outline]
        polys = [tuple(range(n)), tuple(reversed(range(n, 2 * n)))] + [(k, (k + 1) % n, (k + 1) % n + n, k + n) for k in range(n)]
        return self._add(v, polys, color, jitter, **kw)

    def surface(self, fn, us, vs, color, jitter=0.0, **kw):
        """Height surface z = fn(u, v) with u along +Y and v along +X, facing up."""
        v = [(x, u, fn(u, x)) for u in us for x in vs]
        n = len(vs)
        polys = []
        for i in range(len(us) - 1):
            for k in range(n - 1):
                a = i * n + k
                polys.append((a, a + 1, a + n + 1, a + n))
        fs = self._add(v, polys, color, jitter, fix=False, **kw)
        for f in fs:
            if f.normal.z < 0:
                f.normal_flip()
        return fs

    def at(self, loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        """Transform for the parts that follow; call with no arguments to reset."""
        self.xf = Matrix.Translation(loc) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() @ Matrix.Scale(scale, 4)
        return self

    # ---- output -----------------------------------------------------------------------------------------
    def to_object(self):
        bmesh.ops.triangulate(self.bm, faces=self.bm.faces[:])
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        used = {p.material_index for p in me.polygons}
        me.materials.append(_mat("vc"))
        if 1 in used or 2 in used:
            me.materials.append(_mat("glow"))
        if 2 in used:
            me.materials.append(_mat("glow_far"))
        me.color_attributes.active_color_index = 0
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        for first, count, bones in self.groups:
            for bone, w in bones.items():
                g = ob.vertex_groups.get(bone) or ob.vertex_groups.new(name=bone)
                g.add(list(range(first, first + count)), w, "REPLACE")
        self.bm.free()
        return ob
