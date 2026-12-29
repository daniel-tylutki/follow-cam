extends Node
## Developer tool: drives the real game (game/main.tscn) from a tiny script and saves screenshots.
## args: name= out= do="ready;shot title;free kestrel golden;bot main 10;wait 3;shot;press map;wait 0.5;shot map"
## Run with --fixed-fps 60 so time runs as fast as the machine allows.
##
## commands: ready | wait <s> | shot [label] | press <action> | hold <action> <s> | menu <name> | back | free <map> <cond> | mission <id> |
##           onetake | bot <run> [index] [style] | bot path|gates|line | bot to x,z|x,z|... | bot off | place <x> <z> <yaw deg> [speed] | crash | cond <id> | view | hud 0/1 | card <map> <x> <y> <width> | medal <id> <n> |
##           gear <key> <value> | set <setting> <value> | finish <ok 0/1> <value> | tips off | state

var main: Main
var opts := {"name": "play", "out": "user://", "do": "ready;shot"}
var _shots := 0
var _worst := 0.0
var _t0 := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			opts[kv[0]] = kv[1]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Save.enabled = false
	Save.data = Save.FRESH.duplicate(true)
	Save.data.settings.quality = 2
	_t0 = Time.get_ticks_msec()
	main = load("res://game/main.tscn").instantiate()
	main.focus_pause = false
	add_child(main)
	for line: String in str(opts.do).split(";", false):
		await _run(line.strip_edges().split(" ", false))
	print("play: %d shots, %.1f s, state %d" % [_shots, (Time.get_ticks_msec() - _t0) / 1000.0, main.state])
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run(c: PackedStringArray) -> void:
	if c.is_empty():
		return
	match c[0]:
		"ready":
			while main.state == Main.State.LOADING:
				await get_tree().process_frame
			await _frames(40)
		"wait":
			RenderingServer.render_loop_enabled = false
			await _frames(int(float(c[1]) * 60.0))
			RenderingServer.render_loop_enabled = true
		"shot":
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var label: String = c[1] if c.size() > 1 else "%02d" % _shots
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [opts.out, opts.name, label])
			_shots += 1
		"press":
			_action(c[1], true)
			await _frames(2)
			_action(c[1], false)
			await _frames(1)
		"hold":
			_action(c[1], true)
			await _run(["wait", c[2]])
			_action(c[1], false)
		"menu":
			main.go(c[1])
			await _frames(3)
		"back":
			main.back()
			await _frames(3)
		"free":
			main.start_free_ride(c[1], c[2] if c.size() > 2 else "")
			await _run(["ready"])
		"mission":
			var m := MapList.mission(c[1])
			main.start_mission(m[0], m[1])
			await _run(["ready"])
		"onetake":
			main.start_one_take()
			await _run(["ready"])
		"bot":
			_bot(c)
		"place":
			main.session.place(float(c[1]), float(c[2]), deg_to_rad(float(c[3])), float(c[4]) if c.size() > 4 else 0.0)
		"crash":
			main.session.player.sim.bail("landing", Vector3(0, 3, 0))
		"cond":
			main.session.set_conditions(c[1])
		"card":
			# card <map> <centre x> <centre y> <width>: a crop of the frame (fractions) becomes that map's postcard
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var w := int(img.get_width() * float(c[4]))
			var h := int(w * 384.0 / 488.0)
			var at := Vector2i(int(img.get_width() * float(c[2])) - w / 2, int(img.get_height() * float(c[3])) - h / 2)
			var cut := img.get_region(Rect2i(at.clamp(Vector2i.ZERO, img.get_size() - Vector2i(w, h)), Vector2i(w, h)))
			cut.resize(488, 384, Image.INTERPOLATE_LANCZOS)
			cut.save_webp("res://ui/cards/%s.webp" % c[1], true, 0.9)
		"hud":
			main.hud.visible = c[1] == "1"
		"view":
			main.session.cam.next_view()
		"medal":
			Save.data.medals[c[1]] = int(c[2])
		"gear":
			Save.data.gear[c[1]] = str_to_var(c[2])
			main.session.apply_gear()
		"set":
			Save.data.settings[c[1]] = str_to_var(c[2])
			main.session.apply_settings()
			Sound.apply_volumes()
		"finish":
			var mm := (main.mode as MissionMode).mission
			if c[1] == "1":
				mm.finish(float(c[2]), "Nice")
			else:
				mm.fail("Cut!")
			await _frames(100)
		"perf":
			# perf <seconds>: real rendering on, prints the average cost of each system
			Perf.on = true
			Perf.hitches.clear()
			var all := {}
			var got := 0
			var left := int(float(c[1]) * 60.0)
			while left > 0:
				await get_tree().process_frame
				left -= 1
				if not Perf.report.is_empty():
					got += 1
					for id: String in Perf.report.parts:
						all[id] = all.get(id, 0.0) + Perf.report.parts[id]
					all["draws"] = all.get("draws", 0.0) + Perf.report.draws
					all["tris"] = all.get("tris", 0.0) + Perf.report.tris
					Perf.report = {}
			var out: PackedStringArray = []
			for id: String in all:
				out.append("%s %.2f" % [id.strip_edges(), all[id] / maxf(got, 1.0)])
			print("play: perf ms per frame: ", ", ".join(out))
		"tips":
			Save.data.tips = Coach.TIPS.keys()
		"state":
			var s := main.session.player.sim
			print("state: main %d mode %s pos %s speed %.1f score %d status %s" % [main.state, main.mode_title(), s.pos, s.speed(), main.session.tracker.score,
					(main.mode as MissionMode).mission.status() if main.mode is MissionMode else {}])
		_:
			push_error("unknown command " + c[0])


func _action(id: String, down: bool) -> void:
	var e := InputEventAction.new()
	e.action = id
	e.pressed = down
	Input.parse_input_event(e)


func _bot(c: PackedStringArray) -> void:
	var p := main.session.player
	if c[1] == "off":
		p.bot = null
		return
	var pts: Array = []
	if c[1] == "path":
		pts = (main.mode as MissionMode).data.path
	elif c[1] == "line":
		var valley := ((main.mode as OneTakeMode).mission as EndlessMission).valley
		var z := p.pos_now.z
		while z < p.pos_now.z + 12000.0:
			pts.append([valley.line(z), z])
			z += 10.0
		c = PackedStringArray(["bot", "line"])
	elif c[1] == "to":
		pts = [[p.pos_now.x, p.pos_now.z]]
		for q: String in c[2].split("|"):
			var v := q.split(",")
			pts.append([float(v[0]), float(v[1])])
		c = PackedStringArray(["bot", "to"])
	elif c[1] == "gates":
		for g: Array in (main.mode as MissionMode).data.gates:
			pts.append([g[0], g[1]])
	else:
		for r: Dictionary in main.session.world.map.info.runs:
			if r.id == c[1]:
				pts = r.pts
	var b := Bot.new()
	b.setup(p.sim, pts)
	b.style = float(c[3]) if c.size() > 3 else 1.0
	b.target_speed = float(opts.get("speed", "27"))
	b.rails = float(opts.get("rails", "0"))
	if c.size() > 2:
		var i := int(c[2])
		b.index = i
		var d := Vector2(pts[i + 1][0] - pts[i][0], pts[i + 1][1] - pts[i][1])
		main.session.place(pts[i][0], pts[i][1], atan2(-d.x, -d.y), 12.0)
	p.bot = b
