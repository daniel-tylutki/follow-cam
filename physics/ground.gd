class_name Ground
extends RefCounted
## Everything the rider can touch: terrain, park features, roofs, rails, trees, rocks and posts.
## Pure data and maths, so the same code drives the player, the test bot and headless checks.

const CELL := 32.0             ## grid for patches, platforms and rails
const OB_CELL := 6.0           ## grid for obstacles
const OB_REACH := 2.3          ## obstacles are found when the rider is this close to their surface
const KEY := 1048576

enum Surface { PISTE, POWDER, ICE, ROCK, ROOF, METAL }

var field: Heightfield
var map: MapData
var half_width := 1000.0

## Results of sample(). Everybody on the mountain shares this object, so read them right after asking.
var h := 0.0
var n := Vector3.UP
var patch: SurfacePatch = null
var platform: Platform = null

var _patches := {}
var _platforms := {}
var _rails := {}
var _obstacles := {}
# obstacles as parallel arrays: x, z, base y, radius, top y, kind (0 tree, 1 rock, 2 post)
var ob_x := PackedFloat32Array()
var ob_z := PackedFloat32Array()
var ob_y := PackedFloat32Array()
var ob_r := PackedFloat32Array()
var ob_top := PackedFloat32Array()
var ob_kind := PackedByteArray()


static func key(x: float, z: float, cell: float) -> int:
	return floori(x / cell) * KEY + floori(z / cell)


func setup(map_data: MapData, heightfield: Heightfield) -> void:
	map = map_data
	field = heightfield
	half_width = map.info.size[0] * 0.5
	if field.period == 0.0:                     # the endless valley deals its own, chunk by chunk
		add_scatter(map.trees, map.rocks)
	for f in map.info.features:
		add_feature(f)
	for r in map.info.rails:
		add_rail(r)
	for p in map.info.props:
		add_prop(p)
	for q in map.info.get("blocks", []):       # solid parts of things that are rails to the rest of the game
		add_obstacle(q[0], q[1], q[2], q[3], q[4], 2)
	for l in map.info.lifts:
		for q in l.p:
			add_obstacle(q[0], q[1], q[2], 0.55, 12.0, 2)


# --- building ------------------------------------------------------------------------------------------------
func _put(grid: Dictionary, x0: float, x1: float, z0: float, z1: float, item: Variant) -> void:
	for i in range(floori(x0 / CELL), floori(x1 / CELL) + 1):
		for j in range(floori(z0 / CELL), floori(z1 / CELL) + 1):
			var k := i * KEY + j
			if not grid.has(k):
				grid[k] = []
			grid[k].append(item)


func add_feature(f: Dictionary) -> SurfacePatch:
	var s := SurfacePatch.from_json(f)
	var c := Vector2(s.pos.x, s.pos.z)
	var d := Vector2(s.dx, s.dz)
	var r := Vector2(-s.dz, s.dx)
	var box := Rect2(c + r * s.reach, Vector2.ZERO)
	for q in [c - r * s.reach, c + d * s.length + r * s.reach, c + d * s.length - r * s.reach]:
		box = box.expand(q)
	_put(_patches, box.position.x, box.end.x, box.position.y, box.end.y, s)
	return s


func add_rail(r: Dictionary) -> RailPath:
	var pts := PackedVector3Array()
	for q in r.p:
		pts.append(Vector3(q[0], q[1], q[2]))
	return _add_path(RailPath.make(r.t, pts, r.half))


func _add_path(rail: RailPath) -> RailPath:
	var box := AABB(rail.pts[0], Vector3.ZERO)
	for q in rail.pts:
		box = box.expand(q)
	box = box.grow(2.5)
	_put(_rails, box.position.x, box.end.x, box.position.z, box.end.z, rail)
	return rail


func add_prop(p: Dictionary) -> void:
	var d: Dictionary = MapData.defs().props.get(p.m, {})
	var yaw := deg_to_rad(p.yaw)
	var b := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * p.s)
	b.z.y = -p.get("k", 0.0) * p.s             # follows the slope, exactly like FeatureSpawner draws it
	var o := Vector3(p.x, p.y, p.z)
	if d.has("plat"):
		var q := Platform.from_prop(p, d.plat)
		var r := Vector2(q.hw, q.hl).length() + 1.0
		_put(_platforms, p.x - r, p.x + r, p.z - r, p.z + r, q)
	for c in d.get("cyls", []):
		var w := o + b * Vector3(c[0], 0, c[1])
		add_obstacle(w.x, w.y, w.z, c[2] * p.s, c[3] * p.s, 2)
	for line in d.get("rails", []):
		var pts := PackedVector3Array()
		for q in line:
			pts.append(o + b * Vector3(q[0], q[1], q[2]))
		_add_path(RailPath.make(p.m, pts, 0.0))


