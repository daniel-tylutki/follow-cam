extends Node
## Headless: the autopilot plays every mission of a map through the real game flow (countdown, mission, result screen).
## godot --headless --fixed-fps 60 --path . res://tests/mission_test.tscn -- map=kestrel [only=k_warmup,k_slalom | part=2/5] [style=0.5] [speed=27]
## Fails when a mission never ends or the flow gets stuck. Results help to set medal times: the bot is a decent, careful rider.

const LIMIT := 260.0
var main: Main
var a := {"map": "kestrel", "only": "", "style": "0.4", "speed": "27", "seed": "5"}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	Save.enabled = false
	Save.data = Save.FRESH.duplicate(true)
	Save.data.last_map = a.map
	Save.data.settings.captions = false
	main = load("res://game/main.tscn").instantiate()
	main.focus_pause = false
	add_child(main)
	while main.state == Main.State.LOADING:
		await get_tree().process_frame
	var bad := 0
	var part: PackedStringArray = str(a.get("part", "1/1")).split("/")         # 2/5: the 2nd, 7th, 12th... mission
	var all: Array = MapList.get_map(a.map).missions
	for i in all.size():
		if i % int(part[1]) == int(part[0]) - 1 and (a.only == "" or all[i].id in str(a.only).split(",")):
			bad += await _play(all[i])
	print("MISSIONS ", "OK" if bad == 0 else "FAILED (%d)" % bad)
	get_tree().quit(1 if bad else 0)


func _play(m: Dictionary) -> int:
	main.start_mission(a.map, m)
	await get_tree().process_frame
	var mode := main.mode as MissionMode
	var got := [{}]
	mode.mission.ended.connect(func(r: Dictionary) -> void: got[0] = r)
	var t := 0.0
	while not mode._live and t < 8.0:
		t += 1.0 / 60.0
		await get_tree().process_frame
	if not mode._live:
		print("%-12s STUCK in countdown" % m.id)
		return 1
	var bot := Bot.new()
	bot.setup(main.session.player.sim, _path(m, mode.mission), int(a.seed))
	var clips: PackedStringArray = []
	main.session.tracker.trick.connect(func(i: Dictionary) -> void: clips.append("%s %d" % [i.name, i.points]))
	if a.has("lands"):
		main.session.player.happened.connect(func(e: String, d: Dictionary) -> void:
			if e == "land" and d.air > 0.3:
				print("   land %.1f s  (%.0f, %.0f) to (%.0f, %.0f)  high %.1f drop %.1f grade %d speed %.0f" % [d.air, d.from.x, d.from.z, d.pos.x, d.pos.z, d.height, d.drop, d.grade, d.speed])
			elif e in ["jump", "leave"]:
				print("   land-off ", e, " v ", main.session.player.sim.vel.snappedf(0.1), " at ", main.session.player.sim.pos.snappedf(0.1), " up ", main.session.player.sim.up.snappedf(0.01), " ", d)
			elif e in ["bail", "grind_end"]:
				print("   ", e, " ", d.get("reason", ""), d.get("dist", 0.0), " at ", main.session.player.sim.pos))
	var tasks: Array = m.get("tasks", []).map(func(q: Dictionary) -> String: return q.do)
	bot.style = float(a.style) if m.type in ["score", "trick"] else 0.0
	if "spin" in tasks or "flip" in tasks or "grab" in tasks:
		bot.style = 1.0
	bot.butter = "butter" in tasks
	bot.pipes = true
	bot.target_speed = float(a.speed) if m.type != "follow" else 60.0
	bot.rails = 1.0 if m.type in ["grind", "score"] or "grind" in tasks else 0.0
	main.session.player.bot = bot
	t = 0.0
	var bails := 0
	var was_bail := false
	var lowest := INF
	while got[0].is_empty() and t < LIMIT:
		t += 1.0 / 60.0
		var s := main.session.player.sim
		if m.type == "follow":
			var gap := (mode.mission as FollowMission).distance()
			bot.target_speed = clampf((mode.mission as FollowMission).pro.player.sim.speed() + (gap - 13.0) * 0.4, 6.0, 30.0)
		if m.type == "avalanche" and t > 3.0:
			lowest = minf(lowest, (mode.mission as AvalancheMission).slide.lead())
		var now := s.mode == RiderSim.Mode.BAIL
		if now and not was_bail:
			bails += 1
		was_bail = now
		await get_tree().process_frame
	main.session.player.bot = null
	if got[0].is_empty():
		var s := main.session.player.sim
		print("%-12s NEVER ENDED  pos %s speed %.1f status %s" % [m.id, s.pos, s.speed(), mode.mission.status()])
		return 1
	var r: Dictionary = got[0]
	if a.has("verbose"):
		print("  last status ", mode.mission.status(), " at ", main.session.player.sim.pos, "  clips: ", ", ".join(clips), "  best line ", main.session.tracker.best.combo)
	print("%-12s %-9s medal %d  value %-9s in %5.1f s  bails %d  medals %s  %s%s" % [m.id, m.type, r.medal, str(snappedf(r.value, 0.1)), t, bails, m.medals, r.text,
			"  (closest %d m)" % int(lowest) if lowest < INF else ""])
	t = 0.0
	while main.state != Main.State.RESULT and t < 6.0:
		t += 1.0 / 60.0
		await get_tree().process_frame
	if main.state != Main.State.RESULT:
		print("%-12s NO RESULT SCREEN" % m.id)
		return 1
	return 0


