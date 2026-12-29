class_name WindLines
extends MeshInstance3D
## Streaks rushing past the lens at speed.

const COUNT := 44
var _mat := ShaderMaterial.new()
var _phase := 0.0
var _amount := 0.0


func _init() -> void:
	name = "WindLines"
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -1e6, Vector3.ONE * 2e6)
	_mat.shader = load("res://shaders/fx/wind_lines.gdshader")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in COUNT:
		var p := Vector3(rng.randf(), rng.randf(), rng.randf())
		var k := v.size()
		for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 0), Vector2(1, 0), Vector2(-1, 1), Vector2(1, 1)]:
			v.append(p)
			uv.append(q)
		idx.append_array([k, k + 1, k + 2, k + 1, k + 3, k + 2, k + 2, k + 3, k + 4, k + 3, k + 5, k + 4])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, _mat)
	mesh = m
	visible = false


func tick(vel: Vector3, boosting: bool, dt: float) -> void:
	var v := vel.length()
	var want := smoothstep(19.0, 36.0, v) * 0.75 + (0.35 if boosting else 0.0)
	_amount = lerpf(_amount, want, 1.0 - exp(-4.0 * dt))
	visible = _amount > 0.02
	if not visible:
		return
	_phase = fposmod(_phase + v * 1.15 * dt, 46.0)
	_mat.set_shader_parameter("phase", _phase)
	_mat.set_shader_parameter("travel", vel.normalized())
	_mat.set_shader_parameter("amount", _amount)
