class_name Lift
extends Node3D
## One chairlift: stations, towers, cables and an endless loop of chairs you can sit on.
## The session moves it with tick(), so it stands still whenever the game does. Whoever rides takes their place from
## seat_transform(), which matches what shaders/chair.gdshader draws.

const CHAIR_GAP := 28.0
const SIDE := 3.0
const STEP := 4.0
const SEAT_DROP := 2.72        ## seat height below the cable
const SPEED := 5.0
const LOAD_AT := 8.0           ## riders wait this far up the line, just outside the station
const LOAD_FROM := 1.5         ## where their chair is when they step up to the line
const LOAD_HEIGHT := 4.15      ## cable above the snow there: low enough to hop on

var info: Dictionary
var length := 0.0
var phase := 0.0
var clock := 0.0               ## seconds this lift has been running, for the sway
var gap := CHAIR_GAP           ## real distance between chairs, so that they fill the loop evenly
var speed := SPEED
var bottom := Vector3.ZERO     ## boarding point on the snow
var top := Vector3.ZERO
var dir := Vector3.FORWARD
var _start := Vector3.ZERO
var _cable := PackedFloat32Array()
var _mat := ShaderMaterial.new()
var _taken := {}               ## numbers of the chairs that carry passengers


func setup(data: Dictionary, field: Heightfield) -> void:
	info = data
	name = "Lift_" + str(data.id)
	var p: Array = data.p
	var a := Vector3(p[0][0], 0, p[0][2])
	var b := Vector3(p[-1][0], 0, p[-1][2])
	length = a.distance_to(b)
	dir = (b - a) / length
	_start = a
	_build_cable(p, field)
	var yaw := atan2(-dir.x, -dir.z)
	var basis_up := Basis(Vector3.UP, yaw)
	for i in p.size():
		var pos := Vector3(p[i][0], p[i][1], p[i][2])
		var h: float = p[i][3]
		if i == 0 or i == p.size() - 1:
			var st := Assets.instance("station")
			st.transform = Transform3D(basis_up if i == 0 else basis_up.rotated(Vector3.UP, PI), pos)
			st.visibility_range_end = 1800.0
			add_child(st)
			continue
		var pole := Assets.instance("tower_pole")
		pole.transform = Transform3D(basis_up.scaled(Vector3(1, h, 1)), pos)
		pole.visibility_range_end = 1500.0
		add_child(pole)
		var head := Assets.instance("tower_head")
		head.transform = Transform3D(basis_up, pos + Vector3.UP * h)
		head.visibility_range_end = 900.0
		add_child(head)
	add_child(_cables())
	_chairs()
	bottom = a - dir * 7.5
	bottom.y = field.height(bottom.x, bottom.z)
	top = b + dir * 9.0
	top.y = field.height(top.x, top.z)


func _build_cable(p: Array, field: Heightfield) -> void:
	var n := int(ceil(length / STEP)) + 1
	_cable.resize(n + 1)
	var at := PackedFloat32Array()             # distance of every tower from the bottom
	for q: Array in p:
		at.append((Vector3(q[0], 0, q[2]) - _start).dot(dir))
	var k := 0
	for i in n + 1:
		var s := minf(i * STEP, length)
		while k < p.size() - 2 and s > at[k + 1]:
			k += 1
		var span := at[k + 1] - at[k]
		var t := clampf((s - at[k]) / span, 0.0, 1.0)
		var ya: float = p[k][1] + p[k][3]
		var yb: float = p[k + 1][1] + p[k + 1][3]
		_cable[i] = lerpf(ya, yb, t) - 4.0 * t * (1.0 - t) * span * 0.012
		# comes down to loading height at the bottom station
		var low := 1.0 - smoothstep(LOAD_AT + 2.0, minf(46.0, at[1] * 0.8), s)
		if low > 0.0:
			var c := _start + dir * s
			var r := Vector3(-dir.z, 0, dir.x) * SIDE
			var snow := maxf(field.height(c.x + r.x, c.z + r.z), field.height(c.x - r.x, c.z - r.z))
			_cable[i] = lerpf(_cable[i], minf(_cable[i], snow + LOAD_HEIGHT), low)


## Cable height at distance s from the bottom.
func cable_y(s: float) -> float:
	var f := clampf(s / STEP, 0.0, _cable.size() - 1.001)
	var i := int(f)
	return lerpf(_cable[i], _cable[i + 1], f - i)


## Where chair number `chair` is on the loop: going up while below `length`, then coming down again.
func loop_pos(chair: int) -> float:
	return fposmod(chair * gap + phase, length * 2.0)


