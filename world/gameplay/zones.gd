class_name Zones
extends RefCounted
## Named regions of a map. Reports when the rider enters a new one.

signal entered(zone: Dictionary)

var _list: Array = []
var _polys: Array[PackedVector2Array] = []
var _now := ""
var _wait := 0.0
var _seen := {}


func setup(zones: Array) -> void:
	_list = zones
	for z: Dictionary in zones:
		var p := PackedVector2Array()
		for q in z.poly:
			p.append(Vector2(q[0], q[1]))
		_polys.append(p)


## Starts afresh: the next zone is announced again.
func forget() -> void:
	_now = ""
	_seen.clear()


## Arrived somewhere by fast travel: this zone needs no announcement.
func arrive(pos: Vector3) -> void:
	var z := at(pos)
	if not z.is_empty():
		_now = z.id
		_seen[z.id] = Time.get_ticks_msec()


func tick(pos: Vector3, dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.4
	var z := at(pos)
	if z.is_empty() or z.id == _now:
		return
	_now = z.id
	var t := Time.get_ticks_msec()
	if t - _seen.get(z.id, -100000) > 45000:      # not again when weaving along a border
		_seen[z.id] = t
		entered.emit(z)


## The first zone that contains a position (lists are ordered from small to large).
func at(pos: Vector3) -> Dictionary:
	var p := Vector2(pos.x, pos.z)
	for i in _list.size():
		if Geometry2D.is_point_in_polygon(p, _polys[i]):
			return _list[i]
	return {}
