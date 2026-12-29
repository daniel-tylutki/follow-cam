class_name CollectMission
extends Mission
## Film cans strung along a line. Every one left behind adds time.

const MISS := 6.0
var _cans: Array = []
var _got := 0
var _t := 0.0


func _build() -> void:
	for q: Array in data.path:
		var c := put("film_reel", q[0], q[1], Vector2(0, 1), 1.15)
		c.scale = Vector3.ONE * 1.25
		_cans.append(c)


func _idle(dt: float) -> void:
	_t += dt
	for c: Node3D in _cans:
		if c.visible:
			c.rotation.y = _t * 2.4


func _step(_dt: float) -> void:
	var p := session.player.pos_now + Vector3.UP * 0.9
	for c: Node3D in _cans:
		if c.visible and c.position.distance_to(p) < 3.1:
			c.visible = false
			_got += 1
			Sound.play("reel", 0.75, 0.94 + 0.02 * _got, 0.0)
			sim.add_stoke(0.12)
			toast.emit("%d / %d" % [_got, _cans.size()], true)
	var last: Array = data.path[-1]
	if _got == _cans.size() or p.z > last[1] + 6.0:
		var miss := _cans.size() - _got
		if miss > _cans.size() / 2:
			fail("Too many cans left behind")
		else:
			finish(time + miss * MISS, "Every can found" if miss == 0 else "%d missed  +%d s" % [miss, int(miss * MISS)])


func status() -> Dictionary:
	return {"big": UiKit.clock(time), "line": "Film cans %d / %d" % [_got, _cans.size()], "fraction": float(_got) / _cans.size()}


func target() -> Vector3:
	for c: Node3D in _cans:
		if c.visible and c.position.z > session.player.pos_now.z - 4.0:
			return c.position
	return Vector3.INF
