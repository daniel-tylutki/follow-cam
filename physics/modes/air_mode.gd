class_name AirMode
extends RefCounted
## Flight: spins, flips, grabs, pipe assist, landing prediction and the landing itself.

enum Grade { BAIL, SKETCHY, CLEAN, PERFECT }


static func step(s: RiderSim, dt: float) -> void:
	var g := s.ground
	var inp := s.input
	s.air_time += dt
	# late pop: the lip is already behind, but only just
	if s.charge > 0.0:
		if inp.jump:
			s.charge = minf(1.0, s.charge + dt / Tuning.CHARGE_TIME)
		if s.air_time > Tuning.COYOTE:
			s.charge = 0.0
		elif not inp.jump and not s.jumped:
			GroundMode.launch(s, s.takeoff_speed > 6.0, s.air_time)
	_rotate(s, inp, dt)
	_grab(s, inp, dt)

	s.vel.y -= Tuning.GRAVITY_AIR * dt
	s.vel *= 1.0 - 0.0011 * s.vel.length() * dt
	if s.takeoff_patch != null and s.takeoff_patch.kind == SurfacePatch.Kind.PIPE:
		_pipe_assist(s, dt)
	if s.assist:
		_follow_flight(s, dt)
	_rail_assist(s, dt)
	var y0 := s.pos.y
	s.pos += s.vel * dt
	if s.collide(dt):
		return
	if s.try_rail(0.30, 0.40 if s.vel.y < 0.5 else 0.05):
		return

	s.predict_in -= dt
	if s.predict_in <= 0.0:
		s.predict_in = 0.09
		_predict(s)
	# ease the body toward the slope it is going to land on
	if s.land_n.dot(s.air_up) > -0.5:
		s.air_up = s.air_up.slerp(s.land_n, 1.0 - exp(-(2.2 + 2.0 / maxf(s.eta, 0.25)) * dt)).normalized()

	g.sample(s.pos.x, s.pos.z, y0 + 0.1)
	var gap := (s.pos.y - g.h) * g.n.y
	s.peak_height = maxf(s.peak_height, s.pos.y - g.h)
	if gap <= 0.0 and s.air_time > 0.03:
		if s.vel.dot(g.n) < 0.6:
			_land(s, gap)
		else:
			s.pos -= g.n * gap


static func _rotate(s: RiderSim, inp: RiderInput, dt: float) -> void:
	if not s.pitch_armed and absf(inp.pitch) < 0.3:
		s.pitch_armed = true
	var pitch := inp.pitch if s.pitch_armed else 0.0
	# --- spin
	if absf(inp.steer) > 0.2:
		s.spin_vel = move_toward(s.spin_vel, inp.steer * Tuning.SPIN_RATE, Tuning.SPIN_ACCEL * dt)
	elif s.assist:
		s.spin_vel = _settle(s.spin, s.spin_vel, PI, Tuning.SPIN_RATE, 1.45, s.eta, dt)
	else:
		s.spin_vel = move_toward(s.spin_vel, 0.0, 16.0 * dt)
	s.spin += s.spin_vel * dt
	# --- flip
	if absf(pitch) > 0.2:
		s.flip_vel = move_toward(s.flip_vel, -pitch * Tuning.FLIP_RATE, Tuning.FLIP_ACCEL * dt)
	elif s.assist:
		s.flip_vel = _settle(s.flip, s.flip_vel, TAU, Tuning.FLIP_RATE, 2.6, s.eta, dt)
	else:
		s.flip_vel = move_toward(s.flip_vel, 0.0, 12.0 * dt)
	s.flip += s.flip_vel * dt


## With the stick released, finish the rotation to the next clean angle if it is close, otherwise drift back.
static func _settle(angle: float, w: float, unit: float, max_rate: float, window: float, eta: float, dt: float) -> float:
	var target := roundf(angle / unit) * unit
	if absf(w) > 0.8:
		var ahead := (ceilf(angle / unit) if w > 0.0 else floorf(angle / unit)) * unit
		if absf(ahead - angle) < window or absf(w) > max_rate * 0.9 and absf(ahead - angle) < window * 1.25:
			target = ahead
	var err := target - angle
	var urgency := clampf(1.2 / maxf(eta, 0.12), 3.2, 9.0)
	var want := clampf(err * urgency, -max_rate, max_rate)
	return move_toward(w, want, 42.0 * dt)