func add_scatter(trees: PackedFloat32Array, rocks: PackedFloat32Array) -> void:
	var d := MapData.defs()
	var tr := PackedFloat32Array()
	var th := PackedFloat32Array()
	for t in d.tree_ids:
		tr.append(d.trees[t].r)
		th.append(d.trees[t].h)
	for k in range(0, trees.size(), 6):
		var t := int(trees[k + 5])
		var s := trees[k + 3]
		add_obstacle(trees[k], trees[k + 1], trees[k + 2], tr[t] * s, th[t] * s * 0.86, 0)
	var rr := PackedFloat32Array()
	var rh := PackedFloat32Array()
	for t in d.rock_ids:
		rr.append(d.rocks[t].r)
		rh.append(d.rocks[t].h)
	for k in range(0, rocks.size(), 6):
		var t := int(rocks[k + 5])
		var s := rocks[k + 3]
		add_obstacle(rocks[k], rocks[k + 1], rocks[k + 2], rr[t] * s * 0.86, rh[t] * s, 1)


func add_obstacle(x: float, y: float, z: float, r: float, height: float, kind: int) -> void:
	var id := ob_x.size()
	ob_x.append(x)
	ob_z.append(z)
	ob_y.append(y)
	ob_r.append(r)
	ob_top.append(y + height)
	ob_kind.append(kind)
	var e := r + OB_REACH
	for i in range(floori((x - e) / OB_CELL), floori((x + e) / OB_CELL) + 1):
		for j in range(floori((z - e) / OB_CELL), floori((z + e) / OB_CELL) + 1):
			var k := i * KEY + j
			var cell = _obstacles.get(k)
			if cell == null:
				_obstacles[k] = PackedInt32Array([id])
			else:
				cell.append(id)


## Forgets everything uphill of z (endless mode drops what is behind the rider).
func forget_before(z: float) -> void:
	for grid: Dictionary in [_patches, _platforms, _rails]:
		for k: int in grid.keys():
			if _row(k) * CELL + CELL < z:
				grid.erase(k)
	for k: int in _obstacles.keys():
		if _row(k) * OB_CELL + OB_CELL < z:
			_obstacles.erase(k)


static func _row(k: int) -> int:
	return posmod(k + KEY / 2, KEY) - KEY / 2


# --- queries -------------------------------------------------------------------------------------------------
## Height and normal of the surface under (x, z). `y_ref` is the rider's height: roofs only count from above.
func sample(x: float, z: float, y_ref: float) -> void:
	field.sample(x, z)
	h = field.h
	var gx := field.dhdx
	var gz := field.dhdz
	patch = null
	platform = null
	var k := floori(x / CELL) * KEY + floori(z / CELL)
	var list = _patches.get(k)
	if list != null:
		for s: SurfacePatch in list:
			if s.eval(x, z):
				if s.fill > 0.0:
					h = lerpf(h, s.base, s.fill)
					gx = lerpf(gx, s.slope * s.dx, s.fill)
					gz = lerpf(gz, s.slope * s.dz, s.fill)
				h += s.h
				gx += s.gx
				gz += s.gz
				patch = s
	list = _platforms.get(k)
	if list != null:
		for q: Platform in list:
			if q.eval(x, z) and q.h > h and y_ref > q.h - 0.75:
				h = q.h
				gx = q.gx
				gz = q.gz
				platform = q
	n = Vector3(-gx, 1.0, -gz).normalized()


## Height only; cheaper, for predictions, cameras and particles.
func height(x: float, z: float, y_ref := INF) -> float:
	return _top(x, z, y_ref, field.height(x, z))


## Height of what is actually drawn at (x, z).
func drawn_height(x: float, z: float, y_ref := INF) -> float:
	return _top(x, z, y_ref, field.facet(x, z))


## Puts ramps and roofs on top of the bare terrain height `y`.
func _top(x: float, z: float, y_ref: float, y: float) -> float:
	var k := floori(x / CELL) * KEY + floori(z / CELL)
	var list = _patches.get(k)
	if list != null:
		for s: SurfacePatch in list:
			if s.eval(x, z):
				y = lerpf(y, s.base, s.fill) + s.h
	list = _platforms.get(k)
	if list != null:
		for q: Platform in list:
			if q.eval(x, z) and q.h > y and y_ref > q.h - 0.75:
				y = q.h
	return y


## Kind of snow at (x, z), which must be the spot sample() was just called for.
func surface_at(x: float, z: float) -> Surface:
	if platform != null:
		return Surface.ROOF if platform.snow else Surface.METAL
	var u := (x - map.x0) / map.cell * 0.5
	var v := (z - map.z0)
	if field.period > 0.0:
		v = fposmod(v, field.period)
	v = v / map.cell * 0.5
	var i := clampi(int(u + 0.5), 0, map.sw - 1)
	var j := clampi(int(v + 0.5), 0, map.sh - 1)
	var o := (j * map.sw + i) * 4
	if map.splat[o + 2] > 120:
		return Surface.ICE
	if map.splat[o] > 120 or patch != null:
		return Surface.PISTE
	if map.splat[o + 1] > 150 and n.y < 0.80:
		return Surface.ROCK
	return Surface.POWDER


func obstacles_near(x: float, z: float) -> PackedInt32Array:
	var c = _obstacles.get(floori(x / OB_CELL) * KEY + floori(z / OB_CELL))
	return c if c != null else PackedInt32Array()


func platforms_near(x: float, z: float) -> Array:
	return _platforms.get(floori(x / CELL) * KEY + floori(z / CELL), [])


func rails_near(x: float, z: float) -> Array:
	return _rails.get(floori(x / CELL) * KEY + floori(z / CELL), [])
