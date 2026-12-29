class_name BailMode
extends RefCounted
## A slapstick tumble that keeps some momentum, then the rider hops back up.


static func step(s: RiderSim, dt: float) -> void:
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
		var fric := 5.5 if g.surface_at(s.pos.x, s.pos.z) != Ground.Surface.ICE else 1.6
		s.vel -= s.vel.normalized() * minf(fric * dt, v)
		s.n = g.n
		s.tumble *= 1.0 - 1.1 * dt
	var w := s.tumble.length()
	if w > 0.05:
		s.tumble_basis = (Basis(s.tumble / w, w * dt) * s.tumble_basis).orthonormalized()
	s.bail_wait += dt
	var v := s.vel.length()
	var eager := s.input.jump and not s.jump_was and s.bail_wait > 0.55
	if gap <= 0.3 and ((s.bail_wait > 1.05 and v < 6.0) or s.bail_wait > 2.3 or eager):
		recover(s)


static func recover(s: RiderSim) -> void:
	var g := s.ground
	g.sample(s.pos.x, s.pos.z, s.pos.y + 0.5)
	s.pos.y = g.h
	s.stand()
	s.n = g.n
	s.up = g.n
	var down := RiderSim.tangent(Vector3(g.n.x, 0, g.n.z + 0.05), g.n)
	var dir := RiderSim.tangent(s.vel, g.n) if s.vel.length() > 2.5 else down
	s.fwd = dir
	s.travel = 1.0
	s.vel = dir * clampf(s.vel.length() * 0.75, 3.5, 12.0)
	s.edge = 0.0
	s.charge = 0.0
	s.jump_was = false
	s.invulnerable = 1.0
	s.set_mode(RiderSim.Mode.GROUND)
	s.emit("recover")
