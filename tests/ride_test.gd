extends Node
## Headless: the autopilot rides runs and the test fails on falls through the snow, NaNs, stalls or odd speeds.
## godot --headless --path . res://tests/ride_test.tscn -- map=kestrel [runs=main,yard] [style=0.6] [board=1] [start=<path index>] [debug=1]

var a_debug := false
var a_start := 0


func _ready() -> void:
	var a := {"map": "kestrel", "runs": "", "style": "0.6", "board": "0"}
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	a_debug = a.has("debug")
	a_start = int(a.get("start", "0"))
	var map: MapData = await MapData.load_map(a.map)
	var field := Heightfield.new()
	field.setup(map)
	var ground := Ground.new()
	var t0 := Time.get_ticks_usec()
	ground.setup(map, field)
	print("ground setup %.1f ms, %d obstacles" % [(Time.get_ticks_usec() - t0) / 1000.0, ground.ob_x.size()])
	var bad := 0
	for run in map.info.runs:
		if a.runs != "" and not (run.id in (a.runs as String).split(",")):
			continue
		bad += _ride(ground, run, float(a.style), a.board == "1")
	print("RIDE ", "OK" if bad == 0 else "FAILED (%d problems)" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _ride(ground: Ground, run: Dictionary, style: float, board: bool) -> int:
	var sim := RiderSim.new()
	sim.setup(ground, board)
	var bot := Bot.new()
	bot.setup(sim, (run.pts as Array).slice(a_start), 3)
	bot.style = style
	var st := bot.start_pose()
	sim.spawn(st.x, st.z, st.yaw)
	var bad := 0
	var t := 0.0
	var vmax := 0.0
	var airs := 0
	var max_air := 0.0
	var max_h := 0.0
	var grades := [0, 0, 0, 0]
	var bails := {}
	var misses := 0
	var grinds := 0
	var slow := 0.0
	var steps := 0
	var usec := 0
	var dist := 0.0
	var last := sim.pos
	while not bot.done and t < 260.0:
		bot.think(Tuning.STEP)
		var u := Time.get_ticks_usec()
		sim.step(Tuning.STEP)
		usec += Time.get_ticks_usec() - u
		steps += 1
		t += Tuning.STEP
		dist += last.distance_to(sim.pos)
		last = sim.pos
		vmax = maxf(vmax, sim.speed())
		if not sim.pos.is_finite() or not sim.vel.is_finite():
			print("   NaN at t=", t)
			return bad + 1
		var gh := ground.height(sim.pos.x, sim.pos.z, sim.pos.y + 0.5)
		if sim.pos.y < gh - 0.6:
			print("   under the snow by %.2f at %s mode %d" % [gh - sim.pos.y, sim.pos, sim.mode])
			bad += 1
			if bad > 3:
				return bad
		if sim.speed() < 1.0 and sim.mode == RiderSim.Mode.GROUND:
			slow += Tuning.STEP
			if a_debug and fmod(slow, 1.0) < Tuning.STEP and slow < 5.0:
				ground.sample(sim.pos.x, sim.pos.z, sim.pos.y)
				print("   slow at ", sim.pos, " v ", sim.vel, " fwd ", sim.fwd, " travel ", sim.travel, " n ", ground.n, " edge ", sim.edge, " in ", sim.input.steer, "/", sim.input.pitch, " surf ", sim.surface,
						" obs ", Array(ground.obstacles_near(sim.pos.x, sim.pos.z)).map(func(i): return [ground.ob_x[i], ground.ob_z[i], ground.ob_r[i]]))
		for e in sim.events:
			match e[0]:
				"land":
					if a_debug and e[1].air > 0.3:
						print("   air %.2f s from (%.0f, %.0f) to (%.0f, %.0f)  drop %.1f high %.1f impact %.1f grade %d speed %.1f" % [e[1].air, e[1].from.x, e[1].from.z, e[1].pos.x, e[1].pos.z,
								e[1].drop, e[1].height, e[1].impact, e[1].grade, e[1].speed])
					if e[1].air > 0.3:
						airs += 1
						grades[e[1].grade] += 1
						max_air = maxf(max_air, e[1].air)
						max_h = maxf(max_h, e[1].height)
				"bail":
					bails[e[1].reason] = bails.get(e[1].reason, 0) + 1
				"near_miss":
					misses += 1
				"grind_start":
					grinds += 1
		sim.events.clear()
	if not bot.done:
		print("   did not finish: stopped at ", sim.pos, " index ", bot.index, "/", bot.path.size())
		bad += 1
	if slow > 6.0:
		print("   stood still for %.1f s" % slow)
		bad += 1
	print("%-10s %5.0f m in %5.1f s  avg %4.1f max %4.1f m/s | airs %2d longest %.2f s high %.1f m | grades bail/sk/cl/pf %s | bails %s | near %d grinds %d | %.1f us/step" % [
			run.id, dist, t, dist / t, vmax, airs, max_air, max_h, grades, bails, misses, grinds, float(usec) / steps])
	return bad
