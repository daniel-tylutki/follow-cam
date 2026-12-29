class_name GrindMission
extends Mission
## Metres of rail, log and roof before the goal.

var _metres := 0.0


func _metres_now() -> float:
	return _metres + (sim.rail_dist if sim.mode == RiderSim.Mode.GRIND else 0.0)


func _on_event(event: String, d: Dictionary) -> void:
	if event == "grind_end" and running:
		_metres += d.dist
		toast.emit("+%d m" % int(d.dist), true)
		if _metres >= data.medals[0]:
			_wrap()


func _step(_dt: float) -> void:
	if session.player.pos_now.z > goal_z:
		_wrap()


func _time_up() -> void:
	_wrap()


func _wrap() -> void:
	finish(_metres_now(), "%d m of grinding" % int(_metres_now()))


func lower_is_better() -> bool:
	return false


## Points at the next log ahead.
func target() -> Vector3:
	var p := session.player.pos_now
	var best := Vector3.INF
	for r: Dictionary in session.world.map.info.rails:
		var q: Array = r.p[0]
		if q[2] > p.z + 4.0 and q[2] < goal_z and Vector2(q[0] - p.x, q[2] - p.z).length() < 420.0 and (best == Vector3.INF or q[2] < best.z):
			best = Vector3(q[0], q[1] + 1.2, q[2])
	return best


func status() -> Dictionary:
	return {"big": "%d m" % int(_metres_now()), "line": "%d s left   gold at %d m" % [ceili(float(data.time) - time), data.medals[0]], "fraction": clampf(_metres_now() / data.medals[0], 0.0, 1.0)}


func show_value(v: float) -> String:
	return "%d m" % int(v)
