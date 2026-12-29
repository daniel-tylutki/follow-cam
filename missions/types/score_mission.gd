class_name ScoreMission
extends Mission
## As many points as possible before the clock or the slope runs out.


func _build() -> void:
	var n := run_near(session.player.pos_now.x, goal_z)
	var q: Array = n[0].pts[n[1]]
	if absf(q[1] - goal_z) < 60.0:
		finish_line(q[0], q[1], Vector2(0, 1))


func _start() -> void:
	session.tracker.reset()


func _step(_dt: float) -> void:
	if session.player.pos_now.z > goal_z and sim.mode != RiderSim.Mode.AIR:
		_time_up()


func _time_up() -> void:
	session.tracker.close()
	finish(session.tracker.score, "%s points" % UiKit.number(session.tracker.score))


func lower_is_better() -> bool:
	return false


func status() -> Dictionary:
	var left := maxf(float(data.time) - time, 0.0)
	var s := session.tracker.score
	var goal: int = data.medals[2]
	for m: float in [data.medals[2], data.medals[1], data.medals[0]]:
		goal = int(m)
		if s < m:
			break
	return {"big": UiKit.number(s), "line": "%d s left   next medal %s" % [ceili(left), UiKit.number(goal)], "fraction": clampf(float(s) / goal, 0.0, 1.0), "warn": left < 10.0}


func show_value(v: float) -> String:
	return UiKit.number(int(v))
