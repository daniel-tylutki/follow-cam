class_name RiderTrack
extends RefCounted
## The line the rider just skied, so the camera friend can follow the same track instead of the rider's back.

const GAP := 0.45
const KEEP := 60

var _p: Array[Vector3] = []     ## newest first
var _air: Array[bool] = []


func reset(pos: Vector3, back: Vector3) -> void:
	_p.clear()
	_air.clear()
	for i in KEEP:
		_p.append(pos + back * GAP * i)
		_air.append(false)


func push(pos: Vector3, airborne: bool) -> void:
	if _p.is_empty() or pos.distance_squared_to(_p[0]) >= GAP * GAP:
		_p.push_front(pos)
		_air.push_front(airborne)
		if _p.size() > KEEP:
			_p.pop_back()
			_air.pop_back()


## Point `dist` metres back along the track. w is 1 where the rider was in the air.
func behind(pos: Vector3, dist: float) -> Vector4:
	var prev := pos
	var left := dist
	for i in _p.size():
		var q := _p[i]
		var d := prev.distance_to(q)
		if d >= left and d > 0.0001:
			var r := prev.lerp(q, left / d)
			return Vector4(r.x, r.y, r.z, 1.0 if _air[i] else 0.0)
		left -= d
		prev = q
	return Vector4(prev.x, prev.y, prev.z, 0.0)
