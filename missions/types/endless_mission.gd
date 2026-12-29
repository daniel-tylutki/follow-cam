class_name EndlessMission
extends Mission
## One Take: a valley without an end and an avalanche that never tires. Only distance counts, but tricks and film cans
## fill the stoke that saves you when the slide gets close.

const PACE := Vector2(15.5, 25.0)      ## the slide's cruising speed at the start and after 9 km
const STAGE := 1500.0                  ## metres per time of day
const LIGHTS := ["golden", "alpenglow", "night", "alpenglow", "golden", "bluebird"]
const STEP := 24.0

var valley := EndlessWorld.new()
var slide := Avalanche.new()
var distance := 0.0
var _from := 0.0
var _km := 0
var _best := 0.0
var _told_best := false
var _path_z := 0.0
var _section := -1
var _light := -1.0
var _close := 0.0


func _build() -> void:
	_from = data.start.z
	_best = float(Save.data.best.get(data.id, 0.0))
	add_child(valley)
	valley.setup(session.world, randi())
	valley.can_taken.connect(_on_can)
	add_child(slide)
	var pts := PackedVector2Array()
	while _path_z < 900.0:
		pts.append(Vector2(valley.lane(_path_z).x, _path_z))
		_path_z += STEP
	slide.setup(session, pts)
	if _best > 400.0:
		var z := _from + _best
		if z < 900.0:
			_best_line()


func _start() -> void:
	slide.release(PACE.x)
	Sound.duck(1.0)
	Sound.play("avalanche", 0.85, 1.0, 0.0)
	session.cam.shake(0.8)
	session.friend.say("take")


func _idle(dt: float) -> void:
	slide.tick(dt)
	valley.tick(session.player.pos_now + Vector3.UP * 0.9, dt)


func _step(dt: float) -> void:
	var p := session.player.pos_now
	distance = maxf(distance, p.z - _from)
	while _path_z < p.z + 900.0:
		slide.extend(Vector2(valley.lane(_path_z).x, _path_z))
		_path_z += STEP
	slide.base = lerpf(PACE.x, PACE.y, smoothstep(0.0, 9000.0, distance))
	var lead := slide.lead()
	if lead <= 0.0:
		sim.bail("avalanche", Vector3(0, 4, 6))
		finish(distance, "The slide got you, and the shot.")
		return
	_close = maxf(_close - dt, 0.0)
	if lead < 16.0 and _close == 0.0:
		_close = 9.0
		session.friend.say("slide")
	_milestones(p.z)
	_daylight()


func _milestones(z: float) -> void:
	var s := valley.section(z)
	if s != _section:
		_section = s
		if distance > 60.0:
			var q: Array = session.world.map.info.sections[s]
			toast.emit(str(q[1]).capitalize(), true)
	if int(distance / 1000.0) > _km:
		_km += 1
		session.friend.tell("%d kilometre%s in one take!" % [_km, "" if _km == 1 else "s"])
		Sound.play("medal", 0.6, 1.0, 0.0)
		session.tracker.score += 500 * _km
	if _best > 400.0 and not _told_best:
		if distance > _best - 500.0 and get_node_or_null("best") == null:
			_best_line()
		if distance > _best:
			_told_best = true
			toast.emit("New personal best!", true)
			Sound.play("gate", 0.9, 1.2, 0.0)
			session.friend.say("take_best")


## Pennants across the valley where the longest take so far ended.
func _best_line() -> void:
	var holder := Node3D.new()
	holder.name = "best"
	add_child(holder)
	var z := _from + _best
	var l := valley.lane(z)
	for i in range(-3, 4):
		var m := put("marker", l.x + i * l.y * 0.3, z)
		m.reparent(holder)


## The light changes as the take goes on: evening, dusk, stars, and round to morning.
func _daylight() -> void:
	var f := distance / STAGE
	var i := int(f)
	var t := smoothstep(0.70, 1.0, f - i)
	if absf(i + t - _light) < 0.006:
		return
	_light = i + t
	session.blend_conditions(LIGHTS[i % LIGHTS.size()], LIGHTS[(i + 1) % LIGHTS.size()], t)
	slide.relight()


func _on_can(total: int) -> void:
	Sound.play("reel", 0.7, 0.94 + 0.02 * (total % 8), 0.0)
	sim.add_stoke(0.07)
	session.tracker.score += 100


func lower_is_better() -> bool:
	return false


func status() -> Dictionary:
	var lead := maxf(slide.lead(), 0.0)
	return {"big": "%s m" % UiKit.number(int(distance)), "line": "Slide %d m behind\nFilm cans %d" % [int(lead), valley.cans], "fraction": clampf(lead / 90.0, 0.0, 1.0), "warn": running and lead < 22.0}


func show_value(v: float) -> String:
	return "%s m" % UiKit.number(int(v))
