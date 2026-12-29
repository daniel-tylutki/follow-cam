class_name LiftMode
extends RefCounted
## Getting on a chairlift and riding it. The rider waits at the loading spot, hops onto the chair that comes up from
## behind and then moves exactly with that chair. The ride can be jumped off anywhere.

const HOP := 0.5               ## seconds from the snow to the seat
const FEET := 0.45             ## how far the skis hang below the seat
const ROOM := 0.17             ## how far forward the rider sits, for the backpack


static func enter(s: RiderSim, lift: Lift) -> void:
	s.lift = lift
	s.lift_chair = lift.call_chair()
	s.lift_from = lift.load_point(s.ground.field)
	var rise := s.ground.field.height(s.lift_from.x + lift.dir.x, s.lift_from.z + lift.dir.z) - s.lift_from.y
	s.lift_up = (Vector3.UP - lift.dir * rise).normalized()
	s.lift_in = 0.0
	s.vel = Vector3.ZERO
	s.travel = 1.0
	s.edge = 0.0
	s.charge = 0.0
	s.grab = 0
	s.set_mode(RiderSim.Mode.LIFT)
	follow(s)
	s.emit("lift_on", {"lift": lift})


## Puts the rider where the chair is now. Also called for every drawn frame, so the two can never drift apart.
static func follow(s: RiderSim, ahead := 0.0) -> void:
	var l := s.lift
	var hop_at := (Lift.LOAD_AT - Lift.LOAD_FROM) / Lift.SPEED - HOP
	s.lift_in = maxf(s.lift_in, clampf((s.mode_time + ahead - hop_at) / HOP, 0.0, 1.0))
	var t := l.seat_transform(s.lift_chair)
	var k := smoothstep(0.0, 1.0, s.lift_in)
	s.pos = s.lift_from.lerp(t * Vector3(0, -FEET, -ROOM), k) + Vector3.UP * sin(s.lift_in * PI) * 0.3
	s.up = s.lift_up.lerp(t.basis.y, k).normalized()
	s.fwd = RiderSim.tangent(-t.basis.z, s.up)
	s.vel = s.fwd * l.speed * k


static func step(s: RiderSim, _dt: float) -> void:
	follow(s)
	if s.lift_in < 1.0:
		return
	if s.input.jump and not s.jump_was:
		leave(s, false)
	elif s.lift.loop_pos(s.lift_chair) > s.lift.length - 3.0:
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
