class_name LandingMarker
extends Node3D
## Reads the jump for the player: a soft shadow straight below, and a ring where the rider will touch down.

var _blob := MeshInstance3D.new()
var _ring := MeshInstance3D.new()
var _blob_mat := ShaderMaterial.new()
var _ring_mat := ShaderMaterial.new()
var _show := 0.0
var _at := Vector3.ZERO
var _n := Vector3.UP


func _init() -> void:
	name = "LandingMarker"
	var sh: Shader = load("res://shaders/fx/marker.gdshader")
	for q: Array in [[_blob, _blob_mat], [_ring, _ring_mat]]:
		var m := PlaneMesh.new()
		m.size = Vector2(2, 2)
		var mat: ShaderMaterial = q[1]
		mat.shader = sh
		m.material = mat
		var mi: MeshInstance3D = q[0]
		mi.mesh = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	_ring_mat.set_shader_parameter("ring", 1.0)
	set_shade(Color("5d78c8"))


func set_shade(c: Color) -> void:
	_blob_mat.set_shader_parameter("color", Color(c.r * 0.55, c.g * 0.55, c.b * 0.7, 0.5))


func tick(s: RiderSim, ground: Ground, dt: float) -> void:
	# --- shadow below the feet
	var p := s.pos
	var y := ground.drawn_height(p.x, p.z, p.y + 0.5)
	var up := p.y - y
	_blob.visible = s.mode != RiderSim.Mode.LIFT and up < 26.0
	if _blob.visible:
		ground.sample(p.x, p.z, p.y + 0.5)
		var r := lerpf(0.62, 1.5, clampf(up / 14.0, 0.0, 1.0))
		_blob.global_transform = _hug(Vector3(p.x, y + 0.03, p.z), ground.n, r)
	# --- landing ring
	var air := s.mode == RiderSim.Mode.AIR and s.air_time > 0.22 and s.eta > 0.12 and (s.eta + s.air_time) > 0.8
	_show = move_toward(_show, 1.0 if air else 0.0, dt * (5.0 if air else 9.0))
	_ring.visible = _show > 0.01
	if _ring.visible:
		if air:
			var to := Vector3(s.land_pos.x, ground.drawn_height(s.land_pos.x, s.land_pos.z, s.land_pos.y + 1.0) + 0.05, s.land_pos.z)
			_at = to if _show < 0.3 else _at.lerp(to, 1.0 - exp(-16.0 * dt))
			_n = s.land_n
		var good := _aligned(s)
		var c := Color("ffffff").lerp(Color("ffc24a"), good)
		_ring_mat.set_shader_parameter("color", Color(c.r, c.g, c.b, _show * 0.85))
		_ring_mat.set_shader_parameter("inner", clampf(s.eta / 1.4, 0.0, 1.0))
		_ring.global_transform = _hug(_at, _n, 2.5)


## 0..1: how clean the landing would be at the current rotation.
static func _aligned(s: RiderSim) -> float:
	var b := s.air_basis()
	var tilt := b.y.angle_to(s.land_n)
	var f := RiderSim.tangent(-b.z, s.land_n)
	var v := RiderSim.tangent(s.vel, s.land_n)
	var a := f.angle_to(v)
	a = minf(a, PI - a)
	return smoothstep(0.75, 0.2, a) * smoothstep(0.9, 0.25, tilt)


static func _hug(p: Vector3, n: Vector3, r: float) -> Transform3D:
	var x := n.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(x * r, n, x.cross(n) * r), p)
