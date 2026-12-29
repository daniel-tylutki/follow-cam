class_name LiftMode
extends RefCounted
## Sitting on a chairlift. The ride can be jumped off anywhere.


static func enter(s: RiderSim, lift: Lift, loop_pos: float) -> void:
	s.lift = lift
	s.lift_s = loop_pos
	s.vel = Vector3.ZERO
	s.charge = 0.0
	s.grab = 0
	s.set_mode(RiderSim.Mode.LIFT)
	s.emit("lift_on", {"lift": lift})


static func step(s: RiderSim, dt: float) -> void:
	var l := s.lift
	s.lift_s += l.speed * dt
	var t := l.seat_transform(s.lift_s)
	var p := t.origin + Vector3.DOWN * 0.45
	s.vel = (p - s.pos) / dt if s.mode_time > dt * 2.0 else Vector3.ZERO
	s.pos = p
	s.fwd = -t.basis.z
	s.up = Vector3.UP
	s.travel = 1.0
	if s.mode_time < 0.6:
		return
	if s.input.jump and not s.jump_was:
		leave(s, false)
	elif s.lift_s > l.length - 3.0:
		arrive(s)


static func leave(s: RiderSim, _at_top: bool) -> void:
	var v := s.fwd * s.lift.speed
	s.emit("lift_off", {"lift": s.lift, "jumped": true})
	s.lift = null
	s.vel = v + Vector3.UP * 2.0
	s.takeoff_patch = null
	s.take_off(true)
	s.from_rail = false


static func arrive(s: RiderSim) -> void:
	var l := s.lift
	s.emit("lift_off", {"lift": l, "jumped": false})
	s.lift = null
	s.spawn(l.top.x, l.top.z, atan2(-l.dir.x, -l.dir.z), 4.0)