static func _grab(s: RiderSim, inp: RiderInput, dt: float) -> void:
	var id := inp.grab + (4 if inp.grab_alt and inp.grab > 0 else 0)
	if s.air_time < 0.08:
		id = 0
	if id != s.grab:
		if id > 0:
			s.emit("grab", {"id": id})
		elif s.grab > 0:
			s.emit("grab_end", {"id": s.grab})
		s.grab = id
		s.grab_time = 0.0
	if s.grab > 0:
		s.grab_time += dt
		s.emit("grab_hold", {"id": s.grab, "dt": dt})


## Off a pipe wall or a bank the flight bends back down the slope. The skis turn with it, so a plain air lands
## straight and spins are counted on top of the natural line.
static func _follow_flight(s: RiderSim, dt: float) -> void:
	if s.air_time < 0.10:
		return
	var way := s.vel + Vector3(0, -Tuning.GRAVITY_AIR * s.eta, 0)
	way -= s.land_n * way.dot(s.land_n)
	if way.length_squared() < 4.0 or s.air_up.dot(s.land_n) < 0.1:
		return
	var now := RiderSim.tangent(s.air_fwd, s.air_up) * s.travel
	var a := now.signed_angle_to(RiderSim.tangent(way, s.air_up), s.air_up)
	if absf(a) > 2.5:
		# straight up and straight down again: come round on the downhill side
		var f := s.ground.field
		f.sample(s.land_pos.x, s.land_pos.z)
		a = absf(a) * signf(now.signed_angle_to(Vector3(-f.dhdx, 0, -f.dhdz), s.air_up))
	s.air_fwd = s.air_fwd.rotated(s.air_up, a * (1.0 - exp(-clampf(1.8 / maxf(s.eta, 0.15), 2.0, 9.0) * dt)))


## Keeps vertical airs above the pipe wall so they come back down on the transition instead of the deck,
## and before the pipe runs out into flat snow.
static func _pipe_assist(s: RiderSim, dt: float) -> void:
	var p := s.takeoff_patch
	if s.takeoff_up.y > 0.72:
		return
	var rx := s.pos.x - p.pos.x
	var rz := s.pos.z - p.pos.z
	var v := rz * p.dx - rx * p.dz
	var side := signf(v)
	var right := Vector3(-p.dz, 0, p.dx)
	var out := s.vel.dot(right) * side
	var over := absf(v) - (p.half - 0.55)
	var want := clampf(-over * 2.2, -2.4, 0.9)
	s.vel += right * side * (want - out) * 0.10
	var axis := Vector3(p.dx, 0, p.dz)
	var along := s.vel.dot(axis)
	var end := p.length - 7.0
	if along > 2.0 and (s.takeoff_pos - p.pos).dot(axis) < end - 8.0 and (s.pos - p.pos).dot(axis) + along * s.eta > end:
		s.vel -= axis * minf(5.0 * dt, along - 2.0)


## A gentle pull toward a rail the rider is clearly aiming for.
static func _rail_assist(s: RiderSim, dt: float) -> void:
	if not s.assist or s.air_time < 0.05:
		return
	for r: RailPath in s.ground.rails_near(s.pos.x, s.pos.z):
		if r == s.last_rail and s.last_rail_time < 0.35:
			continue
		r.closest(s.pos)
		var dy := s.pos.y - r.point.y
		if dy < -0.35 or dy > 3.2 or r.s <= 0.0 or r.s >= r.length:
			continue
		# strictly sideways: above a sloping rail its closest point lies behind the rider, and pulling there would brake
		var side := Vector3(r.dir.z, 0, -r.dir.x).normalized()
		var d := (r.point - s.pos).dot(side)
		if absf(d) > Tuning.RAIL_MAGNET + r.half:
			continue
		var hv := Vector3(s.vel.x, 0, s.vel.z)
		if absf(hv.dot(r.dir)) < hv.length() * 0.75:
			continue
		s.vel += side * (d * 7.0 - hv.dot(side)) * minf(1.0, 9.0 * dt)
		_press_onto(s, r, dt)
		return


