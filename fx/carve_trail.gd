class_name CarveTrail
extends MeshInstance3D
## One ribbon pressed into the snow. A fixed vertex buffer is reused as a ring, so a run of any length costs the same.

const SEGMENTS := 420
const STEP := 0.42            ## metres between ribbon joints

var _mesh := ArrayMesh.new()
var _seg := 0
var _last := Vector3.INF
var _edge_a := Vector3.ZERO
var _edge_b := Vector3.ZERO
var _depth := 0.0


func _init() -> void:
	name = "CarveTrail"
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	var v := PackedVector3Array()
	v.resize(SEGMENTS * 4)
	var c := PackedColorArray()
	c.resize(SEGMENTS * 4)
	var idx := PackedInt32Array()
	for i in SEGMENTS:
		var k := i * 4
		idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = _mesh


## Shares one material between all trails.
func setup(mat: Material) -> void:
	_mesh.surface_set_material(0, mat)


## Call with the current contact point. `depth` 0..1 is how strongly it marks; 0 lifts the pen.
func draw(p: Vector3, across: Vector3, half: float, depth: float) -> void:
	if depth <= 0.01:
		_last = Vector3.INF
		return
	if _last == Vector3.INF:
		_last = p
		_edge_a = p - across * half
		_edge_b = p + across * half
		_depth = 0.0
		return
	var d := p.distance_squared_to(_last)
	if d < STEP * STEP:
		return
	if d > 36.0:
		_last = Vector3.INF
		return
	var a := p - across * half
	var b := p + across * half
	var bytes := PackedVector3Array([_edge_a, _edge_b, a, b]).to_byte_array()
	RenderingServer.mesh_surface_update_vertex_region(_mesh.get_rid(), 0, _seg * 48, bytes)
	var d0 := int(_depth * 255.0)
	var d1 := int(depth * 255.0)
	RenderingServer.mesh_surface_update_attribute_region(_mesh.get_rid(), 0, _seg * 16,
			PackedByteArray([d0, 0, 0, 255, d0, 255, 0, 255, d1, 0, 0, 255, d1, 255, 0, 255]))
	_seg = (_seg + 1) % SEGMENTS
	_last = p
	_edge_a = a
	_edge_b = b
	_depth = depth


func wipe() -> void:
	_last = Vector3.INF
	var z := PackedByteArray()
	z.resize(SEGMENTS * 16)
	RenderingServer.mesh_surface_update_attribute_region(_mesh.get_rid(), 0, 0, z)
