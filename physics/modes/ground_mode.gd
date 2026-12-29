class_name GroundMode
extends RefCounted
## Skiing: edges, carving, skids, power carves, tuck, butters and leaving the snow.


static func step(s: RiderSim, dt: float) -> void:
	var g := s.ground
	var inp := s.input
	var t := s.tune
	var n := s.n
	var v := s.vel.length()
	if s.still:
		if inp.pitch > 0.3 or inp.jump or absf(inp.steer) > 0.6 or v > 0.5:
			s.still = false
			s.emit("push_off")
		else:
			s.vel = Vector3.ZERO
			return
	var ice := s.surface == Ground.Surface.ICE
	var powder := s.surface == Ground.Surface.POWDER

	# --- intent ---------------------------------------------------------------------------------------------
	if inp.jump and not s.jump_was:
		s.pitch_after_jump = false
	if inp.jump and absf(inp.pitch) > 0.5 and s.charge < 0.92 and not s.pitch_after_jump:
		# up/down pressed after crouching winds up a flip; held from before it is just tuck or brake
		s.pitch_after_jump = s.tucking < 0.4 and s.braking < 0.4
	var wants_power := inp.pitch < -0.3 and absf(inp.steer) > 0.35 and v > 8.0 and not inp.jump
	var brake := 1.0 if inp.pitch < -0.3 and not wants_power and not inp.jump else 0.0
	var tuck := 1.0 if inp.pitch > 0.3 and not s.pitch_after_jump else 0.0
	s.braking = move_toward(s.braking, brake, dt * 5.0)
	s.tucking = move_toward(s.tucking, tuck, dt * 4.0)
	_butter(s, inp, dt, v)

	# --- edges and turning ------------------------------------------------------------------------------------
	var steer := inp.steer * (0.6 if inp.jump else 1.0)
	var quick := 11.0 if signf(steer) != signf(s.edge) or absf(steer) < absf(s.edge) else 6.5
	s.edge = move_toward(s.edge, steer, dt * quick * maxf(0.35, absf(steer - s.edge)))
	var rate := lerpf(t.turn_slow, t.turn_fast, smoothstep(3.0, 27.0, v))
	rate *= 1.0 - 0.38 * s.tucking
	if ice:
		rate *= 0.8
	if v < 1.2:
		rate = 2.4
	var grip: float = t.grip_ice if ice else (t.grip_powder if powder else t.grip)
	_power_carve(s, wants_power, dt)
	if s.power > 0.0 and wants_power:
		rate *= 1.48
		grip *= 0.58
	if s.press == 0.0:
		s.fwd = s.fwd.rotated(n, -s.edge * rate * dt)
	s.fwd = RiderSim.tangent(s.fwd, n)
	var d := s.fwd * s.travel

	# --- forces along the snow --------------------------------------------------------------------------------
	var gn := Tuning.GRAVITY * n.y
	var gt := Vector3(0, -Tuning.GRAVITY, 0) + n * gn
	if s.travel < 0.0 and v < 1.5 and gt.dot(s.fwd) > 0.2:
		s.travel = 1.0                      # all but stopped with the tips downhill: ride on forwards, never push backwards uphill
		d = s.fwd
	var side := s.fwd.cross(n)
	var g_side := side * gt.dot(side)
	var hold := 0.0 if s.press != 0.0 else clampf(1.0 - v / 9.0, 0.0, 0.85) * (0.4 if ice else 1.0)
	s.vel += (gt - g_side * hold) * dt
	v = s.vel.length()
	if v > 0.4 and s.press == 0.0:
		var dir := s.vel / v
		var a := dir.signed_angle_to(d, n)
		if absf(a) > PI * 0.5 and v > 1.5:
			# the skis have come round past sideways: now riding the other way
			s.travel = -s.travel
			d = -d
			a = dir.signed_angle_to(d, n)
		s.slip = a
		s.vel = s.vel.rotated(n, a * (1.0 - exp(-grip * dt)))
		var sl := absf(sin(a))
		var scrub := (1.2 if ice else 6.5) * sl * sl + 0.8 * sl
		if s.power > 0.0:
			scrub *= 0.35
		s.vel -= s.vel.normalized() * minf(scrub * dt, v)
	var drag: float = lerpf(t.drag, t.drag_tuck, s.tucking)
	var fric: float = t.friction
	if powder:
		drag = lerpf(t.powder_drag, t.powder_drag * 0.75, s.tucking)
		fric = t.powder_friction
	elif ice:
		fric = 0.008
	elif s.surface == Ground.Surface.ROCK:
		fric = 0.22
	v = s.vel.length()
	var slow := drag * v * v + fric * gn
	if s.braking > 0.0:
		slow += s.braking * lerpf(5.0, 9.5, smoothstep(0.0, 14.0, v)) * (0.35 if ice else 1.0)
	if v > 0.001:
		s.vel -= s.vel / v * minf(slow * dt, v)
	if inp.pitch > 0.3 and v < 7.5 and s.press == 0.0:
		s.vel += d * t.push * (1.0 - v / 7.5) * 1.6 * dt    # skate / pole push
	_boost(s, inp, d, dt)
	v = s.vel.length()
	if v > Tuning.MAX_SPEED:
		s.vel *= Tuning.MAX_SPEED / v
	if v < 0.35 and brake > 0.0:
		s.vel = Vector3.ZERO

	# --- crouch and pop -----------------------------------------------------------------------------------------
	if inp.jump:
		s.charge = minf(1.0, s.charge + dt / Tuning.CHARGE_TIME)
	elif s.jump_was and s.charge > 0.0:
		_pop(s, inp)
		return
	else:
		s.charge = 0.0

	# --- move and follow the surface ------------------------------------------------------------------------------
	s.pos += s.vel * dt
	if s.collide(dt):
		return
	g.sample(s.pos.x, s.pos.z, s.pos.y)
	var n2 := g.n
	var gap := (s.pos.y - g.h) * n2.y
	var vn := s.vel.dot(n2)
	var stick := Tuning.STICK_ABSORB if inp.jump else Tuning.STICK
	if s.boosting:
		stick -= 2.0
	if gap > 0.28 or (gap > 0.002 and vn > (Tuning.GRAVITY * n2.y + stick) * dt * 1.02 and v > 5.0):
		_leave(s)
		return
	if vn < -11.0 and s.invulnerable <= 0.0 and n.dot(n2) < 0.80:
		s.emit("slam", {"speed": -vn})
		s.bail("slam", n2 * -vn * 0.7)
		return
	s.pos -= n2 * gap
	g.sample(s.pos.x, s.pos.z, s.pos.y)
	s.pos.y = g.h
	s.stand()
	n2 = g.n
	var tangential := s.vel - n2 * s.vel.dot(n2)
	var tv := tangential.length()
	if tv > 0.01:
		s.vel = tangential / tv * lerpf(tv, s.vel.length(), 0.75)
	s.load_g = lerpf(s.load_g, clampf((gn - vn / dt * 0.9) / Tuning.GRAVITY, 0.0, 6.0), 1.0 - exp(-12.0 * dt))
	s.n = n2
	s.up = s.up.slerp(n2, 1.0 - exp(-18.0 * dt)).normalized()
	s.fwd = RiderSim.tangent(s.fwd, n2)
	if v > 3.0:
		s.try_rail(0.42, 0.25)


