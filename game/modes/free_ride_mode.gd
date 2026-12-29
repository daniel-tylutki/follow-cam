class_name FreeRideMode
extends GameMode
## The open mountain: no clock, no goal. Shots start at the glowing diamonds, lifts go up, the map goes anywhere.

var start := {}                      ## optional {x, z, yaw} to resume from
var _dist_from := Vector3.ZERO
var _speeding := false


func begin() -> void:
	hud.show_ride(true)
	hud.objective.mission = null
	hud.objective.mode_big = ""
	hud.objective.mode_line = ""
	hud.titles.reset()
	session.zones.forget()
	session.tracker.reset()
	session.player.control = true
	if start.is_empty():
		session.spawn_at(session.world.map.info.spawns[0].id)
		session.friend.say("start")
	else:
		session.place(start.x, start.z, start.yaw, start.get("speed", 0.0))
	session.tracker.banked.connect(_on_bank)
	session.player.happened.connect(_on_event)


func finish() -> void:
	session.tracker.close()
	session.tracker.banked.disconnect(_on_bank)
	session.player.happened.disconnect(_on_event)


func title() -> String:
	return "%s   %s" % [session.world.map.info.title, session.world.lighting.preset.name]


func tick(_dt: float) -> void:
	var s := session.player.sim
	if Input.is_action_just_pressed("marker_set") and s.mode == RiderSim.Mode.GROUND:
		session.waypoint = session.player.pos_now
		hud.titles.call_out("Marker set")
		Sound.play("gate", 0.5)
	if Input.is_action_just_pressed("marker_go") and session.waypoint != Vector3.INF:
		var h := s.heading()
		main.blink(func() -> void: session.place(session.waypoint.x, session.waypoint.z, atan2(-h.x, -h.z), 3.0))


func reset_pressed() -> void:
	rescue()


func _on_interact(kind: String, what: Variant) -> void:
	super(kind, what)
	if kind == "mission":
		main.start_mission(session.map_id, what)


func _on_bank(points: int, _tricks: int, _mult: int) -> void:
	if Save.record("combo", points) and points > 3000:
		hud.titles.title("BEST LINE", UiKit.number(points) + " points", 2.4)
	session.friend.say("huge" if points > 14000 else ("good" if points > 4500 else "small"), 1.0 if points > 4500 else 0.45)


func _on_event(event: String, d: Dictionary) -> void:
	match event:
		"land":
			if d.grade > AirMode.Grade.BAIL and d.air > 1.2 and Save.record("air", d.air) and d.air > 1.8:
				hud.titles.call_out("Longest air  %.1f s" % d.air)
		"grind_end":
			if d.why != "fall" and Save.record("grind", d.dist) and d.dist > 18.0:
				hud.titles.call_out("Longest grind  %d m" % int(d.dist))
		"bail":
			Save.data.totals.bails += 1
