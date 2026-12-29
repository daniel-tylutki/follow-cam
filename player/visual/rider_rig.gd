class_name RiderRig
extends Node3D
## The visible rider. Takes a RiderPose and solves the limbs; knows nothing about physics.
##
## Local space is the equipment frame: origin on the snow between the boots, -Z toward the tips, +Y off the surface.

const HIP := Vector3(0.105, -0.03, 0.0)
const CHEST := Vector3(0.0, 0.13, 0.0)
const HEAD := Vector3(0.0, 0.41, -0.01)
const SHOULDER := Vector3(0.215, 0.32, 0.0)
const THIGH := 0.40
const SHIN := 0.38
const UPPER := 0.28
const FORE := 0.26
const ANKLE := 0.12
const SOLE := 0.036
const STANCE := 0.26

var is_board := false
var side := 1.0                     ## snowboard stance: 1 regular (left foot forward), -1 goofy
var body_mat := ShaderMaterial.new()
var gear_mat := ShaderMaterial.new()
var skeleton: Skeleton3D
var gear_l: MeshInstance3D          ## left ski, or the board
var gear_r: MeshInstance3D
var pole_l: MeshInstance3D
var pole_r: MeshInstance3D
var hat: MeshInstance3D
var head_xf := Transform3D.IDENTITY ## local, for the first-person camera
var chest_pos := Vector3.ZERO
var _bone := {}


func _init() -> void:
	name = "RiderRig"
	var sh: Shader = load("res://shaders/rider.gdshader")
	for m: ShaderMaterial in [body_mat, gear_mat]:
		m.shader = sh
		Assets.track(m)
	var scene := (load("res://assets/models/rider.glb") as PackedScene).instantiate()
	add_child(scene)
	skeleton = scene.find_children("*", "Skeleton3D", true, false)[0]
	var body: MeshInstance3D = scene.find_children("*", "MeshInstance3D", true, false)[0]
	body.set_surface_override_material(0, body_mat)
	body.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	for i in skeleton.get_bone_count():
		_bone[skeleton.get_bone_name(i)] = i
	gear_l = _part("ski", gear_mat)
	gear_r = _part("ski", gear_mat)
	pole_l = _part("pole", body_mat)
	pole_r = _part("pole", body_mat)
	hat = _part("hat_helmet", body_mat)
	set_outfit(0, 0)


