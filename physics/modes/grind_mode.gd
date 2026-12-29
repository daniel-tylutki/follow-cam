class_name GrindMode
extends RefCounted
## Sliding along a RailPath: one-dimensional motion plus a balance game.


static func enter(s: RiderSim, r: RailPath, along: float) -> void:
	var dir := r.dir * signf(along)
	var f := s.fwd
	if s.mode == RiderSim.Mode.AIR:
		f = -s.air_basis().z
	var flat := Vector3(f.x, 0, f.z).normalized()
	var hd := Vector3(dir.x, 0, dir.z).normalized()
	var yaw := hd.signed_angle_to(flat, Vector3.UP)
	var carried := {"spin": s.spin, "flip": s.flip, "air": s.air_time} if s.mode == RiderSim.Mode.AIR else {"spin": 0.0, "flip": 0.0, "air": 0.0}
	carried["takeoff_switch"] = s.travel < 0.0
	s.rail = r
	s.rail_s = r.s
	s.rail_v = signf(along) * maxf(absf(along), s.vel.length() * 0.93)
	s.rail_dist = 0.0
	s.rail_yaw = yaw
	s.rail_yaw_to = roundf(yaw / (PI * 0.5)) * PI * 0.5
	s.rail_press = 0.0
	s.balance = clampf((s.pos - r.point).dot(hd.cross(Vector3.UP)) * 0.25, -0.35, 0.35)
	s.balance_v = 0.0
	s.grab = 0
	s.press = 0.0
	s.power = 0.0
	s.charge = 0.0
	s.air_time = 0.0
	s.set_mode(RiderSim.Mode.GRIND)
	carried.merge({"rail": r, "speed": absf(s.rail_v), "yaw": s.rail_yaw_to})
	s.emit("grind_start", carried)


static func step(s: RiderSim, dt: float) -> void:
	var r := s.rail
	var inp := s.input
	r.at(s.rail_s)
	var sgn := signf(s.rail_v)
	s.rail_v += -Tuning.GRAVITY * r.dir.y * dt
	s.rail_v -= signf(s.rail_v) * (0.5 + 0.0012 * s.rail_v * s.rail_v) * dt
	if absf(s.rail_v) < 2.2:
		s.rail_v = sgn * 2.2
	s.rail_s += s.rail_v * dt
	s.rail_dist += absf(s.rail_v) * dt
	var travel_dir := r.dir * signf(s.rail_v)
	var hd := Vector3(travel_dir.x, 0, travel_dir.z).normalized()

	# --- switch-ups: Q / E turn the board a quarter
	if absf(inp.press) > 0.5 and absf(angle_difference(s.rail_yaw, s.rail_yaw_to)) < 0.5 and not s.switch_held:
		s.rail_yaw_to -= signf(inp.press) * PI * 0.5
		s.balance_v += _noise(s) * 0.5
		s.emit("switch_up", {"yaw": s.rail_yaw_to})
	s.switch_held = absf(inp.press) > 0.5
	s.rail_yaw = lerpf(s.rail_yaw, s.rail_yaw_to, 1.0 - exp(-13.0 * dt))
	s.rail_press = move_toward(s.rail_press, inp.pitch if absf(inp.pitch) > 0.4 and s.mode_time > 0.15 else 0.0, dt * 6.0)

	# --- balance: an inverted pendulum with a nervous rider on top
	var hard := 1.0 + absf(s.rail_press) * 0.55 + minf(s.rail_dist / 45.0, 1.3) * 0.8
	if r.half > 0.2:
		hard *= 0.6
	if s.assist:
		hard *= 0.72
	var grow := s.balance * 3.4 * hard + sin(s.time * 2.3 + r.length) * 0.55 * hard + _noise(s) * 1.4 * hard
	s.balance_v += (grow + inp.steer * 6.2) * dt
	s.balance_v *= 1.0 - 1.7 * dt
	if s.mode_time > 0.25:
		s.balance += s.balance_v * dt

	s.pos = r.point
	s.vel = travel_dir * absf(s.rail_v)
	s.up = s.up.slerp(Vector3.UP, 1.0 - exp(-10.0 * dt)).normalized()
	s.n = Vector3.UP
	s.fwd = hd.rotated(Vector3.UP, s.rail_yaw)
	s.travel = 1.0 if cos(s.rail_yaw) >= -0.01 else -1.0

	if inp.jump:
		s.charge = minf(1.0, s.charge + dt / Tuning.CHARGE_TIME)
	elif s.jump_was and s.charge > 0.0:
		_leave(s, "pop")
		return
	if absf(s.balance) >= 1.0:
		_leave(s, "fall")
		return
	if s.rail_s <= 0.0 or s.rail_s >= r.length:
		_leave(s, "end")


static func _noise(s: RiderSim) -> float:
	return s._rng.randf_range(-1.0, 1.0)


static func _leave(s: RiderSim, why: String) -> void:
	var r := s.rail
	var info := {"rail": r, "dist": s.rail_dist, "time": s.mode_time, "why": why, "yaw": s.rail_yaw_to, "speed": s.vel.length()}
	var hd := Vector3(s.vel.x, 0, s.vel.z).normalized()
	s.last_rail = r
	s.last_rail_time = 0.0
	s.rail = null
	s.emit("grind_end", info)
	var side := hd.cross(Vector3.UP)
	if why == "fall":
		s.vel += side * signf(s.balance) * 2.6 + Vector3.UP * 1.2
		if s.ground.height(s.pos.x, s.pos.z, s.pos.y - 1.0) < s.pos.y - 3.0 or s.vel.length() > 24.0:
			s.bail("rail", side * signf(s.balance) * 1.0)
			return
		s.emit("stumble")
	elif why == "pop":
		s.vel += Vector3.UP * lerpf(Tuning.RAIL_POP * 0.75, Tuning.RAIL_POP, s.charge)
	else:
		s.vel += Vector3.UP * 1.3
	# sideways on the rail: turn the skis back along the direction of travel over the exit
	var spin_out := 0.0
	var aligned := roundf(s.rail_yaw / PI) * PI
	if absf(angle_difference(s.rail_yaw, aligned)) > 0.5:
		aligned = 0.0 if absf(wrapf(s.rail_yaw, -PI, PI)) <= PI * 0.5 + 0.01 else PI
	spin_out = angle_difference(aligned, s.rail_yaw)
	s.travel = 1.0 if absf(wrapf(aligned, -PI, PI)) < 1.0 else -1.0
	s.fwd = hd.rotated(Vector3.UP, aligned)
	s.up = Vector3.UP
	var charge_pop := why == "pop"
	s.takeoff_patch = null
	s.take_off(charge_pop)
	s.from_rail = true
	s.spin = -spin_out          # start from the board angle; assist or the player finishes the turn
	s.spin_vel = s.input.steer * Tuning.SPIN_RATE * 0.6 if charge_pop else 0.0
	if s.pitch_after_jump and charge_pop:
		s.flip_vel = -s.input.pitch * Tuning.FLIP_RATE * 0.7
	s.charge = 0.0
	s.emit("rail_exit", {"why": why})
