class_name BailMode
extends RefCounted
## A slapstick tumble that keeps some momentum, then the rider gets back up: across the slope first, as on a real one,
## and only turning downhill once on the feet. RiderAnimator poses the body from `s.rise`.

const RISE := 1.45                 ## seconds to get up; jump makes it quicker
const HURRY := 2.0
const SETTLE := 0.24               ## part of it in which the skis come to lie across the slope
const TURN := 0.80                 ## from here on they turn downhill


static func step(s: RiderSim, dt: float) -> void:
	if s.rise > 0.0:
		_rise(s, dt)
		return
	var g := s.ground
	s.vel.y -= Tuning.GRAVITY * dt
	s.pos += s.vel * dt
	s.collide(dt)
	g.sample(s.pos.x, s.pos.z, s.pos.y + 0.3)
	var gap := (s.pos.y - g.h) * g.n.y
	if gap <= 0.02:
		s.pos.y = g.h
		var vn := s.vel.dot(g.n)
		if vn < 0.0:
			if vn < -4.0:
				s.emit("tumble_hit", {"speed": -vn, "pos": s.pos})
			s.vel -= g.n * vn * (1.28 if vn < -2.5 else 1.0)
		var v := s.vel.length()
		var fric := 11.0 if g.surface_at(s.pos.x, s.pos.z) != Ground.Surface.ICE else 1.6
		s.vel -= s.vel.normalized() * minf(fric * dt, v)
		s.n = g.n
		s.tumble *= 1.0 - 1.1 * dt
	var w := s.tumble.length()
	if w > 0.05:
		s.tumble_basis = (Basis(s.tumble / w, w * dt) * s.tumble_basis).orthonormalized()
	s.bail_wait += dt
	var v := s.vel.length()
	var eager := s.input.jump and not s.jump_was and s.bail_wait > 0.55
	if gap <= 0.3 and ((s.bail_wait > 1.05 and (v < 7.0 or s.tumble.length() < 2.4)) or s.bail_wait > 2.1 or eager):
		_begin_rise(s)


static func _begin_rise(s: RiderSim) -> void:
	var g := s.ground
	g.sample(s.pos.x, s.pos.z, s.pos.y + 0.5)
	s.n = g.n
	s.up = g.n
	var down := RiderSim.tangent(Vector3(g.n.x, 0, g.n.z + 0.05), g.n)
	s.fwd = RiderSim.tangent(s.vel, g.n) if s.vel.length() > 2.5 else down
	s.travel = 1.0
	s.rise = 0.001
	s.rise_from = s.tumble_basis
	# a snowboarder sits facing downhill, a skier takes whichever way is closer
	var across := g.n.cross(s.fwd)
	s.rise_side = s.stance if s.is_board else (1.0 if across.dot(-s.tumble_basis.z) >= 0.0 else -1.0)
	s.emit("get_up")


static func _rise(s: RiderSim, dt: float) -> void:
	var g := s.ground
	s.vel.y -= Tuning.GRAVITY * dt
	s.pos += s.vel * dt
	s.collide(dt)
	g.sample(s.pos.x, s.pos.z, s.pos.y + 0.5)
	if s.pos.y - g.h > 0.6:
		s.rise = 0.0                    # slid over an edge: keep tumbling
		s.bail_wait = 0.6
		return
	s.pos.y = g.h
	s.n = g.n
	s.up = s.up.slerp(g.n, 1.0 - exp(-14.0 * dt)).normalized()
	s.vel = (s.vel - g.n * s.vel.dot(g.n)) * exp(-1.9 * dt)
	s.fwd = RiderSim.tangent(s.fwd, s.up)
	var before := s.rise
	s.rise = minf(s.rise + dt / RISE * (HURRY if s.input.jump else 1.0), 1.0)
	if before < TURN and s.rise >= TURN:
		s.emit("shake_off")
	var yaw := PI * 0.5 * s.rise_side * (1.0 - smoothstep(TURN, 1.0, s.rise))
	var stand := Basis(s.fwd.cross(s.up).normalized(), s.up, -s.fwd) * Basis(Vector3.UP, yaw)
	s.tumble_basis = s.rise_from.orthonormalized().slerp(stand.orthonormalized(), smoothstep(0.0, SETTLE, s.rise)).orthonormalized()
	if s.rise >= 1.0:
		_ride_on(s)


static func _ride_on(s: RiderSim) -> void:
	s.stand()
	s.up = s.n
	s.fwd = RiderSim.tangent(s.fwd, s.n)
	s.vel = s.fwd * clampf(s.vel.length(), 3.5, 12.0)
	s.rise = 0.0
	s.edge = 0.0
	s.charge = 0.0
	s.jump_was = false
	s.invulnerable = 1.0
	s.set_mode(RiderSim.Mode.GROUND)
	s.emit("recover")
