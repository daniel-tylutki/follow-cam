class_name Reels
extends Node3D
## Lost film cans hidden around the map. Skiing through one collects it for good.

signal found(index: int, total_found: int, total: int)

const REACH := 2.6
var _map_id := ""
var _nodes: Array[MeshInstance3D] = []
var _pos: Array[Vector3] = []
var _t := 0.0


func setup(map_id: String, list: Array, ground: Ground) -> void:
	name = "Reels"
	_map_id = map_id
	var have := Save.reels(map_id).map(func(v: Variant) -> int: return int(v))
	for i in list.size():
		var r: Array = list[i]
		var p := Vector3(r[0], ground.height(r[0], r[1]) + r[2], r[1])
		_pos.append(p)
		if i in have:
			_nodes.append(null)
			continue
		var m := Assets.instance("film_reel", true)
		m.position = p
		m.visibility_range_end = 420.0
		add_child(m)
		_nodes.append(m)


func count() -> int:
	return _pos.size()


func positions() -> Array[Vector3]:
	return _pos


func is_found(i: int) -> bool:
	return _nodes[i] == null


func tick(rider: Vector3, dt: float) -> void:
	_t += dt
	for i in _nodes.size():
		var m := _nodes[i]
		if m == null:
			continue
		var d := rider.distance_squared_to(_pos[i])
		if d > 60000.0:
			continue
		m.rotation.y = _t * 2.2
		m.position.y = _pos[i].y + sin(_t * 2.0 + i) * 0.14
		if d < REACH * REACH + 1.5:
			m.queue_free()
			_nodes[i] = null
			Save.find_reel(_map_id, i)
			found.emit(i, _nodes.count(null), _nodes.size())
