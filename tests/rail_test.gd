extends Node
## Headless: rides at every rail, box and log, slow and fast, and measures the grind: rolling up and with a pop at the lip,
## both also 1.2 m beside the middle, and with an early pop from the snow 12 m before it.
## The way onto a rail must never cost speed, and whoever comes in straight has to get at least half of it.
## godot --headless --path . res://tests/rail_test.tscn [-- map=kestrel] [debug=1]

const SPEEDS := [12.0, 16.0, 20.0, 24.0, 28.0]
const RUN_UP := 24.0
const WAYS := ["roll", "pop", "roll beside", "pop beside", "early"]
const BESIDE := 1.2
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
		bad += _map(id, map, ground)
	print("RAILS ", "OK" if bad == 0 else "FAILED (%d problems)" % bad)
	get_tree().quit(1 if bad else 0)


func _map(id: String, map: MapData, ground: Ground) -> int:
	var bad := 0
	var hits := {}                      # "type way" -> shares of the rail used, for one speed after the other
	for q: Dictionary in map.info.rails:
		var from := Vector3(q.p[0][0], q.p[0][1], q.p[0][2])
		var to := Vector3(q.p[-1][0], q.p[-1][1], q.p[-1][2])
		for way: String in WAYS:
			for v: float in SPEEDS:
				var r := _ride(ground, from, to, v, way)
				var key := "%-13s %-11s" % [q.t, way]
				if not hits.has(key):
					hits[key] = []
				hits[key].append(r.share)
				if r.lost > 6.0:
					bad += 1
					print("   %s %s at (%.0f, %.0f), %s at %.0f m/s: lost %.0f m/s on the way" % [id, q.t, from.x, from.z, way, v, r.lost])
				elif a.has("debug"):
					print("   %s %s at (%.0f, %.0f), %s at %.0f m/s: %d%%" % [id, q.t, from.x, from.z, way, v, r.share * 100])
	for key: String in hits:
		var line := ""
		var usual := 0.0                # average up to 24 m/s
		for i in SPEEDS.size():
			var sum := 0.0
			for k in range(i, hits[key].size(), SPEEDS.size()):
				sum += hits[key][k]
			line += "  %3d%%" % (sum / (hits[key].size() / SPEEDS.size()) * 100)
			usual += sum / hits[key].size() * SPEEDS.size() / (SPEEDS.size() - 1) if i < SPEEDS.size() - 1 else 0.0
		print("%-10s %s x%-2d share of the rail used at %s m/s: %s" % [id, key, hits[key].size() / SPEEDS.size(), "/".join(SPEEDS.map(func(v: float) -> String: return "%d" % v)), line])
		if usual < 0.5 and not key.contains("early") and not key.contains("roll beside"):
			bad += 1
			print("   that is too little")
	return bad


func _ride(ground: Ground, from: Vector3, to: Vector3, v: float, how: String) -> Dictionary:
	var sim := RiderSim.new()
	sim.setup(ground)
	var way := Vector3(to.x - from.x, 0, to.z - from.z)
	var long := way.length()
	way /= long
	var side := Vector3(-way.z, 0, way.x)
	var lane := BESIDE if how.contains("beside") else 0.0
	var at := from - way * RUN_UP + side * lane
	sim.spawn(at.x, at.z, atan2(-way.x, -way.z), v)
	var slid := 0.0
	var fastest := v
	var lost := 0.0
	var t := 0.0
	while t < 8.0 and (sim.pos - from).dot(way) < long + 6.0 and sim.mode != RiderSim.Mode.BAIL:
		var u := (sim.pos - from).dot(way)
		sim.input.clear()
		if sim.mode == RiderSim.Mode.GROUND:
			var off := (sim.pos - from).dot(side) - lane
			sim.input.steer = clampf(-off * 0.5 - sim.vel.dot(side) * 0.35, -1.0, 1.0)
			var lip := INF if how.begins_with("roll") else 12.0 if how == "early" else 0.9
			sim.input.jump = u < -lip and u > -lip - v * 0.45
		elif sim.mode == RiderSim.Mode.GRIND:
			sim.input.steer = clampf(-sim.balance * 3.0 - sim.balance_v * 1.6, -1.0, 1.0)
		sim.step(Tuning.STEP)
		t += Tuning.STEP
		for e: Array in sim.events:
			if e[0] == "grind_end":
				slid += e[1].dist
		sim.events.clear()
		fastest = maxf(fastest, sim.speed())
		if sim.mode == RiderSim.Mode.AIR and u > -6.0 and u < long:
			lost = maxf(lost, fastest - sim.speed())
	if sim.mode == RiderSim.Mode.GRIND:
		slid += sim.rail_dist
	return {"share": clampf(slid / from.distance_to(to), 0.0, 1.0), "lost": lost}
