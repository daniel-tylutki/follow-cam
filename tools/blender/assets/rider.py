"""The skier/snowboarder: one skinned mesh, 15 unparented bones, palette-indexed colours.

Every bone points straight up in Blender, so its rest basis is identity in Godot and the game can pose joints directly
(player/visual/rider_rig.gd solves the limbs). Rest pose: standing, arms hanging, facing +Y, soles at z = 0.
Colours are palette slots, not RGB, so outfits are swapped by changing a uniform. Slots:
0 jacket 1 jacket accent 2 pants 3 pants accent 4 gloves 5 boots 6 hat 7 hat accent 8 goggle frame 9 lens 10 skin
11 ski/board 12 ski accent 13 metal 14 black 15 white
"""
import math
import bpy
from mathutils import Vector
from lib.meshkit import MeshKit

JOINTS = {
    "pelvis": (0, 0, 0.93), "chest": (0, 0, 1.06), "head": (0, 0.01, 1.47),
    "uarm_l": (-0.215, 0, 1.38), "farm_l": (-0.215, 0, 1.10), "hand_l": (-0.215, 0, 0.84),
    "uarm_r": (0.215, 0, 1.38), "farm_r": (0.215, 0, 1.10), "hand_r": (0.215, 0, 0.84),
    "thigh_l": (-0.105, 0, 0.90), "shin_l": (-0.105, 0, 0.50), "foot_l": (-0.105, 0, 0.12),
    "thigh_r": (0.105, 0, 0.90), "shin_r": (0.105, 0, 0.50), "foot_r": (0.105, 0, 0.12),
}


def _ring(c, rx, ry, n, twist=0.0):
    return [Vector((c[0] + math.cos(2 * math.pi * i / n + twist) * rx, c[1] + math.sin(2 * math.pi * i / n + twist) * ry, c[2])) for i in range(n)]


def _limb(k, rows, n, slot, shade=1.0, jitter=0.03, cap=True):
    """rows: [(centre, rx, ry, {bone: weight})] from top to bottom."""
    first = len(k.bm.verts)
    k.bone = None
    fs = k.loft([_ring(c, rx, ry, n) for c, rx, ry, _ in rows], "ffffff", cap)
    for i, (_, _, _, w) in enumerate(rows):
        k.groups.append((first + i * n, n, w))
    return k.slot(fs, slot, shade, jitter)