## World transform of the seat of a chair, swaying with it.
func seat_transform(chair: int) -> Transform3D:
	var s := loop_pos(chair)
	var up := s <= length
	var d := s if up else length * 2.0 - s
	var fwd := dir if up else -dir
	var right := Vector3(-fwd.z, 0, fwd.x)
	var pos := _start + dir * d + right * SIDE
	pos.y = cable_y(d) - SEAT_DROP
	var sway := sin(clock * 0.9 + chair * gap * 0.7) * 0.05
	pos -= right * SEAT_DROP * sway
	var up_dir := (Vector3.UP + right * sway).normalized()
	return Transform3D(Basis(fwd.cross(up_dir).normalized(), up_dir, -fwd), pos)


## The spot on the snow where riders wait for their chair.
func load_point(field: Heightfield) -> Vector3:
	var p := _start + dir * LOAD_AT + Vector3(-dir.z, 0, dir.x) * SIDE
	p.y = field.height(p.x, p.z)
	return p


## Brings the next empty chair to the bottom station and returns its number. The line jumps ahead: cut the camera.
func call_chair() -> int:
	var best := 0
	var wait := INF
	for i in roundi(length * 2.0 / gap):
		var w := fposmod(LOAD_FROM - loop_pos(i), length * 2.0)
		if w < wait and not _taken.has(i):
			wait = w
			best = i
	tick(0.0, wait)
	return best


## Moves the chairs on by dt seconds (and `jump` metres).
func tick(dt: float, jump := 0.0) -> void:
	clock += dt
	phase = fposmod(phase + speed * dt + jump, length * 2.0)
	_mat.set_shader_parameter("phase", phase)
	_mat.set_shader_parameter("clock", clock)


func _cables() -> MeshInstance3D:
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	var idx := PackedInt32Array()
	var right := Vector3(-dir.z, 0, dir.x)
	for s: float in [-1.0, 1.0]:
		var first := v.size()
		for i in _cable.size():
			var c := _start + dir * minf(i * STEP, length) + right * SIDE * s
			c.y = _cable[i]
			for o: Vector3 in [Vector3(0, 0.05, 0), right * 0.05 - Vector3(0, 0.03, 0), right * -0.05 - Vector3(0, 0.03, 0)]:
				v.append(c + o)
				nrm.append(o.normalized())
				col.append(Color(0.05, 0.06, 0.09))
		for i in _cable.size() - 1:
			for q in 3:
				var a := first + i * 3 + q
				var b := first + i * 3 + (q + 1) % 3
				idx.append_array([a, b, b + 3, a, b + 3, a + 3])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, Assets.prop_material)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "Cables"
	return mi


func _chairs() -> void:
	_mat.shader = load("res://shaders/chair.gdshader")
	Assets.track(_mat)
	var img := Image.create_from_data(_cable.size(), 1, false, Image.FORMAT_RF, _cable.to_byte_array())
	_mat.set_shader_parameter("cable_tex", ImageTexture.create_from_image(img))
	_mat.set_shader_parameter("cable_step", STEP)
	_mat.set_shader_parameter("start", _start)
	_mat.set_shader_parameter("dir", dir)
	_mat.set_shader_parameter("line_length", length)
	_mat.set_shader_parameter("side", SIDE)
	var n := int(length * 2.0 / CHAIR_GAP)
	gap = length * 2.0 / n
	var chairs := PackedVector4Array()
	var people := PackedVector4Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(info.id)
	for i in n:
		chairs.append(Vector4(i, 0, 0, 0))
		if i * gap < length and rng.randf() < 0.45:
			_taken[i] = true
			for seat in ([-0.55, 0.55] if rng.randf() < 0.5 else [0.0]):
				people.append(Vector4(i, seat, rng.randf_range(0.1, 0.9), rng.randf_range(0.05, 0.6)))
	_mat.set_shader_parameter("gap", gap)
	_loop("chair", chairs)
	_loop("sitter", people)


func _loop(model: String, custom: PackedVector4Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true                       # without these the web renderer mixes up custom data and vertex colours
	mm.mesh = Assets.mesh(model, _mat)
	mm.instance_count = custom.size()
	for i in custom.size():
		var q := custom[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, -SEAT_DROP if model == "sitter" else 0.0, 0)))
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, Color(q.x, q.y, q.z, q.w))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.name = model.capitalize()
	var lo := minf(_cable[0], _cable[-1]) - 30.0
	var hi := maxf(_cable[0], _cable[-1]) + 30.0
	var box := AABB(Vector3(_start.x, lo, _start.z), Vector3(0, hi - lo, 0)).expand(Vector3(_start.x, lo, _start.z) + dir * length)
	mi.custom_aabb = box.grow(5.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
