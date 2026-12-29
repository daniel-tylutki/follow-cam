class_name RiderAnimator
extends RefCounted
## Turns the simulation state into poses: leaning, absorbing, tucking, skating, grabbing, balancing, flailing.

var rig: RiderRig
var pose := RiderPose.new()
var lean := 0.0                 ## smoothed body lean in radians, + leans left
var crouch := 0.0
var squash := 0.0               ## landing compression spring
var squash_v := 0.0
var skate := 0.0
var look := 0.0                 ## extra head yaw toward the camera friend, set by the player
var celebrate := 0.0            ## seconds of fist-pump left
var _t := 0.0
var _target := RiderPose.new()
# Board poses are written for a regular rider going nose first, then turned around at the end. What has a real direction
# (leaning, spinning, looking) is multiplied by these first, so that it still points the right way afterwards.
var _switch := false            ## the tail leads
var _side := 1.0                ## -1 when left and right get swapped (goofy)
var _twist := 1.0               ## -1 when turning left and right get swapped (goofy or switch, but not both)


func setup(r: RiderRig) -> void:
	rig = r


func on_land(impact: float) -> void:
	squash_v = -clampf(impact * 0.55, 1.0, 7.5)


func update(s: RiderSim, dt: float) -> void:
	_t += dt
	celebrate = maxf(0.0, celebrate - dt)
	squash_v += (-squash * 130.0 - squash_v * 15.0) * dt
	squash = clampf(squash + squash_v * dt, -0.34, 0.12)
	_target = RiderPose.new()
	var t := _target
	_switch = rig.is_board and _tail_first(s)
	_side = rig.side if rig.is_board else 1.0
	_twist = -_side if _switch else _side
	var rate := 11.0
	match s.mode:
		RiderSim.Mode.GROUND:
			_ground(s, t, dt)
		RiderSim.Mode.AIR:
			_air(s, t)
			rate = 13.0
		RiderSim.Mode.GRIND:
			_grind(s, t)
			rate = 14.0
		RiderSim.Mode.BAIL:
			if s.rise > 0.0:
				GetUpPoses.apply(s.rise, rig.is_board, s.rise_side, t)
			else:
				_bail(s, t)
			rate = 16.0
		RiderSim.Mode.LIFT:
			if s.lift_in > 0.0:
				_sit(t)
				rate = 9.0
			else:
				_ground(s, t, dt)           # waiting for the chair
	if s.mode != RiderSim.Mode.BAIL:
		t.pelvis.y += squash
		t.chest_rot.x += squash * 1.1
		t.hand_l.y += squash * -0.35
		t.hand_r.y += squash * -0.35
	if _switch:
		t.reverse()
	if rig.is_board and rig.side < 0.0:
		t.gear_r = t.gear_l             # the board counts as the left ski, and mirroring swaps the two
		t.gear_r_rot = t.gear_l_rot
		t.mirror()
	pose.approach(t, 1.0 - exp(-rate * dt))
	rig.gear_mat.set_shader_parameter("flex", _flex(s))
	rig.pose(pose)


## Which end of the board leads. In the air the rider opens up to the new front just before touching down.
func _tail_first(s: RiderSim) -> bool:
	if s.mode == RiderSim.Mode.BAIL or s.mode == RiderSim.Mode.LIFT:
		return false
	if s.mode == RiderSim.Mode.AIR and s.grab == 0 and s.eta < 0.22 and s.air_time > 0.16 and absf(s.flip_vel) < 1.5:
		var v := Vector3(s.vel.x, 0, s.vel.z)
		var d := -s.air_basis().z.dot(v)
		if absf(d) > v.length() * 0.25:
			return d < 0.0
	return s.travel < 0.0


func _flex(s: RiderSim) -> float:
	if s.mode == RiderSim.Mode.GROUND:
		return clampf((s.load_g - 1.0) * 0.035 + absf(lean) * 0.05 - squash * 0.25, 0.0, 0.16)
	if s.mode == RiderSim.Mode.GRIND:
		return -0.03
	return 0.0


