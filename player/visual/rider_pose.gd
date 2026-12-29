class_name RiderPose
extends RefCounted
## A full-body pose in the equipment frame (see RiderRig). Euler angles are Godot YXZ: x pitch (+ leans back),
## y yaw (+ turns left), z roll (+ leans left). Hands are relative to the chest joint.

var pelvis := Vector3(0, 0.80, 0.03)
var pelvis_rot := Vector3.ZERO
var chest_rot := Vector3.ZERO
var head_rot := Vector3.ZERO
var hand_l := Vector3(-0.38, 0.02, -0.36)
var hand_r := Vector3(0.38, 0.02, -0.36)
var gear_l := Vector3(-0.13, 0, 0)
var gear_l_rot := Vector3.ZERO
var gear_r := Vector3(0.13, 0, 0)
var gear_r_rot := Vector3.ZERO
var pole := Vector3(0.12, -0.72, 0.68)
var knees := 0.15                   ## how far the knees point outward
var elbows := 0.8
# grabs: weight, point on the equipment, and which ski (left/right)
var grab_l := 0.0
var grab_r := 0.0
var point_l := Vector3.ZERO
var point_r := Vector3.ZERO
var grab_l_left := true
var grab_r_left := false


## Moves toward another pose by factor k (0..1).
func approach(o: RiderPose, k: float) -> void:
	pelvis = pelvis.lerp(o.pelvis, k)
	pelvis_rot = pelvis_rot.lerp(o.pelvis_rot, k)
	chest_rot = chest_rot.lerp(o.chest_rot, k)
	head_rot = head_rot.lerp(o.head_rot, k)
	hand_l = hand_l.lerp(o.hand_l, k)
	hand_r = hand_r.lerp(o.hand_r, k)
	gear_l = gear_l.lerp(o.gear_l, k)
	gear_l_rot = gear_l_rot.lerp(o.gear_l_rot, k)
	gear_r = gear_r.lerp(o.gear_r, k)
	gear_r_rot = gear_r_rot.lerp(o.gear_r_rot, k)
	pole = pole.lerp(o.pole, k)
	knees = lerpf(knees, o.knees, k)
	elbows = lerpf(elbows, o.elbows, k)
	grab_l = lerpf(grab_l, o.grab_l, k)
	grab_r = lerpf(grab_r, o.grab_r, k)
	if o.grab_l > 0.0:
		point_l = o.point_l
		grab_l_left = o.grab_l_left
	if o.grab_r > 0.0:
		point_r = o.point_r
		grab_r_left = o.grab_r_left


## Riding a snowboard switch: the same stance with the tail in front. The feet stay in the bindings, the body opens toward
## the other end of the board, so a regular rider now stands like a goofy one.
func reverse() -> void:
	var m := Vector3(-1, 1, 1)
	var r := Vector3(1, -1, -1)
	var z := Vector3(1, 1, -1)
	pelvis *= z
	pelvis_rot = Vector3(pelvis_rot.x, -PI - pelvis_rot.y, -pelvis_rot.z)
	chest_rot *= r
	head_rot *= r
	var t := hand_l
	hand_l = hand_r * m
	hand_r = t * m
	gear_l *= z
	gear_l_rot *= Vector3(-1, -1, 1)
	var w := grab_l
	grab_l = grab_r
	grab_r = w
	t = point_l
	point_l = point_r * z
	point_r = t * z


## Swaps left and right (goofy stance, mirrored grabs).
func mirror() -> void:
	var m := Vector3(-1, 1, 1)
	var r := Vector3(1, -1, -1)
	pelvis *= m
	pelvis_rot *= r
	chest_rot *= r
	head_rot *= r
	var t := hand_l
	hand_l = hand_r * m
	hand_r = t * m
	t = gear_l
	gear_l = gear_r * m
	gear_r = t * m
	t = gear_l_rot
	gear_l_rot = gear_r_rot * r
	gear_r_rot = t * r
	var w := grab_l
	grab_l = grab_r
	grab_r = w
	t = point_l
	point_l = point_r * m
	point_r = t * m
	var b := grab_l_left
	grab_l_left = not grab_r_left
	grab_r_left = not b
