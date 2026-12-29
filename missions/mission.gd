class_name Mission
extends Node3D
## Base of every "shot" on the shot list. A type overrides the hooks it needs; the mission mode runs it.

signal ended(result: Dictionary)      ## {ok, medal, value, text, lower}
signal toast(text: String, good: bool)

var data: Dictionary
var session: Session
var sim: RiderSim
var time := 0.0
var running := false
var attempt := 1
var goal_z := INF


static func make(kind: String) -> Mission:
	match kind:
		"race":
			return RaceMission.new()
		"score":
			return ScoreMission.new()
		"trick":
			return TrickMission.new()
		"collect":
			return CollectMission.new()
		"grind":
			return GrindMission.new()
		"follow":
			return FollowMission.new()
		"avalanche":
			return AvalancheMission.new()
		"endless":
			return EndlessMission.new()
	return DescentMission.new()


func setup(s: Session, d: Dictionary, attempt_no: int) -> void:
	session = s
	sim = s.player.sim
	data = d
	attempt = attempt_no
	name = "Mission"
	if d.has("goal"):
		goal_z = d.goal.z
	_build()


## Called at "go".
func begin() -> void:
	running = true
	session.player.happened.connect(_on_event)
	session.tracker.trick.connect(_on_trick)
	session.tracker.gap_cleared.connect(_on_gap)
	_start()


func tick(dt: float) -> void:
	_idle(dt)
	if not running:
		return
	time += dt
	_step(dt)
	if running and data.has("time") and time >= float(data.time):
		_time_up()


func finish(value: float, text: String) -> void:
	_end(true, value, text)


func fail(text: String) -> void:
	_end(false, 0.0, text)


func _end(ok: bool, value: float, text: String) -> void:
	if not running:
		return
	running = false
	ended.emit({"ok": ok, "medal": medal_for(value) if ok else 0, "value": value, "text": text, "lower": lower_is_better()})


func medal_for(value: float) -> int:
	for i in 3:
		var t: float = data.medals[i]
		if value <= t if lower_is_better() else value >= t:
			return 3 - i
	return 0


# --- hooks ----------------------------------------------------------------------------------------------------
func _build() -> void:
	pass

func _start() -> void:
	pass

func _idle(_dt: float) -> void:
	pass

func _step(_dt: float) -> void:
	pass

func _time_up() -> void:
	fail("Out of time")

func _on_event(_event: String, _d: Dictionary) -> void:
	pass

func _on_trick(_info: Dictionary) -> void:
	pass

func _on_gap(_gap: Dictionary) -> void:
	pass

func lower_is_better() -> bool:
	return true

## What the HUD shows: big (headline), line (detail), fraction (0..1 bar or -1).
func status() -> Dictionary:
	return {"big": UiKit.clock(time), "line": "", "fraction": -1.0}

## World position the HUD should point at, or Vector3.INF.
func target() -> Vector3:
	return Vector3.INF

## How a value reads on the result card.
func show_value(v: float) -> String:
	return UiKit.clock(v)


# --- helpers ----------------------------------------------------------------------------------------------------
func put(model: String, x: float, z: float, dir := Vector2(0, 1), up := 0.0, shadows := true) -> Node3D:
	var m := Assets.instance(model, shadows)
	m.position = Vector3(x, session.world.ground.height(x, z) + up, z)
	m.rotation.y = atan2(-dir.x, -dir.y)
	add_child(m)
	return m


func finish_line(x: float, z: float, dir: Vector2) -> void:
	put("finish_arch", x, z, dir)


## The run whose centre line passes closest to a point: [run, index].
func run_near(x: float, z: float) -> Array:
	var best := [null, 0]
	var d := INF
	for r: Dictionary in session.world.map.info.runs:
		for i in r.pts.size():
			var q := Vector2(r.pts[i][0] - x, r.pts[i][1] - z).length_squared()
			if q < d:
				d = q
				best = [r, i]
	return best