# --- riding ---------------------------------------------------------------------------------------------------
func _ground(s: RiderSim, t: RiderPose, dt: float) -> void:
	var v := s.speed()
	var e := s.edge
	var charging := s.charge
	var power := clampf(s.power * 2.0, 0.0, 1.0)
	var want := -e * (lerpf(0.16, 0.80, smoothstep(3.0, 21.0, v)) + 0.22 * power) * s.travel
	lean = lerpf(lean, want, 1.0 - exp(-9.0 * dt))
	crouch = lerpf(crouch, clampf(0.22 + 0.55 * charging + (s.load_g - 1.0) * 0.16 + absf(lean) * 0.25 + 0.18 * smoothstep(6.0, 24.0, v), 0.0, 1.0), 1.0 - exp(-10.0 * dt))
	var h := lerpf(0.84, 0.52, crouch)
	var bump := sin(_t * 23.0) * 0.006 * smoothstep(8.0, 26.0, v)
	t.pelvis = Vector3(-sin(lean) * h * 0.86 * _side, cos(lean) * h + bump, 0.05 + 0.06 * crouch)
	if rig.is_board:
		_board_ground(s, t, v, power)
	else:
		_ski_ground(s, t, dt, v, power)
	if s.press != 0.0:
		_butter(s, t)


