class_name SnowSpray
extends Node3D
## Every flying bit of snow in the game. Two MultiMeshes used as ring buffers: solid chunks and soft puffs.
## emit_* only writes a birth record; shaders/fx/chunks and puffs animate the rest on the GPU.

const PUFFS := 150

var now := 0.0
var _chunks := MultiMesh.new()
var _puffs := MultiMesh.new()
var _chunk_mat := ShaderMaterial.new()
var _puff_mat := ShaderMaterial.new()
var _next_chunk := 0
var _next_puff := 0
var _rng := RandomNumberGenerator.new()


func _init(chunk_count := 700) -> void:
	name = "SnowSpray"
	_chunk_mat.shader = load("res://shaders/fx/chunks.gdshader")
	_puff_mat.shader = load("res://shaders/fx/puffs.gdshader")
	add_child(_field(_chunks, _chunk_mesh(), chunk_count))
	add_child(_field(_puffs, _puff_mesh(), PUFFS))


func set_light(lit: Color, shade: Color, sun: Vector3) -> void:
	for m: ShaderMaterial in [_chunk_mat, _puff_mat]:
		m.set_shader_parameter("snow_lit", lit)
		m.set_shader_parameter("snow_shade", shade)
	_chunk_mat.set_shader_parameter("sun_dir", sun)


func tick(dt: float) -> void:
	now += dt
	_chunk_mat.set_shader_parameter("now", now)
	_puff_mat.set_shader_parameter("now", now)


func chunk(pos: Vector3, vel: Vector3, size: float, life: float, tint := Color.WHITE, gravity := 9.0, drag := 0.9) -> void:
	var b := Basis(vel, Vector3(now, life, size), Vector3(_rng.randf(), drag, gravity))
	_chunks.set_instance_transform(_next_chunk, Transform3D(b, pos))
	_chunks.set_instance_custom_data(_next_chunk, tint)
	_next_chunk = (_next_chunk + 1) % _chunks.instance_count


func puff(pos: Vector3, vel: Vector3, size: float, life: float, alpha: float) -> void:
	var b := Basis(vel, Vector3(now, life, size), Vector3(_rng.randf(), 2.2, 0.8))
	_puffs.set_instance_transform(_next_puff, Transform3D(b, pos))
	_puffs.set_instance_custom_data(_next_puff, Color(1, 1, 1, alpha))
	_next_puff = (_next_puff + 1) % PUFFS


## A radial burst, for landings and crashes.
func burst(pos: Vector3, normal: Vector3, carry: Vector3, power: float, count: int, tint := Color.WHITE) -> void:
	var a := normal.cross(Vector3.RIGHT if absf(normal.x) < 0.8 else Vector3.BACK).normalized()
	var b := normal.cross(a)
	for i in count:
		var t := _rng.randf() * TAU
		var out := a * cos(t) + b * sin(t)
		var v := carry * _rng.randf_range(0.35, 0.8) + out * power * _rng.randf_range(0.4, 1.0) + normal * power * _rng.randf_range(0.25, 0.95)
		chunk(pos + out * _rng.randf_range(0.1, 0.5), v, _rng.randf_range(0.05, 0.17), _rng.randf_range(0.45, 1.0), tint)
	for i in maxi(2, count / 9):
		var t := _rng.randf() * TAU
		var out := a * cos(t) + b * sin(t)
		puff(pos + out * 0.4, carry * 0.45 + out * power * 0.5 + normal * power * 0.25, _rng.randf_range(0.7, 1.2) * (0.5 + power * 0.13), _rng.randf_range(0.6, 1.1), 0.55)


func _field(mm: MultiMesh, mesh: Mesh, count: int) -> MultiMeshInstance3D:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.ZERO, Vector3(-99, 0.01, 0), Vector3.ZERO), Vector3.ZERO))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	return mi


## The Blender snow chunk, with its shape copied into CUSTOM0 because the instance matrix carries other data.
func _chunk_mesh() -> Mesh:
	var src := Assets.mesh("snow_chunk")
	var arr := src.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c := PackedFloat32Array()
	for q in v:
		c.append_array([q.x, q.y, q.z])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_CUSTOM0] = c
	out[Mesh.ARRAY_INDEX] = arr[Mesh.ARRAY_INDEX]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], {}, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	m.surface_set_material(0, _chunk_mat)
	return m


func _puff_mesh() -> Mesh:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.material = _puff_mat
	return q