## Holding brake while steering drifts the skis around tightly and stores energy, released as a slingshot.
static func _power_carve(s: RiderSim, wants: bool, dt: float) -> void:
	var dir := signf(s.input.steer)
	if wants and (s.power == 0.0 or dir == s.power_dir):
		if s.power == 0.0:
			s.power_dir = dir
		var before := s.power
		s.power += dt
		for stage in [0.55, 1.25]:
			if before < stage and s.power >= stage:
				s.emit("carve_charge", {"stage": 1 if stage < 1.0 else 2})
	elif s.power > 0.0:
		if s.power >= 0.55:
			var stage := 2 if s.power >= 1.25 else 1
			s.surge = 0.55 if stage == 1 else 0.95
			s.add_stoke(0.06 * stage)
			s.emit("slingshot", {"stage": stage})
		s.power = 0.0


static func _boost(s: RiderSim, inp: RiderInput, d: Vector3, dt: float) -> void:
	var v := s.vel.length()
	if s.surge > 0.0 and v < Tuning.BOOST_CAP:
		s.vel += d * 8.0 * dt
	var on := inp.boost and s.stoke > 0.01
	if on and not s.boosting and s.stoke < 0.08:
		on = false
	if on:
		s.stoke = maxf(0.0, s.stoke - Tuning.BOOST_DRAIN * dt)
		if v < Tuning.BOOST_CAP:
			s.vel += d * Tuning.BOOST_ACCEL * (1.0 - 0.5 * v / Tuning.BOOST_CAP) * dt
		if not s.boosting:
			s.emit("boost")
	s.boosting = on


