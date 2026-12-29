class_name Snowfall
extends MeshInstance3D
## Camera-locked snowfall. `amount` 0..1 follows the weather preset.

const COUNT := 1500
var wind := Vector3(1.2, -2.2, 0.6)
var _mat := ShaderMaterial.new()
var _drift := Vector3.ZERO
var _last_cam := Vector3.ZERO
var _vel := Vector3.ZERO


func _init() -> void:
	name = "Snowfall"
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	_mat.shader = load("res://shaders/snowfall.gdshader")


func set_amount(amount: float, color: Color) -> void:
	visible = amount > 0.01
	if not visible:
		return
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in int(COUNT * amount):
		var p := Vector3(rng.randf(), rng.randf(), rng.randf())
		for q in [Vector2(-1, -0.7), Vector2(1, -0.7), Vector2(0, 1.1)]:
			v.append(p)
			uv.append(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, _mat)
	mesh = m
	_mat.set_shader_parameter("color", color)


func follow(cam: Vector3, dt: float) -> void:
	if not visible or dt <= 0.0:
		return
	_drift += wind * dt
	_vel = _vel.lerp((cam - _last_cam) / dt, 0.2)
	_last_cam = cam
	if _vel.length() > 90.0:
		_vel = Vector3.ZERO
	_mat.set_shader_parameter("drift", _drift)
	_mat.set_shader_parameter("streak", _vel - wind)
