class_name GetUpPoses
extends RefCounted
## Getting back on the feet after a crash, as key poses over s.rise (0..1). The skis or the board already lie across the slope.
## Skier: on the uphill hip, prop up on one hand, push off, stand. Snowboarder: on the back, sit up, push off both hands, stand.
## Written with the downhill side on the right; the animator mirrors the snowboarder for goofy, the skier is mirrored here.

const TIMES := [0.0, 0.26, 0.46, 0.62, 0.80, 1.0]
static var _ski: Array[RiderPose] = []
static var _board: Array[RiderPose] = []


static func apply(u: float, board: bool, side: float, out: RiderPose) -> void:
	if _ski.is_empty():
		_ski = _skier()
		_board = _boarder()
	var keys := _board if board else _ski
	var i := 0
	while i < TIMES.size() - 2 and u > TIMES[i + 1]:
		i += 1
	out.approach(keys[i], 1.0)
	out.approach(keys[i + 1], clampf((u - TIMES[i]) / (TIMES[i + 1] - TIMES[i]), 0.0, 1.0))
	# shaking the snow off
	var k := smoothstep(0.70, 0.78, u) * (1.0 - smoothstep(0.90, 1.0, u))
	out.head_rot += Vector3(0, sin(u * 75.0) * 0.45, sin(u * 75.0 + 0.6) * 0.16) * k
	out.chest_rot.y += sin(u * 75.0 - 0.8) * 0.16 * k
	if not board and side < 0.0:
		out.mirror()


static func _key(pelvis: Vector3, pelvis_rot: Vector3, chest: Vector3, head: Vector3, hand_l: Vector3, hand_r: Vector3) -> RiderPose:
	var p := RiderPose.new()
	p.pelvis = pelvis
	p.pelvis_rot = pelvis_rot
	p.chest_rot = chest
	p.head_rot = head
	p.hand_l = hand_l
	p.hand_r = hand_r
	return p


static func _gear(p: RiderPose, l: Vector3, l_rot: Vector3, r := Vector3.ZERO, r_rot := Vector3.ZERO) -> void:
	p.gear_l = l
	p.gear_l_rot = l_rot
	p.gear_r = r
	p.gear_r_rot = r_rot


## Puts a hand on the snow at `at` (equipment frame; the grab point itself is measured from the tilted left ski or board).
static func _plant(p: RiderPose, left: bool, at: Vector3, weight := 1.0) -> void:
	var q := Transform3D(Basis.from_euler(p.gear_l_rot), p.gear_l).affine_inverse() * at
	if left:
		p.grab_l = weight
		p.point_l = q
		p.grab_l_left = true
	else:
		p.grab_r = weight
		p.point_r = q
		p.grab_r_left = true