## Nose and tail presses: the board spins freely under the rider while momentum carries on.
static func _butter(s: RiderSim, inp: RiderInput, dt: float, v: float) -> void:
	if s.press == 0.0:
		if absf(inp.press) > 0.5 and v > 3.0 and s.mode_time > 0.08:
			s.press = signf(inp.press)
			s.press_time = 0.0
			s.press_spin = 0.0
			s.emit("butter_start", {"press": s.press})
		return
	s.press_time += dt
	var w: float = -inp.steer * s.tune.butter_spin
	s.press_spin -= w * dt
	s.fwd = s.fwd.rotated(s.n, w * dt)
	if absf(inp.press) < 0.3 or s.press_time > 3.4 or v < 2.0:
		# settle to the closest riding direction
		var dir := s.vel.normalized() if v > 0.5 else s.fwd * s.travel
		var a := dir.angle_to(s.fwd)
		var off := minf(a, PI - a)
		var grade := 3 if off < 0.45 else (2 if off < 0.85 else 1)
		s.travel = 1.0 if a < PI * 0.5 else -1.0
		s.emit("butter_end", {"press": s.press, "spin": s.press_spin, "time": s.press_time, "grade": grade})
		s.press = 0.0
		if off > 1.2 and v > 9.0:
			s.vel *= 0.72
			s.emit("stumble")


static func _pop(s: RiderSim, inp: RiderInput) -> void:
	var g := s.ground
	var v := s.vel.length()
	# popping right at a lip gives extra height
	var ahead := s.pos + s.vel * Tuning.LIP_WINDOW
	var drop := ahead.y - g.height(ahead.x, ahead.z, ahead.y + 1.0)
	var perfect := drop > 0.32 and v > 6.0
	launch(s, perfect, 0.0)


## Shared by ground pops and coyote pops.
static func launch(s: RiderSim, perfect: bool, late: float) -> void:
	var pop: float = lerpf(Tuning.POP_MIN, Tuning.POP_MAX, s.charge) * s.tune.pop
	if perfect:
		pop *= Tuning.PERFECT_POP
	var dir := (s.up * 0.55 + Vector3.UP * 0.45).normalized() if s.up.y > 0.5 else s.up
	if s.mode == RiderSim.Mode.GROUND:
		var pressed := s.press
		s.takeoff_patch = s.on_patch
		s.take_off(true)
		s.from_rail = false
		s.spin_vel = s.input.steer * Tuning.SPIN_RATE * 0.75
		s.emit("jump", {"pop": pop, "perfect": perfect, "press": pressed, "speed": s.takeoff_speed})
	else:
		s.jumped = true
		s.emit("jump", {"pop": pop, "perfect": perfect, "press": 0.0, "speed": s.takeoff_speed, "late": late})
	pop *= 1.0 - 0.5 * smoothstep(3.0, 13.0, _rise(s))   # a steep lip already does most of the work
	s.vel += dir * pop
	_soften_rise(s)
	_fit_to_rail(s)
	if s.pitch_after_jump and absf(s.input.pitch) > 0.4:
		s.pitch_armed = true
		s.flip_vel = -s.input.pitch * Tuning.FLIP_RATE * 0.8
	s.charge = 0.0