func _ski_ground(s: RiderSim, t: RiderPose, dt: float, v: float, power: float) -> void:
	var e := s.edge * s.travel
	var a := absf(lean)
	t.pelvis_rot = Vector3(-0.18 - 0.35 * crouch, e * 0.22, lean * 0.62)
	t.chest_rot = Vector3(-0.16 - 0.30 * crouch, e * 0.18, -lean * 0.42)
	t.head_rot = Vector3(0.30 + 0.35 * crouch, -e * 0.55, -lean * 0.15)
	var lead := 0.09 * a
	var w := 0.12 + 0.05 * a
	t.gear_l = Vector3(-w, 0, -lead * signf(lean))
	t.gear_r = Vector3(w, 0, lead * signf(lean))
	t.gear_l_rot = Vector3(0, 0, lean * 0.92)
	t.gear_r_rot = Vector3(0, 0, lean * 0.92)
	t.hand_l = Vector3(-0.42, 0.0 - lean * 0.16, -0.36)
	t.hand_r = Vector3(0.42, 0.0 + lean * 0.16, -0.36)
	if s.travel < 0.0:
		# riding switch: look over the shoulder
		t.pelvis_rot.y += 0.45
		t.chest_rot.y += 0.45
		t.head_rot.y += 1.25
	if power > 0.05:
		# the inside hand drags through the snow
		var inside := -signf(lean)
		if inside > 0.0:
			t.grab_r = power * 0.9
			t.point_r = Vector3(0.62, 0.06, -0.12)
		else:
			t.grab_l = power * 0.9
			t.point_l = Vector3(-0.62, 0.06, -0.12)
	if s.tucking > 0.02 and v > 6.0:
		var k := s.tucking * (1.0 - 0.6 * a)
		t.pelvis = t.pelvis.lerp(Vector3(t.pelvis.x, 0.56, 0.17), k)
		t.pelvis_rot = t.pelvis_rot.lerp(Vector3(-0.62, 0, lean * 0.6), k)
		t.chest_rot = t.chest_rot.lerp(Vector3(-0.62, 0, 0), k)
		t.head_rot = t.head_rot.lerp(Vector3(1.05, 0, 0), k)
		t.hand_l = t.hand_l.lerp(Vector3(-0.09, 0.20, -0.44), k)
		t.hand_r = t.hand_r.lerp(Vector3(0.09, 0.20, -0.44), k)
		t.pole = t.pole.lerp(Vector3(0.05, -0.90, 0.42), k)
		t.elbows = lerpf(0.8, 0.35, k)
	if s.charge > 0.05:
		t.hand_l = t.hand_l.lerp(Vector3(-0.44, -0.05, 0.22), s.charge)
		t.hand_r = t.hand_r.lerp(Vector3(0.44, -0.05, 0.22), s.charge)
	if s.braking > 0.02:
		var b := s.braking
		if v > 7.0:
			# hockey stop
			var yaw := 1.15 * b * (1.0 if s.edge >= 0.0 else -1.0)
			t.gear_l_rot = Vector3(0, yaw, 0.55 * signf(yaw) * b)
			t.gear_r_rot = t.gear_l_rot
			t.gear_l = Basis(Vector3.UP, yaw) * Vector3(-0.13, 0, 0)
			t.gear_r = Basis(Vector3.UP, yaw) * Vector3(0.13, 0, 0)
			t.pelvis = Vector3(0, 0.66, 0.30 * b)
			t.pelvis_rot = Vector3(-0.1, yaw * 0.55, 0)
			t.chest_rot = Vector3(-0.30, -yaw * 0.35, 0)
			t.head_rot = Vector3(0.25, -yaw * 0.15, 0)
		else:
			# snowplough
			t.gear_l = Vector3(-0.26, 0, 0.02)
			t.gear_r = Vector3(0.26, 0, 0.02)
			t.gear_l_rot = Vector3(0, -0.36 * b, -0.18)
			t.gear_r_rot = Vector3(0, 0.36 * b, 0.18)
			t.knees = -0.4
	if s.input.pitch > 0.3 and v < 7.0 and not s.still:
		# skating off the line
		skate += dt * 7.5
		var k := 1.0 - smoothstep(4.5, 7.0, v)
		var q := sin(skate)
		t.gear_l_rot = Vector3(maxf(q, 0.0) * 0.10, 0.34 * k, 0.12)
		t.gear_r_rot = Vector3(maxf(-q, 0.0) * 0.10, -0.34 * k, -0.12)
		t.gear_l += Vector3(-0.12 * maxf(-q, 0.0), 0.10 * maxf(q, 0.0), 0.16 * maxf(-q, 0.0)) * k
		t.gear_r += Vector3(0.12 * maxf(q, 0.0), 0.10 * maxf(-q, 0.0), 0.16 * maxf(q, 0.0)) * k
		t.pelvis += Vector3(q * 0.10, 0.02, -0.04) * k
		t.pelvis_rot.z -= q * 0.14 * k
		var arm := cos(skate)
		t.hand_l = t.hand_l.lerp(Vector3(-0.32, 0.12 + arm * 0.16, -0.20 - arm * 0.30), k)
		t.hand_r = t.hand_r.lerp(Vector3(0.32, 0.12 - arm * 0.16, -0.20 + arm * 0.30), k)
	if s.still or v < 0.6:
		var br := sin(_t * 1.8) * 0.012
		t.pelvis = Vector3(sin(_t * 0.7) * 0.02, 0.85 + br, 0.02)
		t.pelvis_rot = Vector3(-0.08, 0, 0)
		t.chest_rot = Vector3(-0.10 + br, sin(_t * 0.5) * 0.10, 0)
		t.head_rot = Vector3(0.05, sin(_t * 0.43) * 0.45 + look, 0)
		t.hand_l = Vector3(-0.34, 0.06, -0.34)
		t.hand_r = Vector3(0.34, 0.06, -0.34)
		t.pole = Vector3(0.05, -1.0, 0.05)
	_cheer(t)


