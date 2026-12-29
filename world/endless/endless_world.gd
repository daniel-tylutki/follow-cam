class_name EndlessWorld
extends Node3D
## Deals out the endless valley in chunks. The baked lap (shape, banks, forest) repeats every couple of kilometres;
## everything on the line - kickers, rails, trees, rocks, film cans - is drawn from a seed and new every run.

signal can_taken(total: int)

const CHUNK := 128.0
const AHEAD := 6
const BEHIND := 1
const REACH := 3.2                 ## how close a film can has to be
const KICKERS := {"S": ["kicker_s", "kicker_s", "roller_s"], "M": ["kicker_m", "kicker_m", "roller_m", "kicker_s"], "L": ["kicker_l", "kicker_l", "kicker_m"]}
const RAILS := ["rail_flat", "rail_long", "rail_kink", "rail_rainbow", "box_flat", "box_wide", "box_arch", "log", "log_long", "log_long", "handrail"]
## Obstacles on the line per chunk at the start and far into the run, and the share of them that are trees: one row per map section.
const CROWD := [[2.0, 11.0, 0.7], [9.0, 22.0, 0.95], [0.0, 3.0, 0.0], [4.0, 14.0, 0.45], [1.0, 7.0, 0.6]]

var world: World
var cans := 0
var _info: Dictionary
var _lap := 2048.0
var _drop := 0.0
var _per_lap := 16
var _rng := RandomNumberGenerator.new()
var _phase := 0.0
var _trees: Array[PackedFloat32Array] = []   ## baked instances per chunk of the lap
var _rocks: Array[PackedFloat32Array] = []
var _first := 0
var _next := 0
var _things := {}                            ## chunk -> nodes to free with it
var _cans: Array[Node3D] = []
var _walls: Array[MeshInstance3D] = []
var _wall_lap := -99
var _t := 0.0


func setup(w: World, run_seed: int) -> void:
	name = "EndlessWorld"
	world = w
	_info = w.map.info
	_lap = _info.period
	_drop = _info.period_drop
	_per_lap = int(_lap / CHUNK)
	_rng.seed = run_seed
	_phase = _rng.randf() * TAU
	_trees = _sort(w.map.trees)
	_rocks = _sort(w.map.rocks)
	for i in 4:
		var m := Assets.instance("backdrop_onetake", false)
		add_child(m)
		_walls.append(m)
	for i in AHEAD:
		_deal(i)
	_next = AHEAD
	_move_walls(0)


func _sort(all: PackedFloat32Array) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	for i in _per_lap:
		out.append(PackedFloat32Array())
	for k in range(0, all.size(), 6):
		out[clampi(int(all[k + 2] / CHUNK), 0, _per_lap - 1)].append_array(all.slice(k, k + 6))
	return out


# --- the shape of the valley -------------------------------------------------------------------------------------
## Centre (x) and half width (y) of the rideable floor at z.
func lane(z: float) -> Vector2:
	var f := fposmod(z, _lap) / 16.0
	var i := int(f)
	var a: Array = _info.lane[i]
	var b: Array = _info.lane[i + 1]
	return Vector2(lerpf(a[1], b[1], f - i), lerpf(a[2], b[2], f - i))


## A weaving line that is always kept free of trees and rocks. Film cans hang along it.
func line(z: float) -> float:
	var l := lane(z)
	return l.x + sin(z / 57.0 + _phase) * l.y * 0.42


func section(z: float) -> int:
	var at := fposmod(z, _lap)
	var out := 0
	for i in _info.sections.size():
		if at >= _info.sections[i][0]:
			out = i
	return out


# --- running ------------------------------------------------------------------------------------------------------
func tick(rider: Vector3, dt: float) -> void:
	_t += dt
	var here := floori(rider.z / CHUNK)
	if _next <= here + AHEAD:
		_deal(_next)
		_next += 1
	elif _first < here - BEHIND:
		_forget(_first)
		_first += 1
	_move_walls(floori(rider.z / _lap))
	for i in range(_cans.size() - 1, -1, -1):
		var c := _cans[i]
		c.rotation.y = _t * 2.4 + i
		var d := c.position.distance_squared_to(rider)
		if d < REACH * REACH:
			_cans.remove_at(i)
			c.visible = false                    # freed with its chunk
			cans += 1
			can_taken.emit(cans)


func _move_walls(lap: int) -> void:
	if lap == _wall_lap:
		return
	_wall_lap = lap
	for i in _walls.size():
		var l := lap - 1 + i
		_walls[i].position = Vector3(0, -l * _drop, l * _lap)


func _forget(chunk: int) -> void:
	world.scatter.remove_chunk(chunk)
	world.ground.forget_before((chunk + 1) * CHUNK)
	for n: Node3D in _things.get(chunk, []):
		_cans.erase(n)
		n.queue_free()
	_things.erase(chunk)


