class_name Birds
extends MultiMeshInstance3D
## A flock of mountain birds circling above the slope ahead of the rider. One draw call; the wings beat in the shader.

const COUNT := 16
const FLOATS := 16                    ## per bird in the MultiMesh buffer: 3x4 transform, custom data
const TURN := 0.30                    ## radians per second around the circle
const PACE := 17.0                    ## how fast the flock moves on when the rider has passed
const SIZE := 1.5
const FLYING_WEATHER := ["bluebird", "golden", "alpenglow"]

var _field: Heightfield
var _middle := Vector3(INF, 0.0, INF)
var _next := Vector3.ZERO
var _angle := 0.0
var _size := 0.0                      ## shrinks to nothing when the weather or the light turns
var _birds: Array[Vector4] = []       ## radius, place on the circle, height, random 0..1
var _buffer := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()


func setup(field: Heightfield) -> void:
	name = "Birds"
	_field = field
	_rng.randomize()
	var skin := ShaderMaterial.new()
	skin.shader = load("res://shaders/fx/bird.gdshader")
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = Assets.mesh("bird", skin)
	multimesh.instance_count = COUNT
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-1e5, -1e5, -1e6), Vector3(2e5, 2e5, 2e6))
	_buffer.resize(COUNT * FLOATS)
	for i in COUNT:
		_birds.append(Vector4(_rng.randf_range(16.0, 38.0), _rng.randfn(0.0, 0.55), _rng.randf_range(-7.0, 7.0), _rng.randf()))


func tick(rider: Vector3, velocity: Vector3, weather: String, dt: float) -> void:
	_size = move_toward(_size, SIZE if weather in FLYING_WEATHER else 0.0, dt)
	visible = _size > 0.0
	if not visible:
		return
	var off := _middle - rider
	if not absf(off.x) + absf(off.z) < 420.0 or off.z < -130.0:
		_next = _ahead(rider + velocity * 6.0)
		_middle = _next
	elif _next.z < rider.z + 20.0:
		_next = _ahead(rider + velocity * 3.0)
	var was := _middle
	_middle = _middle.move_toward(_next, PACE * dt)
	_angle += TURN * dt
	var drift := (_middle - was) / maxf(dt, 0.001)
	for i in COUNT:
		_place(i, drift)
	multimesh.buffer = _buffer


## A spot in the air on the downhill side of a point, high enough to stand out against the mountains.
func _ahead(from: Vector3) -> Vector3:
	var x := from.x + _rng.randf_range(-50.0, 50.0)
	var z := from.z + 105.0
	return Vector3(x, _field.height(x, z) + _rng.randf_range(38.0, 50.0), z)


func _place(i: int, drift: Vector3) -> void:
	var b := _birds[i]
	var a := _angle * (0.92 + 0.16 * b.w) + b.y
	var out := Vector3(cos(a), 0.0, sin(a))
	var at := _middle + out * b.x + Vector3.UP * (b.z + sin(_angle * 2.3 + b.w * 6.0) * 2.5)
	var back := -(Vector3(-out.z, 0.0, out.x) * TURN * b.x + drift).normalized()
	var up := (Vector3.UP - out * 0.45).normalized()        # leaning into the turn
	var side := up.cross(back).normalized()
	up = back.cross(side)
	var k := i * FLOATS
	for row in 3:
		_buffer[k + row * 4] = side[row] * _size
		_buffer[k + row * 4 + 1] = up[row] * _size
		_buffer[k + row * 4 + 2] = back[row] * _size
		_buffer[k + row * 4 + 3] = at[row]
	_buffer[k + 12] = b.w