func _board_ground(s: RiderSim, t: RiderPose, v: float, power: float) -> void:
	var e := s.edge * s.travel * _side
	var tilt := lean * _side       # + heel side, - toe side
	t.pelvis_rot = Vector3(-0.10 - 0.25 * crouch, -1.12 + e * 0.15, 0)
	t.pelvis_rot.z = 0.0
	# leaning sideways means bending at the hips or sitting back, because the body faces across the board
	t.pelvis_rot.x += tilt * 0.45
	t.chest_rot = Vector3(-0.14 - 0.28 * crouch - tilt * 0.40, 0.34, 0.06)
	t.head_rot = Vector3(0.12 + 0.25 * crouch, 0.72, 0)
	t.gear_l = Vector3.ZERO
	t.gear_l_rot = Vector3(0, 0, tilt * 0.95)
	t.hand_l = Vector3(-0.50, 0.12, -0.16)
	t.hand_r = Vector3(0.50, 0.10, -0.20)
	t.knees = 0.35
	if power > 0.05:
		if tilt < 0.0:
			t.grab_l = power * 0.9      # toe side: front hand in the snow
			t.point_l = Vector3(0.58, 0.05, -0.30)
		else:
			t.grab_r = power * 0.9      # heel side: back hand
			t.point_r = Vector3(-0.58, 0.05, 0.25)
	if s.tucking > 0.02 and v > 6.0:
		var k := s.tucking * (1.0 - 0.6 * absf(lean))
		t.pelvis = t.pelvis.lerp(Vector3(t.pelvis.x, 0.54, 0.05), k)
		t.chest_rot = t.chest_rot.lerp(Vector3(-0.55, 0.45, 0.35), k)
		t.hand_l = t.hand_l.lerp(Vector3(-0.30, 0.05, -0.36), k)
		t.hand_r = t.hand_r.lerp(Vector3(0.30, 0.05, 0.12), k)
	if s.charge > 0.05:
		t.hand_l = t.hand_l.lerp(Vector3(-0.46, -0.02, 0.10), s.charge)
		t.hand_r = t.hand_r.lerp(Vector3(0.46, -0.02, 0.10), s.charge)
	if s.braking > 0.02:
		var b := s.braking
		var yaw := 1.25 * b
		t.gear_l_rot = Vector3(0, yaw, 0.45 * b)
		t.pelvis = Vector3(0, 0.64, 0.26 * b)
		t.pelvis_rot = Vector3(0.12, -1.12 + yaw, 0)
		t.chest_rot = Vector3(-0.35, 0.05, 0)
		t.head_rot = Vector3(0.20, 0.05, 0)
	if s.input.pitch > 0.3 and v < 7.0 and not s.still:
		var k := 1.0 - smoothstep(4.5, 7.0, v)
		skate += 0.13
		t.pelvis.z += sin(skate) * 0.10 * k
		t.chest_rot.z += sin(skate) * 0.30 * k
	if s.still or v < 0.6:
		var br := sin(_t * 1.8) * 0.012
		t.pelvis = Vector3(-0.03, 0.80 + br, 0.0)
		t.chest_rot = Vector3(-0.12 + br, 0.30, 0)
		t.head_rot = Vector3(0.05, 0.6 + sin(_t * 0.43) * 0.4 + look * _twist, 0)
		t.hand_l = Vector3(-0.32, -0.08, -0.06)
		t.hand_r = Vector3(0.32, -0.08, -0.06)
	_cheer(t)


func _cheer(t: RiderPose) -> void:
	if celebrate > 0.0:
		var k := smoothstep(0.0, 0.25, celebrate)
		t.hand_r = t.hand_r.lerp(Vector3(0.24, 0.78 + sin(_t * 17.0) * 0.07, -0.10), k)


func _butter(s: RiderSim, t: RiderPose) -> void:
	var k := s.press     # -1 tail, 1 nose
	t.pelvis += Vector3(0, -0.06, -0.34 * k)
	t.chest_rot.z += 0.0 if not rig.is_board else 0.35 * k
	t.chest_rot.x += -0.12 * k if not rig.is_board else 0.0
	t.hand_l = Vector3(-0.60, 0.30, -0.10)
	t.hand_r = Vector3(0.60, 0.30, -0.10)
	var pitch := -0.24 * k
	t.gear_l_rot.x = pitch
	t.gear_r_rot.x = pitch
	var lift := 0.17
	t.gear_l.y = lift
	t.gear_r.y = lift


