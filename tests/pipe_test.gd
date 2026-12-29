extends Node
## Headless: the autopilot works every half pipe from wall to wall, slow and fast, with and without tricks.
## Airs have to come back down inside the pipe, and nobody may bail, not even off the last wall.
## godot --headless --path . res://tests/pipe_test.tscn [-- map=kestrel] [entry=<m/s at the start>] [style=0.8] [board=1] [debug=1]

const RUN_OUT := 44.0
var a := {}


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	var bad := 0
	for id: String in MapList.IDS:
		if a.get("map", id) != id:
			continue
		var map: MapData = await MapData.load_map(id)
		var field := Heightfield.new()
		field.setup(map)
		var ground := Ground.new()
		ground.setup(map, field)
		for f: Dictionary in map.info.features:
			if str(f.t).contains("pipe"):
				bad += _sweep(id, ground, SurfacePatch.from_json(f))
	print("PIPES ", "OK" if bad == 0 else "FAILED (%d problems)" % bad)
	get_tree().quit(1 if bad else 0)


func _sweep(id: String, ground: Ground, p: SurfacePatch) -> int:
	var bad := 0
	var rides := 0
	var airs := 0
	var best := 0.0
	var grades := [0, 0, 0, 0]
	for board: String in [a.board] if a.has("board") else ["0", "1"]:
		for style: String in [a.style] if a.has("style") else ["0", "1"]:
			for entry: String in [a.entry] if a.has("entry") else ["8", "11", "14", "17", "20", "23", "26", "30"]:
				var r := _ride(ground, p, board == "1", float(style), float(entry))
				rides += 1
				airs += r.airs.size()
				best = maxf(best, r.best)
				for i in 4:
					grades[i] += r.grades[i]
				var few: bool = r.airs.size() < (int(p.length / 45.0) + 1 if float(entry) < 15.0 else 1)
				if few or r.outside > 0 or r.bails.size() > 0 or a.has("debug"):
					bad += 1 if few or r.outside > 0 or r.bails.size() > 0 else 0
					print("   %s %s board %s style %s entry %s: %d outside, bails %s, airs %s" % [id, p.type, board, style, entry, r.outside, r.bails, ", ".join(r.airs)])
	print("%-9s %-9s %d rides, %d airs, highest %.1f m above the lip, landings bail/sketchy/clean/perfect %s, problems %d" % [id, p.type, rides, airs, best, grades, bad])
	return bad


func _ride(ground: Ground, p: SurfacePatch, board: bool, style: float, entry: float) -> Dictionary:
	var sim := RiderSim.new()
	sim.setup(ground, board)
	var bot := Bot.new()
	bot.setup(sim, Bot.pipe_path(p), 5 + int(entry))
	bot.pipes = true
	bot.style = style
	bot.index = 1
	var d := Vector3(p.dx, 0, p.dz)
	var across := Vector3(-p.dz, 0, p.dx)
	var from := p.pos + d * 8.0
	sim.spawn(from.x, from.z, atan2(-d.x, -d.z), entry)
	var t := 0.0
	var out := {"airs": PackedStringArray(), "grades": [0, 0, 0, 0], "outside": 0, "bails": [], "best": 0.0}
	while t < 60.0 and (sim.pos - p.pos).dot(d) < p.length + RUN_OUT and absf((sim.pos - p.pos).dot(across)) < 32.0:
		bot.think(Tuning.STEP)
		sim.step(Tuning.STEP)
		t += Tuning.STEP
		for e: Array in sim.events:
			if e[0] == "land" and e[1].air > 0.3:
				var q: Vector3 = e[1].pos - p.pos
				var deck := absf(q.dot(across)) > p.half and q.dot(d) < p.length
				out.outside += 1 if deck else 0
				out.grades[e[1].grade] += 1
				out.best = maxf(out.best, e[1].height - p.rise)
				out.airs.append("%.1f m %.1f s at %.0f%s" % [e[1].height - p.rise, e[1].air, q.dot(d), " OUTSIDE" if deck else ""])
			elif e[0] == "bail":
				out.bails.append("%s at %.0f, %.0f m off the axis" % [e[1].reason, (sim.pos - p.pos).dot(d), (sim.pos - p.pos).dot(across)])
		sim.events.clear()
	return out