func _part(model: String, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = Assets.mesh(model, mat)
	add_child(mi)
	return mi


func set_board(board: bool) -> void:
	is_board = board
	gear_l.mesh = Assets.mesh("snowboard" if board else "ski", gear_mat)
	gear_r.visible = not board
	pole_l.visible = not board
	pole_r.visible = not board


func set_outfit(index: int, hat_index: int) -> void:
	var p := Outfits.palette(index)
	body_mat.set_shader_parameter("palette", p)
	gear_mat.set_shader_parameter("palette", p)
	hat.mesh = Assets.mesh(Outfits.HATS[clampi(hat_index, 0, Outfits.HATS.size() - 1)], body_mat)


func set_shadows(on: bool) -> void:
	for n in find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func pose(p: RiderPose) -> void:
	# --- torso
	var pb := Basis.from_euler(p.pelvis_rot)
	var pelvis := Transform3D(pb, p.pelvis)
	_put("pelvis", pelvis)
	var chest := pelvis * Transform3D(Basis.from_euler(p.chest_rot), CHEST)
	_put("chest", chest)
	chest_pos = chest * Vector3(0, 0.25, 0)
	head_xf = chest * Transform3D(Basis.from_euler(p.head_rot), HEAD)
	_put("head", head_xf)
	hat.transform = head_xf
	# --- equipment and legs
	var gl := Transform3D(Basis.from_euler(p.gear_l_rot), p.gear_l)
	var gr := Transform3D(Basis.from_euler(p.gear_r_rot), p.gear_r)
	gear_l.transform = gl
	var fl: Transform3D
	var fr: Transform3D
	if is_board:
		var toes := -PI * 0.5 * side
		fl = gl * Transform3D(Basis(Vector3.UP, toes + 0.30 * side), Vector3(0.0, SOLE, -STANCE * side))
		fr = gl * Transform3D(Basis(Vector3.UP, toes - 0.12 * side), Vector3(0.0, SOLE, STANCE * side))
	else:
		gear_r.transform = gr
		fl = gl * Transform3D(Basis.IDENTITY, Vector3(0, SOLE, 0))
		fr = gr * Transform3D(Basis.IDENTITY, Vector3(0, SOLE, 0))
	_leg("l", pelvis * Vector3(-HIP.x, HIP.y, 0), fl, pb, -p.knees)
	_leg("r", pelvis * HIP, fr, pb, p.knees)
	# --- arms: chest-relative targets blended with a point on the equipment while grabbing
	var hl := chest * p.hand_l
	var hr := chest * p.hand_r
	if p.grab_l > 0.01:
		hl = hl.lerp((gl if p.grab_l_left or is_board else gr) * p.point_l, p.grab_l)
	if p.grab_r > 0.01:
		hr = hr.lerp((gl if p.grab_r_left or is_board else gr) * p.point_r, p.grab_r)
	var el := _arm("l", chest * Vector3(-SHOULDER.x, SHOULDER.y, 0), hl, chest.basis, -1.0, p.elbows)
	var er := _arm("r", chest * SHOULDER, hr, chest.basis, 1.0, p.elbows)
	if not is_board:
		pole_l.transform = Transform3D(_down(chest.basis * Vector3(-p.pole.x, p.pole.y, p.pole.z), chest.basis.z), el)
		pole_r.transform = Transform3D(_down(chest.basis * p.pole, chest.basis.z), er)


func _put(bone: String, xf: Transform3D) -> void:
	skeleton.set_bone_pose(_bone[bone], xf)


## Basis whose -Y points along `dir`.
static func _down(dir: Vector3, back: Vector3) -> Basis:
	var y := -dir.normalized()
	var x := y.cross(back)
	x = x.normalized() if x.length_squared() > 1e-5 else Vector3.RIGHT
	return Basis(x, y, x.cross(y))


func _leg(s: String, hip: Vector3, foot: Transform3D, pelvis: Basis, knee_out: float) -> void:
	var ankle := foot * Vector3(0, ANKLE, 0)
	var d := ankle - hip
	var dist := clampf(d.length(), 0.12, (THIGH + SHIN) * 0.995)
	var dir := d.normalized()
	var hint := -foot.basis.z * 0.8 - pelvis.z * 0.5 + pelvis.x * knee_out
	var bend := hint - dir * hint.dot(dir)
	bend = bend.normalized() if bend.length_squared() > 1e-5 else -pelvis.z
	var a := (THIGH * THIGH - SHIN * SHIN + dist * dist) / (2.0 * dist)
	var knee := hip + dir * a + bend * sqrt(maxf(THIGH * THIGH - a * a, 0.0))
	var reach := hip + dir * dist
	_put("thigh_" + s, Transform3D(_down(knee - hip, -bend), hip))
	_put("shin_" + s, Transform3D(_down(reach - knee, -bend), knee))
	_put("foot_" + s, Transform3D(foot.basis, reach))


func _arm(s: String, shoulder: Vector3, target: Vector3, chest: Basis, sgn: float, elbows: float) -> Vector3:
	var d := target - shoulder
	var dist := clampf(d.length(), 0.10, (UPPER + FORE) * 0.995)
	var dir := d.normalized()
	var hint := chest.x * sgn * elbows - chest.y * 0.75 + chest.z * 0.55
	var bend := (hint - dir * hint.dot(dir)).normalized()
	var a := (UPPER * UPPER - FORE * FORE + dist * dist) / (2.0 * dist)
	var elbow := shoulder + dir * a + bend * sqrt(maxf(UPPER * UPPER - a * a, 0.0))
	var hand := shoulder + dir * dist
	_put("uarm_" + s, Transform3D(_down(elbow - shoulder, chest.z), shoulder))
	var fb := _down(hand - elbow, chest.z)
	_put("farm_" + s, Transform3D(fb, elbow))
	_put("hand_" + s, Transform3D(fb, hand))
	return hand + fb * Vector3(0, -0.075, 0)