func _path(m: Dictionary, mission: Mission) -> Array:
	var from := Vector2(m.start.x, m.start.z)
	var pts: Array = [[from.x, from.y]]
	match m.type:
		"race":
			for g: Array in m.gates:
				pts.append([g[0], g[1]])
			return pts
		"follow", "avalanche":
			return m.path
		"trick" when m.has("spot"):
			var d := Vector2(m.spot.dx, m.spot.dz).normalized()
			if m.tasks[0].do == "gap":
				var gaps: Array = main.session.world.map.info.gaps.filter(func(g: Dictionary) -> bool:
					return g.a[1] > from.y and g.b[1] < m.goal.z and absf(g.a[0] - m.spot.x) < 70.0)
				gaps.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.a[1] < q.a[1])
				for r: Dictionary in main.session.world.map.info.runs:
					if r.id == m.start.get("run", ""):
						pts.append_array((r.pts as Array).filter(func(q: Array) -> bool: return q[1] > from.y + 6.0 and q[1] < gaps[0].a[1] - 38.0))
				for g: Dictionary in gaps:
					var way := Vector2(g.b[0] - g.a[0], g.b[1] - g.a[1]).normalized()
					if g.a[1] - way.y * 30.0 > pts[-1][1] + 6.0:
						pts.append([g.a[0] - way.x * 30.0, g.a[1] - way.y * 30.0])
					pts.append(g.a)
				pts.append([gaps[-1].b[0], gaps[-1].b[1]])
				pts.append([gaps[-1].b[0], m.goal.z + 40.0])
				return pts
			for k: float in [-40.0, -20.0, 0.0, 40.0, 90.0, 160.0]:
				pts.append([m.spot.x + d.x * k, m.spot.z + d.y * k])
			pts = pts.filter(func(q: Array) -> bool: return q == pts[0] or q[1] > from.y + 12.0)
			return pts
		"grind":
			var logs: Array = main.session.world.map.info.rails.filter(func(r: Dictionary) -> bool: return r.p[0][2] > from.y and r.p[-1][2] < m.goal.z and absf(r.p[0][0] - from.x) < 260.0)
			logs.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.p[0][2] < q.p[0][2])
			for r: Dictionary in logs:
				if r.p[0][2] > pts[-1][1] + 8.0:
					pts.append([r.p[0][0], r.p[0][2]])
					pts.append([r.p[-1][0], r.p[-1][2]])
	# pipes: from wall to wall down the longest one, and out at the end
	if m.type == "score" and not m.start.has("run"):
		var pipe: SurfacePatch = null
		for f: Dictionary in main.session.world.map.info.features:
			if str(f.t).contains("pipe") and f.z > from.y and f.z < m.goal.z:
				var u := SurfacePatch.from_json(f)
				if pipe == null or u.length > pipe.length:
					pipe = u
		pts.append_array(Bot.pipe_path(pipe))
	if pts.size() == 1:
		var on: Array = []
		for r: Dictionary in main.session.world.map.info.runs:
			if r.id == m.start.get("run", ""):
				on = r.pts
		pts.append_array(on.filter(func(q: Array) -> bool: return q[1] > from.y + 6.0))
	return pts
