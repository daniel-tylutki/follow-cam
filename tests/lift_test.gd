extends Node
## Headless: gets on every lift of every map in the real game. The rider has to wait on the snow, end up on an empty chair,
## stay exactly on it, stop together with it when the game is paused, and arrive at the top.
## godot --headless --fixed-fps 60 --path . res://tests/lift_test.tscn [-- map=kestrel]

var main: Main
var bad := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var only := ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("map="):
			only = s.substr(4)
	Save.enabled = false
	Save.data = Save.FRESH.duplicate(true)
	main = load("res://game/main.tscn").instantiate()
	main.focus_pause = false
	add_child(main)
	await _loaded()
	for id: String in MapList.IDS:
		if only != "" and only != id:
			continue
		main.start_free_ride(id, "")
		await _loaded()
		for l in main.session.world.lifts:
			await _ride(id, l)
	print("LIFTS ", "OK" if bad == 0 else "FAILED (%d problems)" % bad)
	get_tree().quit(1 if bad else 0)


func _loaded() -> void:
	while main.state == Main.State.LOADING:
		await get_tree().process_frame
	await _frames(20)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("   PROBLEM: ", what)


## Distance between the drawn rider and the place on their chair, worked out like the chair shader does it.
func _off(l: Lift, s: RiderSim) -> float:
	var at := fposmod(s.lift_chair * l.gap + l.phase, l.length * 2.0)
	var right := Vector3(-l.dir.z, 0, l.dir.x)
	var sway := sin(l.clock * 0.9 + s.lift_chair * l.gap * 0.7) * 0.05
	var seat := l._start + l.dir * at + right * (Lift.SIDE - Lift.SEAT_DROP * sway)
	seat.y = l.cable_y(at) - Lift.SEAT_DROP
	var fwd := l.dir if at <= l.length else -l.dir
	return seat.distance_to(main.session.player.pos_now + Vector3.UP * LiftMode.FEET - fwd * LiftMode.ROOM)


func _ride(map: String, l: Lift) -> void:
	var ses := main.session
	var s := ses.player.sim
	ses.place(l.bottom.x, l.bottom.z, atan2(-l.dir.x, -l.dir.z))
	await _frames(20)
	ses.interact()
	await _frames(2)
	_check(s.mode == RiderSim.Mode.LIFT and s.lift == l, "did not get on")
	if s.lift != l:
		return
	_check(not l._taken.has(s.lift_chair), "the chair is taken")
	_check(absf(s.pos.y - s.lift_from.y) < 0.05, "does not wait on the snow")
	var t := 0
	while s.lift_in < 1.0 and t < 240:
		await get_tree().process_frame
		t += 1
	_check(t < 120, "boarding takes %d frames" % t)
	var worst := 0.0
	for i in 200:
		await get_tree().process_frame
		worst = maxf(worst, _off(l, s))
	main.pause()
	var was := [l.phase, l.clock, ses.player.pos_now]
	await _frames(60)
	_check(was == [l.phase, l.clock, ses.player.pos_now], "moves while the game is paused")
	main.back()
	t = 0
	while s.mode == RiderSim.Mode.LIFT and t < 60 * 240:
		await get_tree().process_frame
		if s.mode == RiderSim.Mode.LIFT:
			worst = maxf(worst, _off(l, s))
		t += 1
	_check(worst < 0.05, "up to %.2f m away from the chair" % worst)
	_check(ses.player.pos_now.distance_to(l.top) < 6.0, "does not arrive at the top")
	print("%s %s: rode to the top in %.0f s, never more than %.3f m off the chair" % [map, l.info.id, t / 60.0, worst])
