class_name Scatter
extends Node3D
## Draws every tree and rock with one MultiMesh per model and level of detail.
##
## Instances are pre-packed per 64 m cell; when the camera has moved or turned enough the visible cells' buffers are
## simply concatenated (native memcpy), so thousands of trees cost a couple of dozen draw calls and very little CPU.

const CELL := 64.0
const TREE_FAR := 1500.0

var near_dist := 130.0          ## full models inside this range (graphics quality)
var far_dist := TREE_FAR
var _types: Array[String] = []
var _near: Array[MultiMeshInstance3D] = []
var _far: Array[MultiMeshInstance3D] = []
var _cells := {}                ## Vector3i(chunk, cx, cz) -> {c: Vector3, b: Array[PackedFloat32Array]}
var _last_pos := Vector3(INF, INF, INF)
var _last_dir := Vector3.ZERO
var _dirty := true


func _init() -> void:
	name = "Scatter"
	var d := MapData.defs()
	for t in d.tree_ids:
		_types.append(t)
	for t in d.rock_ids:
		_types.append(t)
	for i in _types.size():
		var is_tree: bool = i < d.tree_ids.size()
		var mat: Material = Assets.tree_material if is_tree else null
		_near.append(_make(Assets.mesh(_types[i], mat), true))
		var far_model := _types[i] + "_far"
		_far.append(_make(Assets.mesh(far_model if Assets.has_model(far_model) else _types[i], mat), false))


func _make(mesh: Mesh, shadows: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-1e5, -1e5, -1e6), Vector3(2e5, 2e5, 2e6))
	add_child(mi)
	return mi


## Adds instances (6 floats each: x, y, z, scale, yaw, type). `chunk` lets the endless mode drop them again.
func add_chunk(chunk: int, trees: PackedFloat32Array, rocks: PackedFloat32Array) -> void:
	var tree_types: int = MapData.defs().tree_ids.size()
	for pass_i in 2:
		var src := trees if pass_i == 0 else rocks
		var offset := 0 if pass_i == 0 else tree_types
		for k in range(0, src.size(), 6):
			var x := src[k]
			var z := src[k + 2]
			var key := Vector3i(chunk, floori(x / CELL), floori(z / CELL))
			var cell = _cells.get(key)
			if cell == null:
				cell = {"c": Vector3((key.y + 0.5) * CELL, src[k + 1], (key.z + 0.5) * CELL), "b": []}
				for t in _types.size():
					cell.b.append(PackedFloat32Array())
				_cells[key] = cell
			var s := src[k + 3]
			var yaw := src[k + 4]
			var c := cos(yaw) * s
			var n := sin(yaw) * s
			# row-major 3x4 transform
			cell.b[int(src[k + 5]) + offset].append_array(  # untyped on purpose: a cast would append to a copy
					PackedFloat32Array([c, 0.0, n, x, 0.0, s, 0.0, src[k + 1], -n, 0.0, c, z]))
	_dirty = true


func remove_chunk(chunk: int) -> void:
	for key: Vector3i in _cells.keys():
		if key.x == chunk:
			_cells.erase(key)
	_dirty = true


func set_quality(near_range: float, far_range: float) -> void:
	near_dist = near_range
	far_dist = far_range
	_dirty = true


func update_view(cam: Vector3, dir: Vector3) -> void:
	if not _dirty and cam.distance_squared_to(_last_pos) < 144.0 and dir.dot(_last_dir) > 0.97:
		return
	_dirty = false
	_last_pos = cam
	_last_dir = dir
	var flat := Vector2(dir.x, dir.z).normalized()
	var n := _types.size()
	var near_b: Array[PackedFloat32Array] = []
	var far_b: Array[PackedFloat32Array] = []
	near_b.resize(n)
	far_b.resize(n)
	for cell in _cells.values():
		var c: Vector3 = cell.c
		var dx := c.x - cam.x
		var dz := c.z - cam.z
		var d2 := dx * dx + dz * dz
		if d2 > far_dist * far_dist:
			continue
		var d := sqrt(d2)
		# generous view cone; everything close stays for shadows and quick turns
		if d > 110.0 and dx * flat.x + dz * flat.y < d * 0.42 - 60.0:
			continue
		var target := near_b if d < near_dist else far_b
		for t in n:
			var b: PackedFloat32Array = cell.b[t]
			if not b.is_empty():
				target[t].append_array(b)
	for t in n:
		_fill(_near[t], near_b[t])
		_fill(_far[t], far_b[t])


func _fill(mi: MultiMeshInstance3D, buf: PackedFloat32Array) -> void:
	var mm := mi.multimesh
	var count := buf.size() / 12
	mi.visible = count > 0
	if count == 0:
		return
	if count > mm.instance_count:
		mm.instance_count = int(count * 1.25) + 16
	mm.visible_instance_count = count
	buf.resize(mm.instance_count * 12)
	mm.buffer = buf
