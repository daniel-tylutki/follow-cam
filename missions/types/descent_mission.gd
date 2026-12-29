class_name DescentMission
extends Mission
## The whole mountain in one take. A crash ends it.


func _build() -> void:
	var n := run_near(session.player.pos_now.x, goal_z)
	var q: Array = n[0].pts[n[1]]
	finish_line(q[0], q[1], Vector2(0, 1))


func _step(_dt: float) -> void:
	if session.player.pos_now.z > goal_z:
		finish(time, "One take, no cuts")


func _on_event(event: String, _d: Dictionary) -> void:
	if event == "bail" and running:
		fail("The take is ruined")


func status() -> Dictionary:
	var z0: float = data.start.z
	var done := clampf((session.player.pos_now.z - z0) / (goal_z - z0), 0.0, 1.0)
	return {"big": UiKit.clock(time), "line": "%d%% down   no bails" % int(done * 100.0), "fraction": done}