static func _skier() -> Array[RiderPose]:
	var tilt := Vector3(0, 0, 0.45)
	# flat on the uphill side
	var a := _key(Vector3(-0.50, 0.17, 0.10), Vector3(-0.15, 0, 1.35), Vector3(-0.10, 0, 0.10), Vector3(0.1, 0, -0.2), Vector3(-0.30, 0.45, -0.30), Vector3(0.30, 0.05, -0.36))
	_gear(a, Vector3(-0.10, 0.03, 0), tilt, Vector3(0.16, 0.10, 0.10), tilt)
	# propped on one hand, looking where to go
	var b := _key(Vector3(-0.48, 0.20, 0.08), Vector3(-0.25, 0, 0.75), Vector3(-0.15, -0.2, -0.05), Vector3(0.1, -0.7, -0.35), Vector3(-0.4, 0, 0), Vector3(0.34, 0.02, -0.34))
	_gear(b, Vector3(-0.12, 0.02, 0), tilt, Vector3(0.14, 0.05, 0.04), tilt)
	_plant(b, true, Vector3(-0.98, 0.09, -0.12))
	# pushing the hips over the skis
	var c := _key(Vector3(-0.32, 0.38, 0.12), Vector3(-0.60, 0, 0.45), Vector3(-0.30, -0.1, -0.05), Vector3(0.45, -0.2, -0.25), Vector3(-0.4, 0, 0), Vector3(0.36, -0.02, -0.40))
	_gear(c, Vector3(-0.13, 0.01, 0), Vector3(0, 0, 0.28), Vector3(0.13, 0.02, 0), Vector3(0, 0, 0.28))
	_plant(c, true, Vector3(-0.74, 0.09, -0.30))
	# off the hand, low over the skis
	var d := _key(Vector3(-0.08, 0.50, 0.12), Vector3(-0.60, 0, 0.12), Vector3(-0.40, 0, 0), Vector3(0.65, 0, 0), Vector3(-0.44, -0.02, -0.36), Vector3(0.44, -0.02, -0.36))
	_gear(d, Vector3(-0.13, 0, 0), Vector3(0, 0, 0.10), Vector3(0.13, 0, 0), Vector3(0, 0, 0.10))
	var e := _key(Vector3(0, 0.80, 0.03), Vector3(-0.12, 0, 0), Vector3(-0.16, 0, 0), Vector3(0.12, 0, 0), Vector3(-0.40, 0.02, -0.32), Vector3(0.40, 0.02, -0.32))
	_gear(e, Vector3(-0.13, 0, 0), Vector3.ZERO, Vector3(0.13, 0, 0))
	return [a, b, c, d, e, e]


static func _boarder() -> Array[RiderPose]:
	var tilt := Vector3(0, 0, 0.40)
	# flat on the back, arms out
	var a := _key(Vector3(-0.60, 0.17, 0), Vector3(1.25, -1.50, 0), Vector3(0.05, 0, 0), Vector3(-0.15, 0, 0), Vector3(-0.60, 0.30, 0.02), Vector3(0.55, 0.42, 0.02))
	_gear(a, Vector3(0, 0.06, 0), tilt)
	# sitting, hands in the snow behind
	var b := _key(Vector3(-0.58, 0.18, 0), Vector3(0.30, -1.50, 0), Vector3(-0.30, 0, 0), Vector3(0.0, 0.45, 0), Vector3(-0.4, 0, 0), Vector3(0.4, 0, 0))
	_gear(b, Vector3(0, 0.05, 0), tilt)
	_plant(b, true, Vector3(-0.92, 0.08, -0.36))
	_plant(b, false, Vector3(-0.92, 0.08, 0.36))
	# rocking forward off the back hand, the front arm swings
	var c := _key(Vector3(-0.42, 0.34, 0), Vector3(-0.45, -1.45, 0), Vector3(-0.45, 0.0, 0), Vector3(0.55, 0.3, 0), Vector3(-0.28, 0.16, -0.46), Vector3(0.4, 0, 0))
	_gear(c, Vector3(0, 0.03, 0), Vector3(0, 0, 0.25))
	_plant(c, false, Vector3(-0.66, 0.08, 0.40))
	# squatting over the board
	var d := _key(Vector3(-0.16, 0.46, 0), Vector3(-0.60, -1.35, 0), Vector3(-0.40, 0.1, 0), Vector3(0.65, 0.35, 0), Vector3(-0.40, 0.14, -0.42), Vector3(0.44, 0.12, -0.36))
	_gear(d, Vector3.ZERO, Vector3(0, 0, 0.10))
	var e := _key(Vector3(-0.03, 0.80, 0), Vector3(-0.10, -1.12, 0), Vector3(-0.14, 0.30, 0), Vector3(0.08, 0.60, 0), Vector3(-0.42, 0.02, -0.12), Vector3(0.42, 0.02, -0.14))
	_gear(e, Vector3.ZERO, Vector3.ZERO)
	for p: RiderPose in [a, b, c, d, e]:
		p.knees = 0.35
	return [a, b, c, d, e, e]
