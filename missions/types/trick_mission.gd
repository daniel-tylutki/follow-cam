class_name TrickMission
extends Mission
## A named stunt, or a list of clips to collect. The fewer takes it needs, the better the medal.
##
## data.tasks      [{do, ...}], see describe() for every kind
## data.spot       where the stunt is; pennants show the line into it
## data.forgiving  bails do not end the take (for clip lists in any order)

var _done: Array[bool] = []
var _best: Array[float] = []            ## how close each task has come, shown next to it
var _gaps := 0
var _grab := 0.0
var _stall := 0.0
var _spot := Vector3.INF
var _forgiving := false


func _build() -> void:
	_forgiving = data.get("forgiving", false)
	for t in data.tasks:
		_done.append(false)
		_best.append(0.0)
	if data.has("spot"):
		# pennants on both sides show the line into the stunt
		var q: Dictionary = data.spot
		var d := Vector2(q.dx, q.dz).normalized()
		var r := Vector2(-d.y, d.x)
		_spot = Vector3(q.x, session.world.ground.height(q.x, q.z) + 1.5, q.z)
		for back: float in [0.0, 16.0, 32.0]:
			for s: float in [-1.0, 1.0]:
				var p := Vector2(q.x, q.z) - d * back + r * s * (4.6 + back * 0.03)
				put("marker", p.x, p.y, d)


func _start() -> void:
	session.tracker.reset()


func _step(dt: float) -> void:
	_try("combo", session.tracker.combo.mult)
	var p := session.player.pos_now
	# past the stunt and out of speed counts as done too
	_stall = _stall + dt if sim.speed() < 2.0 and sim.mode != RiderSim.Mode.BAIL and _spot != Vector3.INF and p.z > _spot.z else 0.0
	if running and (p.z > goal_z or _stall > 2.5):
		fail("Not all of it" if true in _done else "That wasn't it")


func _on_event(event: String, d: Dictionary) -> void:
	if not running:
		return
	match event:
		"jump", "leave", "rail_exit":
			_grab = 0.0
		"grab_hold":
			_grab += d.dt
		"land":
			if d.grade > AirMode.Grade.BAIL:
				_try("drop", d.drop)
				_try("spin", TrickNames.half_turns(d.spin) * 180.0)
				_try("flip", TrickNames.full_flips(d.flip))
				_try("grab", _grab)
				if d.switch and d.air > 0.3:
					_try("switch", 1.0)
				for i in data.tasks.size():
					if data.tasks[i].do == "land" and d.grade >= data.tasks[i].grade and (i == 0 or _done[i - 1]):
						_tick_off(i)
			_grab = 0.0
		"grind_end":
			_try("grind", d.dist)
		"butter_end":
			_try("butter", d.time)
		"bail":
			if not _forgiving:
				fail("Cut! Go again")


func _on_gap(_gap: Dictionary) -> void:
	_gaps += 1
	_try("gap", _gaps)


## Offers a result to every open task of a kind.
func _try(what: String, value: float) -> void:
	for i in data.tasks.size():
		if data.tasks[i].do == what and not _done[i]:
			_best[i] = maxf(_best[i], value)
			if value >= _wanted(data.tasks[i]) - 0.01:
				_tick_off(i)


static func _wanted(t: Dictionary) -> float:
	return t.get("min", t.get("count", 1.0))


func _tick_off(i: int) -> void:
	if _done[i] or not running:
		return
	_done[i] = true
	var n := _done.count(true)
	Sound.play("gate", 0.9, 1.0 + 0.09 * n, 0.0)
	if n == _done.size():
		finish(attempt, "Got it in %d take%s" % [attempt, "" if attempt == 1 else "s"])
	elif _forgiving:
		toast.emit("CLIP %d / %d" % [n, _done.size()], true)


func target() -> Vector3:
	if _spot == Vector3.INF or session.player.pos_now.z > _spot.z - 3.0:
		return Vector3.INF
	return _spot


static func describe(t: Dictionary) -> String:
	match t.do:
		"drop":
			return "Drop at least %d m" % t.min
		"land":
			return "Land it clean"
		"grind":
			return "Grind %d m in one go" % t.min
		"gap":
			return "Jump %s" % t.name if t.has("name") else "Clear %d gaps" % t.count
		"spin":
			return "Spin %s%d" % ["a " if t.min == 360 else "", t.min]
		"flip":
			return "Land a %sflip" % TrickNames.TIMES[int(t.min)].to_lower()
		"grab":
			return "Hold a grab"
		"butter":
			return "Butter on the snow"
		"combo":
			return "Build a ×%d combo" % t.min
		"switch":
			return "Land backwards"
	return ""


## What the best try so far was, when that says something.
func _progress(i: int) -> String:
	if _done[i] or _best[i] <= 0.0:
		return ""
	match data.tasks[i].do:
		"gap":
			return "   %d / %d" % [_best[i], data.tasks[i].count]
		"grind", "drop":
			return "   best %d m" % _best[i]
		"spin":
			return "   best %d" % _best[i]
		"combo":
			return "   ×%d" % _best[i]
	return ""


func status() -> Dictionary:
	var lines: PackedStringArray = []
	for i in data.tasks.size():
		lines.append(("✓ " if _done[i] else "• ") + describe(data.tasks[i]) + _progress(i))
	return {"big": "Take %d" % attempt, "line": "\n".join(lines), "fraction": -1.0}


func show_value(v: float) -> String:
	return "%d take%s" % [int(v), "" if int(v) == 1 else "s"]
