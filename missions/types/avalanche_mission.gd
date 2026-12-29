class_name AvalancheMission
extends Mission
## Outrun the slab. The slide follows the run and only gets faster.

var slide: Avalanche
var _goal := Vector2.ZERO


func _build() -> void:
	slide = Avalanche.new()
	add_child(slide)
	var pts := PackedVector2Array()
	for q: Array in data.path:
		pts.append(Vector2(q[0], q[1]))
	slide.setup(session, pts)
	var last: Array = data.path[-1]
	_goal = Vector2(last[0], last[1])
	finish_line(_goal.x, _goal.y, pts[-1] - pts[-2])


func _start() -> void:
	slide.release(float(data.speed))
	Sound.duck(1.0)
	Sound.play("avalanche", 0.85, 1.0, 0.0)
	session.cam.shake(0.8)


func _idle(dt: float) -> void:
	slide.tick(dt)


func _step(_dt: float) -> void:
	var lead := slide.lead()
	if lead <= 0.0:
		sim.bail("avalanche", Vector3(0, 4, 6))
		fail("Swallowed!")
		return
	var p := session.player.pos_now
	if Vector2(p.x, p.z).distance_to(_goal) < 16.0 or p.z > _goal.y:
		finish(lead, "%d m ahead of it" % int(lead))


func lower_is_better() -> bool:
	return false


func target() -> Vector3:
	return Vector3(_goal.x, session.world.ground.height(_goal.x, _goal.y) + 4.0, _goal.y)


func status() -> Dictionary:
	var lead := slide.lead()
	return {"big": "%d m" % maxi(int(lead), 0), "line": "ahead of the slide", "fraction": clampf(lead / 90.0, 0.0, 1.0), "warn": lead < 22.0}


func show_value(v: float) -> String:
	return "%d m lead" % int(v)
