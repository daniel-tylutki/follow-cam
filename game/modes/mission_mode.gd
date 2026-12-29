class_name MissionMode
extends GameMode
## Runs one shot: into position, three-two-one, ride, result.

const COUNT := 0.62
var data: Dictionary
var attempt := 1
var mission: Mission
var _t := 0.0
var _count := 3
var _live := false
var _over := 0.0
var _result := {}


func begin() -> void:
	hud.show_ride(true)
	hud.combo.reset()
	hud.titles.reset()
	hud.titles.prompt = ""
	hud.coach.visible = false
	hud.zone_titles = false
	hud.combo.show_score = data.type == "score"
	session.allow_interact = false
	session.beacons.visible = false
	session.tracker.reset()
	session.player.control = false
	var s: Dictionary = data.start
	session.place(s.x, s.z, s.yaw)
	mission = Mission.make(data.type)
	session.add_child(mission)
	mission.setup(session, data, attempt)
	mission.ended.connect(_on_ended)
	mission.toast.connect(func(t: String, good: bool) -> void: hud.titles.call_out(t, good))
	hud.objective.mission = mission
	if attempt == 1:
		hud.titles.title(str(data.name).to_upper(), data.brief, 2.2)
	Sound.music("send_it")


func finish() -> void:
	if mission:
		mission.queue_free()
	hud.objective.mission = null
	hud.coach.visible = true
	hud.zone_titles = true
	hud.combo.show_score = true
	session.allow_interact = true
	session.beacons.visible = true
	session.player.control = true
	session.player.braking_in = false


func title() -> String:
	return "%s   take %d" % [data.name, attempt]


func tick(dt: float) -> void:
	mission.tick(dt)
	if not _live and _result.is_empty():
		_t += dt
		var lead := 0.5 if attempt > 1 else 1.2
		if _t > lead and _count > 0:
			_t = lead - COUNT
			hud.titles.splash(str(_count))
			Sound.play("beep", 0.6, 1.0, 0.0)
			_count -= 1
			_t += 0.0001
		elif _t > lead and _count == 0:
			_go()
	elif not _result.is_empty():
		_over += dt / maxf(Engine.time_scale, 0.1)
		if _over > (1.5 if _result.ok else 1.1):
			var r := _result
			_over = -1000.0
			main.show_result(r)


func _go() -> void:
	_live = true
	hud.titles.splash("GO", UiKit.AMBER)
	Sound.play("go", 0.8, 1.0, 0.0)
	var p := session.player
	p.control = true
	p.sim.still = false
	p.sim.vel = p.sim.heading() * 5.0
	mission.begin()


func reset_pressed() -> void:
	if _result.is_empty():
		main.restart()


func _on_interact(kind: String, _what: Variant) -> void:
	if kind == "out" and _live and _result.is_empty():
		rescue("Out of bounds")


func _on_ended(r: Dictionary) -> void:
	_result = r
	session.player.control = false
	session.player.braking_in = true
	session.tracker.close()
	session.juice.slow(0.35, 0.35, 0.5)
	r.name = data.name
	r.shown = mission.show_value(r.value) if r.ok else ""
	r.headline = r.text if not r.ok else ""
	if not r.ok:
		r.text = "Your friend is already hiking back up." if attempt % 2 == 1 else "The light is still good. One more."
	var old = Save.data.best.get(data.id)
	r.best = mission.show_value(float(old)) if old != null else ""
	r.record = r.ok and r.medal > 0 and Save.record_mission(data.id, r.medal, r.value, r.lower)
	r.next = _next_shot()
	if r.ok and r.medal > 0:
		hud.titles.splash(["", "BRONZE", "SILVER", "GOLD"][r.medal], UiKit.MEDALS[r.medal])
		Sound.play("medal", 0.9, 1.0, 0.0)
		session.friend.tell(["", "We got something usable!", "That's a good one!", "PERFECT. That's the take."][r.medal])
	else:
		Sound.play("fail", 0.8, 1.0, 0.0)
	Sound.duck(0.7)


## The next shot on this mountain that has no gold yet.
func _next_shot() -> Variant:
	var list: Array = session.world.map.info.missions
	var at := 0
	for i in list.size():
		if list[i].id == data.id:
			at = i
	for k in range(1, list.size()):
		var m: Dictionary = list[(at + k) % list.size()]
		if Save.medal(m.id) < 3:
			return [session.map_id, m]
	return null