def rider(name):
    k = MeshKit(name)
    # torso: jacket with a flared hem over the hips
    t = [((0, -0.005, 1.475), 0.085, 0.080, {"chest": 1}), ((0, -0.01, 1.43), 0.185, 0.120, {"chest": 1}), ((0, -0.01, 1.30), 0.215, 0.140, {"chest": 1}),
         ((0, 0, 1.12), 0.195, 0.135, {"chest": 0.75, "pelvis": 0.25}), ((0, 0, 1.00), 0.205, 0.150, {"pelvis": 0.8, "chest": 0.2}),
         ((0, 0, 0.84), 0.235, 0.180, {"pelvis": 1})]
    fs = _limb(k, t, 9, 0)
    for f in fs:  # accent yoke across the shoulders, darker hem
        z = f.calc_center_median().z
        if z > 1.36:
            k.slot([f], 1, 1.0, 0.02)
        elif z < 0.90:
            k.slot([f], 0, 0.86, 0.02)
    k.bone = "chest"
    k.slot(k.tube([(0, -0.085, 1.44), (0, -0.115, 1.38)], [0.115, 0.075], 7, "ffffff", squash=(1, 0.8)), 1, 0.92)     # hood
    k.slot(k.tube([(0, 0.0, 1.45), (0, 0.012, 1.515)], [0.098, 0.090], 8, "ffffff"), 0, 1.05)                         # collar
    k.slot(k.box((0, -0.185, 1.25), (0.26, 0.13, 0.36), "ffffff", taper=(0.82, 0.75)), 3, 1.0, 0.03)                  # backpack
    k.slot(k.box((0, -0.255, 1.20), (0.17, 0.045, 0.19), "ffffff"), 1, 0.9)
    for s in (-1, 1):
        k.slot(k.box((s * 0.105, 0.115, 1.29), (0.035, 0.03, 0.27), "ffffff", rot=(-8, 0, 0)), 3, 0.9)
    k.slot(k.box((0, 0.138, 1.20), (0.018, 0.012, 0.42), "ffffff", rot=(3, 0, 0)), 15, 0.95)                           # zip
    for s, L in ((-1, "l"), (1, "r")):
        # baggy leg: hip, thigh, knee, shin, cuff over the boot
        x = 0.105 * s
        _limb(k, [((x * 0.92, 0, 0.93), 0.112, 0.125, {"thigh_" + L: 0.7, "pelvis": 0.3}), ((x, 0.004, 0.72), 0.106, 0.116, {"thigh_" + L: 1}),
                  ((x, 0.012, 0.545), 0.092, 0.100, {"thigh_" + L: 0.85, "shin_" + L: 0.15}), ((x, 0.014, 0.50), 0.092, 0.102, {"thigh_" + L: 0.5, "shin_" + L: 0.5}),
                  ((x, 0.008, 0.45), 0.090, 0.096, {"thigh_" + L: 0.15, "shin_" + L: 0.85}), ((x, -0.004, 0.30), 0.094, 0.102, {"shin_" + L: 1}),
                  ((x, -0.004, 0.17), 0.108, 0.122, {"shin_" + L: 1})], 8, 2)
        k.bone = "shin_" + L
        k.slot(k.box((x + s * 0.088, 0, 0.34), (0.022, 0.05, 0.26), "ffffff"), 3)
        k.bone = "thigh_" + L
        k.slot(k.box((x + s * 0.100, 0, 0.70), (0.030, 0.13, 0.14), "ffffff"), 3, 1.0)                                # cargo pocket
        # boot
        k.bone = "foot_" + L
        k.slot(k.tube([(x, -0.015, 0.05), (x, -0.030, 0.27)], [0.088, 0.078], 8, "ffffff", squash=(0.92, 1.1)), 5, 1.0, 0.02)
        k.slot(k.box((x, 0.065, 0.075), (0.125, 0.30, 0.13), "ffffff", taper=(0.84, 0.72), shear=(0, -0.03)), 5, 1.0, 0.02)
        k.slot(k.box((x, 0.03, 0.012), (0.120, 0.33, 0.026), "ffffff"), 14)
        for z, y in ((0.10, 0.10), (0.165, 0.052), (0.225, 0.040)):
            k.slot(k.box((x, y, z), (0.135, 0.035, 0.020), "ffffff", rot=(-24, 0, 0)), 13, 1.0, shiny=True)
        # sleeve
        a = 0.215 * s
        _limb(k, [((a * 0.93, 0, 1.425), 0.070, 0.078, {"uarm_" + L: 0.6, "chest": 0.4}), ((a, 0, 1.36), 0.086, 0.088, {"uarm_" + L: 1}),
                  ((a, 0, 1.22), 0.074, 0.078, {"uarm_" + L: 1}), ((a, -0.005, 1.10), 0.066, 0.070, {"uarm_" + L: 0.5, "farm_" + L: 0.5}),
                  ((a, 0, 0.98), 0.068, 0.070, {"farm_" + L: 1}), ((a, 0, 0.875), 0.074, 0.076, {"farm_" + L: 1})], 7, 0)
        k.bone = "farm_" + L
        k.slot(k.tube([(a, 0, 0.905), (a, 0, 0.860)], [0.080, 0.078], 7, "ffffff"), 1)
        # chunky mitten with thumb
        k.bone = "hand_" + L
        k.slot(k.tube([(a, 0, 0.885), (a, 0.004, 0.80), (a, 0.014, 0.735), (a, 0.018, 0.70)], [0.052, 0.066, 0.060, 0.030], 7, "ffffff", squash=(0.86, 1.05)), 4, 1.0, 0.03)
        k.slot(k.box((a - s * 0.030, 0.055, 0.80), (0.036, 0.045, 0.075), "ffffff", rot=(25, 0, 0)), 4, 0.92)
    # face, balaclava, goggles
    k.bone = "head"
    k.slot(k.blob((0, 0.012, 1.60), (0.108, 0.118, 0.130), 2, "ffffff"), 10, 1.0)
    k.slot(k.tube([(0, 0.005, 1.475), (0, 0.022, 1.560)], [0.092, 0.118], 9, "ffffff", squash=(1, 1.02)), 1, 0.95)      # neck gaiter
    k.slot(k.box((0, 0.106, 1.635), (0.205, 0.075, 0.094), "ffffff", taper=(0.94, 0.9)), 8)
    k.slot(k.box((0, 0.140, 1.636), (0.176, 0.022, 0.070), "ffffff", taper=(0.95, 0.9)), 9, 1.0, shiny=True)
    k.slot(k.tube([(0, 0.004, 1.618), (0, 0.004, 1.652)], 0.1275, 10, "ffffff", squash=(0.95, 1.02)), 8, 0.9)           # strap
    ob = k.to_object()
    return _skin(ob, name), True


