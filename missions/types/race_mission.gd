class_name RaceMission
extends Mission
## Gates against the clock. Missing one costs two seconds, never the whole run.

const PENALTY := 2.0
var _next := 0
var _missed := 0
var _before := 0.0
var _poles: Array = []
var _hint: Node3D
var _t := 0.0


func _build() -> void:
	for i in data.gates.size():
		var g: Array = data.gates[i]
		var d := Vector2(g[2], g[3])
		var r := Vector2(-d.y, d.x)
		if i == data.gates.size() - 1:
			finish_line(g[0], g[1], d)
			_poles.append([])
			continue
		var model := "gate_red" if i % 2 == 0 else "gate_blue"
		var pair: Array = []
		for s: float in [-1.0, 1.0]:
			pair.append(put(model, g[0] + r.x * g[4] * s, g[1] + r.y * g[4] * s, d))
		_poles.append(pair)
	_hint = Assets.instance("arrow", false)
	_hint.scale = Vector3.ONE * 1.5
	add_child(_hint)
	_point()


func _point() -> void:
	_before = -1.0
	if _next >= data.gates.size():
		_hint.visible = false


func _idle(dt: float) -> void:
	_t += dt
	if _next >= data.gates.size():
		return
	var g: Array = data.gates[_next]
	var y := session.world.ground.height(g[0], g[1])
	_hint.position = Vector3(g[0], y + 3.4 + sin(_t * 5.0) * 0.25, g[1])
	# the flat chevron stands up and points down at the gap
	_hint.basis = Basis(Vector3.UP, atan2(-g[2], -g[3])) * Basis(Vector3.RIGHT, -PI * 0.5) * Basis.from_scale(Vector3.ONE * 1.4)


func _step(_dt: float) -> void:
	if _next >= data.gates.size():
		return
	var g: Array = data.gates[_next]
	var p := session.player.pos_now
	var rel := Vector2(p.x - g[0], p.z - g[1])
	var d := Vector2(g[2], g[3])
	var along := rel.dot(d)
	if along >= 0.0 and _before < 0.0 and rel.length() < 160.0:
		var lateral := absf(rel.dot(Vector2(-d.y, d.x)))
		var last: bool = _next == data.gates.size() - 1
		if lateral <= g[4] + 0.6 or (last and lateral < 30.0):
			Sound.play("gate", 0.8, 1.0 + 0.02 * _next, 0.0)
			sim.add_stoke(0.035)
			session.tracker.combo.hold()
		else:
			_missed += 1
			time += PENALTY
			Sound.play("gate_miss", 0.8, 1.0, 0.0)
			toast.emit("Missed gate  +%d s" % PENALTY, false)
		for q: Node3D in _poles[_next]:
			q.visible = false
		_next += 1
		_point()
		if last:
			finish(time, "Clean run" if _missed == 0 else "%d missed" % _missed)
		return
	_before = along if along < 0.0 else -1.0


func status() -> Dictionary:
	return {"big": UiKit.clock(time), "line": "Gate %d / %d" % [mini(_next + 1, data.gates.size()), data.gates.size()], "fraction": float(_next) / data.gates.size()}


func target() -> Vector3:
	if _next >= data.gates.size():
		return Vector3.INF
	var g: Array = data.gates[_next]
	return Vector3(g[0], session.world.ground.height(g[0], g[1]) + 2.0, g[1])