static func _leave(s: RiderSim) -> void:
	var g := s.ground
	s.takeoff_patch = g.patch
	if s.takeoff_patch == null:
		# the lip belongs to the feature we were on a moment ago
		g.sample(s.pos.x - s.vel.x * 0.03, s.pos.z - s.vel.z * 0.03, s.pos.y)
		s.takeoff_patch = g.patch
	var charge := s.charge
	s.take_off(false)
	s.charge = charge
	s.from_rail = false
	s.spin_vel = s.edge * 2.2
	_soften_rise(s)
	s.emit("leave", {"speed": s.takeoff_speed})


## A pop right in front of a rail turns into a hop onto its first metres, a little sideways if need be. At park speed a
## full one would sail over the whole thing. Steep lips are left alone, they are for flying.
static func _fit_to_rail(s: RiderSim) -> void:
	var v := Vector2(s.vel.x, s.vel.z).length()
	var p := s.takeoff_patch
	if not s.assist or v < 4.0 or p != null and p.kind == SurfacePatch.Kind.KICKER and p.rise * p.power / p.length > 0.25:
		return
	var way := Vector3(s.vel.x / v, 0, s.vel.z / v)
	var right := way.cross(Vector3.UP)
	for r: RailPath in s.ground.rails_near(s.pos.x + way.x * 7.0, s.pos.z + way.z * 7.0):
		var first := r.pts[0].distance_squared_to(s.pos) < r.pts[-1].distance_squared_to(s.pos)
		var start := (r.pts[0] if first else r.pts[-1]) - s.pos
		var ahead := start.dot(way)
		if ahead < -1.0 or ahead > 9.0 or absf(start.dot(right)) > Tuning.RAIL_MAGNET + r.half:
			continue
		var onto := minf(r.length * 0.3, 4.0)
		r.at(onto if first else r.length - onto)
		if absf(r.dir.dot(way)) < 0.8:
			continue
		var t := maxf((ahead + onto) / v, 0.1)
		s.vel.y = minf(s.vel.y, (r.point.y + 0.1 - s.pos.y) / t + 0.5 * Tuning.GRAVITY_AIR * t)
		s.vel += right * clampf((r.point - s.pos).dot(right) / t, -Tuning.RAIL_HOP, Tuning.RAIL_HOP)
		return


## Speed away from the general slope of the hill (not of the kicker).
static func _rise(s: RiderSim) -> float:
	var fall := 0.0
	if s.takeoff_patch != null:
		fall = -s.takeoff_patch.slope * (s.vel.x * s.takeoff_patch.dx + s.vel.z * s.takeoff_patch.dz)
	else:
		fall = Vector2(s.vel.x, s.vel.z).length() * 0.22
	return s.vel.y + fall


## Keeps huge launches huge, but not absurd.
static func _soften_rise(s: RiderSim) -> void:
	var cap := Tuning.RISE_SOFT
	var cut := 0.5
	var p := s.takeoff_patch
	if p != null and p.kind == SurfacePatch.Kind.PIPE:
		# off a wall all of the speed turns into height, and behind the end of the pipe there is only flat snow
		var left := p.length - (s.pos.x - p.pos.x) * p.dx - (s.pos.z - p.pos.z) * p.dz
		cap *= lerpf(0.62, 1.0, smoothstep(6.0, 28.0, left))
		cut = 0.65
	var over := _rise(s) - cap
	if over > 0.0:
		s.vel.y -= over * cut