# --- dealing ------------------------------------------------------------------------------------------------------
func _deal(chunk: int) -> void:
	var z0 := chunk * CHUNK
	var lap := floori(z0 / _lap)
	var hard := smoothstep(300.0, 7000.0, z0)
	var things: Array = []
	_things[chunk] = things
	var busy: Array[Rect2] = []                  # approach and landing of every feature stay clear
	for s: Dictionary in _info.slots:
		var z: float = s.z + lap * _lap
		if z < z0 or z >= z0 + CHUNK or _rng.randf() > 0.74:
			continue
		var at := Vector3(s.x, s.y - lap * _drop, z)
		busy.append(Rect2(at.x - 6.0, z - 26.0, 12.0, 80.0))
		if s.size == "R":
			_rail(s, at, things)
		else:
			_kicker(s, at, things)
	var trees := _shifted(_trees[posmod(chunk, _per_lap)], lap)
	var rocks := _shifted(_rocks[posmod(chunk, _per_lap)], lap)
	if chunk > 2:
		_crowd(z0, hard, busy, trees, rocks)
	world.scatter.add_chunk(chunk, trees, rocks)
	world.ground.add_scatter(trees, rocks)
	if chunk > 1 and _rng.randf() < 0.8:
		var start := z0 + _rng.randf_range(0.0, 70.0)
		for i in _rng.randi_range(4, 7):
			var z := start + i * 9.0
			_can(Vector3(line(z), 0.0, z), 1.2, things)


func _shifted(src: PackedFloat32Array, lap: int) -> PackedFloat32Array:
	var out := src.duplicate()
	var dz := lap * _lap
	var dy := lap * _drop
	for k in range(0, out.size(), 6):
		out[k + 1] -= dy
		out[k + 2] += dz
	return out


func _crowd(z0: float, hard: float, busy: Array[Rect2], trees: PackedFloat32Array, rocks: PackedFloat32Array) -> void:
	var c: Array = CROWD[mini(section(z0 + CHUNK * 0.5), CROWD.size() - 1)]
	var gap := lerpf(8.0, 4.4, hard)
	var field := world.ground.field
	for i in int(lerpf(c[0], c[1], hard)):
		var z := z0 + _rng.randf() * CHUNK
		var l := lane(z)
		var x := l.x + _rng.randf_range(-0.96, 0.96) * l.y
		if absf(x - line(z)) < gap or busy.any(func(r: Rect2) -> bool: return r.has_point(Vector2(x, z))):
			continue
		var yaw := _rng.randf() * TAU
		if _rng.randf() < c[2]:
			var kind: int = [0, 0, 1, 1, 2, 2, 4, 5][_rng.randi() % 8]
			trees.append_array(PackedFloat32Array([x, field.height(x, z) - 0.12, z, _rng.randf_range(0.7, 1.15), yaw, kind]))
		else:
			var s := _rng.randf_range(0.6, 1.3)
			rocks.append_array(PackedFloat32Array([x, field.height(x, z) - 0.25 * s, z, s, yaw, _rng.randi() % 3]))


func _kicker(s: Dictionary, at: Vector3, things: Array) -> void:
	var kinds: Array = KICKERS[s.size]
	var f := {"t": kinds[_rng.randi() % kinds.size()], "x": at.x, "y": at.y, "z": at.z, "dx": s.dx, "dz": s.dz, "k": s.k, "look": "natural"}
	world.ground.add_feature(f)
	things.append(world.features.add_feature(f))
	if str(f.t).begins_with("kicker") and _rng.randf() < 0.7:
		var l: float = MapData.defs().shapes[f.t].L
		for i in 3:                              # an arc of cans to fly through
			var u := l + 6.0 + i * 7.0
			_can(Vector3(at.x + s.dx * u, 0.0, at.z + s.dz * u), [2.7, 3.5, 3.1][i] + l * 0.06, things)


func _rail(s: Dictionary, at: Vector3, things: Array) -> void:
	var kind: String = RAILS[_rng.randi() % RAILS.size()]
	var d: Dictionary = MapData.defs().rails[kind]
	var pts := []
	for q: Array in d.pts:
		pts.append([at.x + s.dx * q[0], at.y + s.k * q[0] + q[1], at.z + s.dz * q[0]])
	var r := {"t": kind, "x": at.x, "y": at.y, "z": at.z, "dx": s.dx, "dz": s.dz, "k": s.k, "p": pts, "half": d.half, "paint": _rng.randi() % 4}
	world.ground.add_rail(r)
	things.append(world.features.add_rail(r))
	var back: float = MapData.defs().shapes.kicker_xs.L + 0.9
	var f := {"t": "kicker_xs", "x": at.x - s.dx * back, "y": at.y - s.k * back, "z": at.z - s.dz * back, "dx": s.dx, "dz": s.dz, "k": s.k, "look": "park"}
	world.ground.add_feature(f)
	things.append(world.features.add_feature(f))


func _can(p: Vector3, up: float, things: Array) -> void:
	var c := Assets.instance("film_reel")
	c.position = Vector3(p.x, world.ground.height(p.x, p.z) + up, p.z)
	c.scale = Vector3.ONE * 1.25
	c.visibility_range_end = 380.0
	add_child(c)
	_cans.append(c)
	things.append(c)
