class_name TrickTracker
extends RefCounted
## Watches one rider's simulation events and turns them into named tricks, combos, score and stoke.

signal trick(info: Dictionary)          ## {name, points, grade, big} a trick just counted
signal banked(points: int, tricks: int, mult: int)
signal lost(points: int)
signal gap_cleared(gap: Dictionary)
signal called(text: String)             ## small call-outs such as "Perfect pop"

const LANDING := [0.0, 0.55, 1.0, 1.25] ## by AirMode.Grade

var player: Player
var sim: RiderSim
var combo := Combo.new()
var score := 0
var gaps: Array = []
var best := {"air": 0.0, "combo": 0, "speed": 0.0, "trick": 0, "trick_name": "", "grind": 0.0}
var count := {"tricks": 0, "bails": 0, "perfects": 0, "near": 0}
var live := ""                          ## what the rider is doing right now, for the HUD
var live_points := 0

var _grabs := {}                        ## id -> seconds held this jump
var _slide := {}                        ## current rail: names, switch ups, points
var _spin_on := 0
var _quiet := 0.0                       ## seconds since the last trick


func setup(p: Player, gap_list: Array = []) -> void:
	player = p
	sim = p.sim
	gaps = gap_list
	p.happened.connect(_on_event)


func reset() -> void:
	combo = Combo.new()
	score = 0
	best = {"air": 0.0, "combo": 0, "speed": 0.0, "trick": 0, "trick_name": "", "grind": 0.0}
	count = {"tricks": 0, "bails": 0, "perfects": 0, "near": 0}
	live = ""
	_grabs.clear()
	_slide.clear()


func tick(dt: float) -> void:
	best.speed = maxf(best.speed, sim.speed())
	_quiet += dt
	if _quiet > 9.0:
		_quiet = 0.0
		combo.refresh()
	_live()
	if not combo.active():
		return
	match sim.mode:
		RiderSim.Mode.GROUND:
			if sim.press != 0.0 or sim.power > 0.35:
				combo.hold()
			else:
				combo.timer -= dt * (2.5 if sim.speed() < 3.0 else 1.0)
			if combo.timer <= 0.0:
				close()
		RiderSim.Mode.LIFT:
			close()


## Banks the current line (also called when a run ends).
func close() -> void:
	if not combo.active():
		return
	var n := combo.items.size()
	var m := combo.mult
	var t := combo.bank()
	score += t
	best.combo = maxi(best.combo, t)
	banked.emit(t, n, m)


# --- what is happening right now ---------------------------------------------------------------------------------
func _live() -> void:
	live = ""
	live_points = 0
	match sim.mode:
		RiderSim.Mode.AIR:
			if sim.air_time < 0.25:
				return
			live = TrickNames.aerial(sim.spin, sim.flip, _grab_name(), sim.travel < 0.0, sim.is_board)
			live_points = _air_points(sim.spin, sim.flip, sim.air_time)
			if live == "" and sim.air_time > 0.9:
				live = "%.1f s air" % sim.air_time
		RiderSim.Mode.GRIND:
			live = TrickNames.slide(sim.rail_yaw_to, sim.rail_press, sim.is_board)
			live_points = _rail_points(sim.rail_dist)
		RiderSim.Mode.GROUND:
			if sim.press != 0.0 and sim.press_time > 0.2:
				live = _butter_name(sim.press, sim.press_spin)
				live_points = _butter_points(sim.press_time, sim.press_spin)


func _grab_name() -> String:
	var ids := _grabs.keys()
	var out: PackedStringArray = []
	for id: int in ids:
		if _grabs[id] > 0.18:
			out.append(TrickNames.GRABS[sim.is_board][id])
	if out.size() > 2:
		return "%d-Grab" % out.size()
	return " to ".join(out)


func _air_points(spin: float, flip: float, air: float) -> int:
	var p := TrickNames.spin_points(TrickNames.half_turns(spin)) + TrickNames.flip_points(TrickNames.full_flips(flip))
	for id: int in _grabs:
		if _grabs[id] > 0.18:
			p += int((140.0 + 260.0 * minf(_grabs[id], 1.8)) * TrickNames.GRAB_VALUE[id])
	if TrickNames.half_turns(spin) > 1 and TrickNames.full_flips(flip) > 0:
		p = int(p * 1.25)
	if air > 0.9:
		p += int(90.0 * air * air)
	return p


func _rail_points(dist: float) -> int:
	return 120 + int(dist * 26.0) + _slide.get("extra", 0)


static func _butter_name(press: float, spin: float) -> String:
	var h := TrickNames.half_turns(spin)
	return ("Nose Butter" if press > 0.0 else "Tail Butter") + (" %d" % (h * 180) if h > 0 else "")


static func _butter_points(time: float, spin: float) -> int:
	return int(60.0 + 130.0 * minf(time, 3.0)) + TrickNames.half_turns(spin) * 130


