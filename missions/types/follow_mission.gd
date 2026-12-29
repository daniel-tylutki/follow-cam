class_name FollowMission
extends Mission
## Turned tables: the player films the pro. Stay close enough to keep them in frame.

const FAR := 30.0
var pro: NpcRider
var _in := 0.0
var _framed := true


func _build() -> void:
	pro = NpcRider.new()
	add_child(pro)
	pro.setup(session.world.ground, true, 7, 3, session.spray, session.world.trail_material)
	pro.ride(data.path, 0.1, 0.75, 0)
	pro.bot.rails = 0.6
	pro.player.frozen = true
	var last: Array = data.path[-1]
	finish_line(last[0], last[1], Vector2(0, 1))


func _start() -> void:
	pro.player.frozen = false


func distance() -> float:
	return pro.player.pos_now.distance_to(session.player.pos_now)


func _idle(dt: float) -> void:
	var gap := pro.player.pos_now.z - session.player.pos_now.z
	# a friendly pro: waits when you drop back, pushes when you sit on the tails or get past
	pro.bot.target_speed = data.speed * clampf(1.0 + (13.0 - gap) * 0.022, 0.55, 1.5)
	pro.tick(dt)


func _step(dt: float) -> void:
	var d := distance()
	_framed = d < FAR and _in_view()
	if _framed:
		_in += dt
	if pro.bot.done:
		finish(100.0 * _in / maxf(time, 1.0), "Juno in frame %d%% of the time" % int(100.0 * _in / maxf(time, 1.0)))
	elif d > 190.0:
		fail("Juno got away")


## Really on screen, not just close: you are the one holding the camera.
func _in_view() -> bool:
	var p := pro.player.pos_now + Vector3.UP
	var cam := session.cam
	if cam.is_position_behind(p):
		return false
	var v := cam.get_viewport().get_visible_rect().size
	return Rect2(Vector2.ZERO, v).grow(-v.x * 0.03).has_point(cam.unproject_position(p))


func lower_is_better() -> bool:
	return false


func target() -> Vector3:
	return pro.player.pos_now + Vector3.UP * 1.0


func status() -> Dictionary:
	var pc := int(100.0 * _in / maxf(time, 0.5)) if time > 0.5 else 100
	return {"big": "%d%%" % pc, "line": ("In frame" if _framed else "Get closer!") + "   %d m" % int(distance()), "fraction": pc / 100.0, "warn": not _framed, "frame": true}


func show_value(v: float) -> String:
	return "%d%% in frame" % int(v)