## Pushes a flight just above a rail down a little, so that it ends on the rail's first half and not behind it.
static func _press_onto(s: RiderSim, r: RailPath, dt: float) -> void:
	if absf(s.flip_vel) > 1.5:
		return
	var flat := Vector3(r.dir.x, 0, r.dir.z)
	var slope := r.dir.y / flat.length()                       # of the rail, along its own direction
	flat = flat.normalized()
	var along := s.vel.dot(flat)
	var high := s.pos.y - r.point.y - slope * (s.pos - r.point).dot(flat)
	var t := clampf((r.length - r.s if along > 0.0 else r.s) / maxf(absf(along), 1.0) * 0.4, 0.1, 0.4)
	var need := 2.0 * (high + (s.vel.y - slope * along) * t) / (t * t)
	s.vel.y -= clampf(need - Tuning.GRAVITY_AIR, 0.0, Tuning.RAIL_PRESS) * dt


static func _predict(s: RiderSim) -> void:
	var g := s.ground
	var p := s.pos
	var v := s.vel
	var h := 0.05
	var t := 0.0
	var py := p.y
	for i in 90:
		v.y -= Tuning.GRAVITY_AIR * h
		p += v * h
		t += h
		if p.y <= g.height(p.x, p.z, py + 0.1):
			break
		py = p.y
		if i == 20:
			h = 0.08
	s.eta = t
	s.land_pos = p
	g.sample(p.x, p.z, py + 0.3)
	s.land_n = g.n


static func _land(s: RiderSim, gap: float) -> void:
	var g := s.ground
	var n := g.n
	s.pos -= n * gap
	s.pos.y = g.h
	s.stand()
	var b := s.air_basis()
	var impact := -s.vel.dot(n)
	var vt := s.vel + n * impact
	var v := vt.length()
	var tilt := rad_to_deg(b.y.angle_to(n))
	var f := RiderSim.tangent(-b.z, n)
	var off := 0.0
	var travel := 1.0
	if v > 1.0:
		off = rad_to_deg(f.angle_to(vt))
		if off > 90.0:
			off = 180.0 - off
			travel = -1.0
	var grade := Grade.BAIL
	if off <= Tuning.LAND_PERFECT[0] and tilt <= Tuning.LAND_PERFECT[1]:
		grade = Grade.PERFECT
	elif off <= Tuning.LAND_CLEAN[0] and tilt <= Tuning.LAND_CLEAN[1]:
		grade = Grade.CLEAN
	elif off <= Tuning.LAND_SKETCHY[0] and tilt <= Tuning.LAND_SKETCHY[1]:
		grade = Grade.SKETCHY
	if s.air_time < 0.35 and tilt < 60.0 and grade == Grade.BAIL:
		grade = Grade.SKETCHY   # tiny hops are forgiven
	if grade > Grade.SKETCHY and s.grab > 0 and s.air_time > 0.4:
		grade = Grade.SKETCHY   # still holding the grab
	if impact > Tuning.IMPACT_HEAVY and grade == Grade.PERFECT:
		grade = Grade.CLEAN
	if impact > Tuning.IMPACT_BAIL and s.invulnerable <= 0.0:
		grade = Grade.BAIL
	if s.surface == Ground.Surface.ROCK and impact > 9.0:
		grade = mini(grade, Grade.SKETCHY)
	var info := {
		"grade": grade, "impact": impact, "air": s.air_time, "spin": s.spin, "flip": s.flip, "speed": v, "off": off, "tilt": tilt,
		"height": s.peak_height, "drop": s.takeoff_pos.y - s.pos.y, "distance": Vector2(s.pos.x - s.takeoff_pos.x, s.pos.z - s.takeoff_pos.z).length(),
		"takeoff_switch": s.travel < 0.0, "switch": travel < 0.0, "from": s.takeoff_pos, "pos": s.pos, "jumped": s.jumped,
		"patch": s.takeoff_patch.type if s.takeoff_patch != null else "", "from_rail": s.from_rail,
	}
	s.grab = 0
	s.n = n
	s.up = b.y.slerp(n, 0.6).normalized() if tilt < 90.0 else n
	s.vel = vt
	if grade == Grade.BAIL:
		s.emit("land", info)
		s.vel = vt * 0.8 + n * minf(impact * 0.3, 4.5)
		s.bail("landing")
		return
	s.fwd = f
	s.travel = travel
	s.edge = 0.0
	s.slip = 0.0
	s.power = 0.0
	match grade:
		Grade.PERFECT:
			s.vel += vt.normalized() * (1.6 if s.air_time > 0.5 else 0.0)
		Grade.SKETCHY:
			s.vel *= 0.86
	s.set_mode(RiderSim.Mode.GROUND)
	s.still = false
	s.load_g = 1.0 + impact * 0.22
	s.emit("land", info)