# --- in the air -------------------------------------------------------------------------------------------------
func _air(s: RiderSim, t: RiderPose) -> void:
	lean *= 0.9
	var spinning := clampf(s.spin_vel / Tuning.SPIN_RATE, -1.0, 1.0) * _twist
	var flipping := clampf(s.flip_vel / Tuning.FLIP_RATE, -1.0, 1.0)
	var spot := 1.0 - smoothstep(0.18, 0.55, s.eta)          # reaching for the landing
	if s.air_time < 0.16:
		spot = 0.0
	var tight := maxf(absf(spinning) * 0.6, absf(flipping))
	var h := lerpf(0.70, 0.48, tight)
	h = lerpf(h, 0.80, spot)
	if s.air_time < 0.18:
		h = lerpf(0.86, h, s.air_time / 0.18)               # legs stay long off the lip
	t.pelvis = Vector3(0, h, 0.07)
	if rig.is_board:
		t.gear_l = Vector3.ZERO
		t.pelvis_rot = Vector3(-0.18 - 0.2 * tight, -1.12, 0)
		t.chest_rot = Vector3(-0.22, 0.25 - spinning * 0.55, 0.0)
		t.head_rot = Vector3(0.20, 0.55 - spinning * 0.55, 0)
		t.gear_l_rot = Vector3(0.05, spinning * 0.12, 0.04)
		t.hand_l = Vector3(-0.60, 0.26, -0.05)
		t.hand_r = Vector3(0.60, 0.26, -0.05)
		t.knees = 0.35
	else:
		t.pelvis_rot = Vector3(-0.25 - 0.25 * tight, -spinning * 0.20, 0)
		t.chest_rot = Vector3(-0.18 - 0.12 * tight, -spinning * 0.45, 0)
		t.head_rot = Vector3(0.32, -spinning * 0.65, 0)
		t.gear_l = Vector3(-0.13, 0, 0)
		t.gear_r = Vector3(0.13, 0, 0)
		t.gear_l_rot = Vector3(0.08, 0.03, 0)
		t.gear_r_rot = Vector3(0.08, -0.03, 0)
		t.hand_l = Vector3(-0.58, 0.18, -0.16)
		t.hand_r = Vector3(0.58, 0.18, -0.16)
		if s.travel < 0.0:
			t.head_rot.y += 0.9
	if tight > 0.35:
		var k := smoothstep(0.35, 0.95, tight) * (1.0 - spot)
		t.hand_l = t.hand_l.lerp(Vector3(-0.30, 0.02 + 0.12 * spinning, -0.30), k)
		t.hand_r = t.hand_r.lerp(Vector3(0.30, 0.02 - 0.12 * spinning, -0.30), k)
	if flipping != 0.0:
		t.chest_rot.x += flipping * 0.22
		t.head_rot.x += flipping * 0.40
	if s.grab > 0:
		GrabPoses.apply(s.grab, rig.is_board, t)
	elif s.eta > 0.7 and tight < 0.2 and s.air_time > 0.35:
		# floating with nothing to do: hold a shifty, it always looks good
		var sh := sin(minf((s.air_time - 0.35) * 2.6, PI * 0.5)) * 0.42
		t.gear_l_rot.y += sh
		t.gear_r_rot.y += sh
		t.chest_rot.y -= sh * 0.6


# --- rails ------------------------------------------------------------------------------------------------------
func _grind(s: RiderSim, t: RiderPose) -> void:
	var b := s.balance
	var across := absf(sin(s.rail_yaw))
	# balance shows as the body tipping over the rail; in the board frame that axis depends on the board's angle
	var tip := Vector3(-b * cos(s.rail_yaw) * _side, 0, b * sin(s.rail_yaw) * (1.0 if _switch else -1.0))
	var h := 0.60
	t.pelvis = Vector3(-tip.x * -0.20, h, 0.03 + tip.z * 0.20)
	var press := s.rail_press
	if rig.is_board:
		t.pelvis_rot = Vector3(-0.22, -1.12 + across * 0.25, 0)
		t.chest_rot = Vector3(-0.20, 0.30, 0)
		t.head_rot = Vector3(0.20, 0.55 * (1.0 - across), 0)
		t.gear_l = Vector3.ZERO
		t.knees = 0.35
	else:
		t.pelvis_rot = Vector3(-0.28, -s.rail_yaw * 0.30 if across > 0.5 else 0.0, 0)
		t.chest_rot = Vector3(-0.22, -sin(s.rail_yaw) * 0.55, 0)
		t.head_rot = Vector3(0.28, -sin(s.rail_yaw) * 0.55, 0)
		var w := lerpf(0.07, 0.17, across)
		t.gear_l = Vector3(-w, 0, 0)
		t.gear_r = Vector3(w, 0, 0)
	t.pelvis_rot.z += tip.x * 0.30
	t.pelvis_rot.x += tip.z * 0.25
	t.chest_rot.z += tip.x * 0.35
	var wob := sin(_t * 9.0) * 0.05 * (0.4 + absf(b))
	t.hand_l = Vector3(-0.66, 0.30 + b * 0.38 + wob, -0.08)
	t.hand_r = Vector3(0.66, 0.30 - b * 0.38 - wob, -0.08)
	t.elbows = 0.2
	if absf(press) > 0.05:
		t.gear_l_rot.x = -0.20 * press
		t.gear_r_rot.x = -0.20 * press
		t.gear_l.y = 0.05
		t.gear_r.y = 0.05
		t.pelvis.z -= 0.24 * press