# --- events ----------------------------------------------------------------------------------------------------------
func _on_event(event: String, d: Dictionary) -> void:
	match event:
		"jump":
			_grabs.clear()
			if d.perfect:
				called.emit("PERFECT POP")
				sim.add_stoke(0.03)
			if d.press != 0.0:
				_note("Butter Pop", 80, false)
		"leave":
			_grabs.clear()
		"grab_hold":
			_grabs[d.id] = _grabs.get(d.id, 0.0) + d.dt
		"land":
			_land(d)
		"grind_start":
			_grind_start(d)
		"switch_up":
			_slide["extra"] = _slide.get("extra", 0) + 160
			_slide["ups"] = _slide.get("ups", 0) + 1
		"grind_end":
			_grind_end(d)
		"butter_end":
			if d.time > 0.35 or absf(d.spin) > 2.5:
				_note(_butter_name(d.press, d.spin), int(_butter_points(d.time, d.spin) * [0.4, 0.6, 1.0, 1.15][d.grade]), true, d.grade)
		"slingshot":
			_note("Power Carve" if d.stage == 1 else "Slingshot", 110 * d.stage * d.stage, d.stage == 2)
		"near_miss":
			count.near += 1
			var close := clampf(1.0 - d.gap / 1.25, 0.1, 1.0)
			# the first two of a line raise the multiplier; circling one tree all day does not
			_note("Close Call", int((60.0 + 160.0 * close) * smoothstep(10.0, 26.0, d.speed) + 40.0), close > 0.55 and combo.seen("Close Call") < 2)
			sim.add_stoke(0.02 + 0.05 * close)
		"bail":
			count.bails += 1
			_grabs.clear()
			_slide.clear()
			if combo.active():
				lost.emit(combo.lose())


func _land(d: Dictionary) -> void:
	best.air = maxf(best.air, d.air)
	var grade: int = d.grade
	if grade == AirMode.Grade.BAIL:
		return
	_check_gaps(d)
	var spin: float = d.spin
	if d.from_rail and absf(spin) < 2.0:
		spin = 0.0
	var grab := _grab_name()
	var title := TrickNames.aerial(spin, d.flip, grab, d.takeoff_switch, sim.is_board)
	var p := _air_points(spin, d.flip, d.air)
	_grabs.clear()
	var plain := title == "" or title == "Switch"
	if plain and d.air < 1.15:
		if grade == AirMode.Grade.PERFECT and d.air > 0.45:
			sim.add_stoke(0.03)
		combo.hold()
		return
	if plain:
		title = "Big Air" if d.air < 2.2 else "Huge Air"
	if d.takeoff_switch and not plain:
		p = int(p * 1.2)
	if d.switch and not d.takeoff_switch and not plain:
		p = int(p * 1.08)
	p = int(p * LANDING[grade])
	if grade == AirMode.Grade.PERFECT:
		count.perfects += 1
	_note(title, p, true, grade)
	sim.add_stoke(clampf(p / 5200.0, 0.02, 0.45) + (0.05 if grade == AirMode.Grade.PERFECT else 0.0))


func _grind_start(d: Dictionary) -> void:
	var h := TrickNames.half_turns(d.spin)
	var f := TrickNames.full_flips(d.flip)
	_slide = {"extra": 0, "ups": 0, "on": ""}
	var grab := _grab_name()
	if h > 0 or f > 0 or grab != "":
		_slide.on = TrickNames.aerial(d.spin, d.flip, grab, false, sim.is_board) + " On "
		_slide.extra = _air_points(d.spin, d.flip, d.air)
	_grabs.clear()
	if d.air > 0.3:
		_check_gaps({"from": sim.takeoff_pos, "pos": sim.pos})
	combo.hold()


func _grind_end(d: Dictionary) -> void:
	best.grind = maxf(best.grind, d.dist)
	if d.why == "fall":
		_slide.clear()
		combo.hold()
		return
	if d.dist < 2.0:
		return
	var label: String = RailPath.LABELS.get(d.rail.type, "")
	var title: String = _slide.get("on", "") + TrickNames.slide(d.yaw, sim.rail_press, sim.is_board)
	if _slide.get("ups", 0) > 0:
		title += " +%d" % _slide.ups
	if d.rail.type in ["trestle", "handrail", "wreck", "bus"]:
		title = label + " " + title
	var p := _rail_points(d.dist)
	_note(title, p, true)
	sim.add_stoke(clampf(p / 4200.0, 0.02, 0.35))
	_slide.clear()


func _note(title: String, p: int, counts := true, grade := 2) -> void:
	_quiet = 0.0
	var worth := combo.add(title, p, grade, counts)
	count.tricks += 1
	if worth > best.trick:
		best.trick = worth
		best.trick_name = title
	trick.emit({"name": title, "points": worth, "grade": grade, "mult": combo.mult, "counts": counts})


func _check_gaps(d: Dictionary) -> void:
	for g: Dictionary in gaps:
		var a := Vector2(g.a[0], g.a[1])
		var b := Vector2(g.b[0], g.b[1])
		if Vector2(d.from.x, d.from.z).distance_to(a) < g.ra and Vector2(d.pos.x, d.pos.z).distance_to(b) < g.rb:
			_note(g.name.capitalize(), g.pts, true, 3)
			gap_cleared.emit(g)
