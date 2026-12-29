class_name Beacons
extends Node3D
## Glowing start posts of the missions of a map.

const REACH := 13.0
var missions: Array = []
var _nodes: Array[Node3D] = []
var _t := 0.0


func setup(list: Array, ground: Ground) -> void:
	name = "Beacons"
	missions = list
	for m: Dictionary in list:
		var x: float = m.start.x
		var z: float = m.start.z
		ground.sample(x, z, INF)
		var at := Node3D.new()
		at.position = Vector3(x, ground.h, z)
		add_child(at)
		var gem := Assets.instance("beacon", false)
		gem.position.y = 3.6
		gem.scale = Vector3.ONE * 0.62
		gem.visibility_range_end = 900.0
		at.add_child(gem)
		var ring := Assets.instance("ring", false)
		ring.basis = _on_slope(ground.n).scaled_local(Vector3.ONE * 3.2)
		ring.position.y = 0.25
		ring.visibility_range_end = 260.0
		at.add_child(ring)
		_nodes.append(at)


static func _on_slope(n: Vector3) -> Basis:
	var x := n.cross(Vector3.BACK).normalized()
	return Basis(x, n, x.cross(n))


func tick(dt: float) -> void:
	_t += dt
	for i in _nodes.size():
		var gem := _nodes[i].get_child(0) as Node3D
		gem.rotation.y = _t * 1.4 + i
		gem.position.y = 3.6 + sin(_t * 1.9 + i) * 0.22


## The mission whose start is close to the rider, or an empty dictionary.
func near(pos: Vector3) -> Dictionary:
	var best := {}
	var reach := REACH
	for m: Dictionary in missions:
		var d := Vector2(pos.x - m.start.x, pos.z - m.start.z).length()
		if d < reach:
			reach = d
			best = m
	return best