# --- crashing and sitting -----------------------------------------------------------------------------------------
func _bail(s: RiderSim, t: RiderPose) -> void:
	var w := clampf(s.tumble.length() * 0.14, 0.15, 1.0)
	var q := _t * 13.0
	t.pelvis = Vector3(0, 0.55 + sin(q) * 0.08 * w, 0)
	t.pelvis_rot = Vector3(sin(q * 0.7) * 0.5 * w, 0, sin(q * 0.9) * 0.4 * w)
	t.chest_rot = Vector3(-0.4 + sin(q * 1.1) * 0.5 * w, sin(q * 0.8) * 0.6 * w, 0)
	t.head_rot = Vector3(sin(q * 1.3) * 0.5 * w, 0, sin(q) * 0.4 * w)
	t.hand_l = Vector3(-0.50, 0.35 + sin(q * 1.4) * 0.35 * w, sin(q * 1.2) * 0.4 * w)
	t.hand_r = Vector3(0.50, 0.35 + sin(q * 1.5 + 2.0) * 0.35 * w, sin(q * 1.3 + 1.0) * 0.4 * w)
	if rig.is_board:
		t.gear_l = Vector3(0, 0.02, 0)
		t.pelvis_rot.y = -1.1
	else:
		t.gear_l = Vector3(-0.24, 0.10 * sin(q) * w, 0.10 * w)
		t.gear_r = Vector3(0.24, -0.10 * sin(q) * w, -0.10 * w)
		t.gear_l_rot = Vector3(sin(q * 0.9) * 0.7 * w, 0.5 * w, sin(q * 1.2) * 0.6 * w)
		t.gear_r_rot = Vector3(sin(q * 1.1 + 1.5) * 0.7 * w, -0.6 * w, sin(q + 0.7) * 0.6 * w)


func _sit(t: RiderPose) -> void:
	var sw := sin(_t * 1.6) * 0.08
	t.pelvis = Vector3(0, 0.56, 0.08)
	t.pelvis_rot = Vector3(0.05, 0, 0)
	t.chest_rot = Vector3(-0.04, sin(_t * 0.4) * 0.12, 0)
	t.head_rot = Vector3(-0.05, sin(_t * 0.31) * 0.75, 0)
	t.hand_l = Vector3(-0.26, 0.02, -0.34)
	t.hand_r = Vector3(0.26, 0.02, -0.34)
	t.gear_l = Vector3(-0.12, 0.0, -0.42 + sw)
	t.gear_r = Vector3(0.12, 0.0, -0.42 - sw)
	t.gear_l_rot = Vector3(-0.05 + sw, 0.04, 0)
	t.gear_r_rot = Vector3(-0.05 - sw, -0.04, 0)
	t.pole = Vector3(0.15, -0.55, -0.5)
	if rig.is_board:
		t.gear_l = Vector3(0, 0.0, -0.40)
		t.gear_l_rot = Vector3(sw, 0.9, 0)