def _skin(ob, name):
    arm = bpy.data.armatures.new(name + "_rig")
    ao = bpy.data.objects.new(name + "_rig", arm)
    bpy.context.scene.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao
    bpy.ops.object.mode_set(mode="EDIT")
    for b, p in JOINTS.items():
        e = arm.edit_bones.new(b)
        e.head = Vector(p)
        e.tail = Vector(p) + Vector((0, 0, 0.1))
        e.roll = 0.0
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.parent = ao
    ob.modifiers.new("rig", "ARMATURE").object = ao
    return [ao, ob]


def _hat(build):
    """Headgear is modelled around the head joint so it can be swapped at runtime."""
    def make(name):
        k = MeshKit(name)
        k.at((0, -0.01, -1.47))
        build(k)
        return k.to_object()
    return make


def _shell(k, slot=6, r=(0.148, 0.165, 0.150), z=1.655, cut=1.60, shade=1.0):
    fs = k.blob((0, 0.0, z), r, 2, "ffffff", flat=cut)
    return k.slot(fs, slot, shade, 0.02)


def helmet(k):
    _shell(k)
    k.slot(k.box((0, 0.150, 1.722), (0.21, 0.07, 0.022), "ffffff", rot=(-14, 0, 0)), 7)
    for s in (-1, 1):
        k.slot(k.box((s * 0.128, -0.005, 1.585), (0.036, 0.100, 0.115), "ffffff", taper=(1, 1.2)), 6, 0.9)
        k.slot(k.box((s * 0.045, -0.02, 1.800), (0.018, 0.150, 0.016), "ffffff"), 7)
    k.slot(k.box((0, -0.158, 1.655), (0.06, 0.03, 0.05), "ffffff"), 7)


def beanie(k):
    fs = _shell(k, 6, (0.142, 0.155, 0.185), 1.665, 1.655)
    k.slot(k.tube([(0, 0, 1.640), (0, 0, 1.700)], [0.150, 0.152], 10, "ffffff", squash=(0.97, 1.05)), 7, 1.0, 0.03)
    k.slot(k.blob((0, -0.02, 1.875), (0.058, 0.058, 0.055), 1, "ffffff", rough=0.35), 15, 1.0, 0.05)


def cap(k):
    _shell(k, 6, (0.140, 0.152, 0.140), 1.660, 1.650)
    k.slot(k.box((0, -0.200, 1.662), (0.185, 0.150, 0.020), "ffffff", rot=(10, 0, 0), taper=(1, 1)), 7)
    k.slot(k.box((0, 0.135, 1.710), (0.11, 0.02, 0.055), "ffffff", rot=(-16, 0, 0)), 7)


def fox(k):
    _shell(k)
    for s in (-1, 1):
        k.slot(k.cone((s * 0.085, -0.02, 1.765), 0.150, 0.055, 4, "ffffff", tip=(s * 0.020, -0.015, 0.155)), 6)
        k.slot(k.cone((s * 0.085, 0.012, 1.770), 0.100, 0.034, 4, "ffffff", tip=(s * 0.018, -0.005, 0.110)), 15)
    k.slot(k.tube([(0, -0.14, 1.62), (0, -0.25, 1.50), (0, -0.30, 1.32), (0, -0.27, 1.18)], [0.03, 0.055, 0.075, 0.02], 6, "ffffff"), 6, 1.0, 0.05)
    k.slot(k.tube([(0, -0.292, 1.27), (0, -0.265, 1.165)], [0.066, 0.008], 6, "ffffff"), 15)


def horns(k):
    _shell(k)
    k.slot(k.tube([(0, 0, 1.655), (0, 0, 1.690)], 0.158, 10, "ffffff", squash=(0.96, 1.05)), 13, 1.0, shiny=True)
    for s in (-1, 1):
        k.slot(k.tube([(s * 0.13, 0, 1.715), (s * 0.215, 0, 1.745), (s * 0.255, 0, 1.830), (s * 0.235, 0, 1.915)], [0.040, 0.034, 0.022, 0.004], 6, "ffffff"), 15, 0.98, 0.03)


def crown(k):
    k.slot(k.blob((0, 0.0, 1.655), (0.130, 0.140, 0.130), 2, "ffffff", flat=1.60), 7, 0.85, 0.03)
    k.slot(k.tube([(0, 0, 1.700), (0, 0, 1.770)], [0.128, 0.136], 10, "ffffff", cap=False), 6, 1.0, shiny=True)
    for i in range(10):
        a = 2 * math.pi * (i + 0.5) / 10
        c = Vector((math.cos(a) * 0.134, math.sin(a) * 0.134, 1.765))
        k.slot(k.cone(c, 0.07, 0.034, 4, "ffffff"), 6, 1.05, shiny=True)


ASSETS = {"rider": rider, "hat_helmet": _hat(helmet), "hat_beanie": _hat(beanie), "hat_cap": _hat(cap), "hat_fox": _hat(fox), "hat_horns": _hat(horns), "hat_crown": _hat(crown)}
