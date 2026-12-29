class_name TerrainRenderer
extends Node3D
## Draws the heightmap as a quadtree of patches (CDLOD). All patches share two grid meshes and one material;
## the vertex shader does the displacement and the geomorphing between levels of detail.

const GRID := 32              ## quads per patch side
const REFRESH_DIST := 5.0     ## camera travel before the patch set is rebuilt

var material := ShaderMaterial.new()
var range0 := 190.0           ## how far the finest level reaches, in metres (graphics quality)
var levels := 5
var _map: MapData
var _full: ArrayMesh
var _quarter: ArrayMesh
var _pool: Array[MeshInstance3D] = []
var _used := 0
var _last := Vector3(INF, INF, INF)
var _lo: Array[PackedFloat32Array] = []
var _hi: Array[PackedFloat32Array] = []
var _period := 0.0
var _drop := 0.0


func setup(map: MapData, period := 0.0, period_drop := 0.0) -> void:
	_map = map
	_period = period
	_drop = period_drop
	material.shader = load("res://shaders/terrain.gdshader")
	Assets.track(material)
	material.set_shader_parameter("height_tex", map.height_texture())
	material.set_shader_parameter("splat_tex", map.splat_texture())
	var lane := map.lane_texture()
	material.set_shader_parameter("lane_tex", lane)
	# everything that stands on the snow is lit by the same lamp pools
	var texel := map.cell * 2.0
	Assets.set_environment({"pool_tex": lane, "pool_map": Vector4(map.x0 - texel * 0.5, map.z0 - texel * 0.5, 1.0 / (texel * map.sw), 1.0 / (texel * map.sh))})
	material.set_shader_parameter("origin", Vector2(map.x0, map.z0))
	material.set_shader_parameter("cell", map.cell)
	material.set_shader_parameter("grid_size", Vector2i(map.nx, map.nz))
	material.set_shader_parameter("wrap_z", period > 0.0)
	material.set_shader_parameter("period_drop", period_drop)
	levels = 1
	while levels < 5 and map.blocks_x % (1 << levels) == 0 and map.blocks_z % (1 << levels) == 0:
		levels += 1
	material.set_shader_parameter("max_step", 1 << (levels - 1))
	_full = _grid_mesh(GRID)
	_quarter = _grid_mesh(GRID / 2)
	_build_bounds()


func set_quality(finest_range: float) -> void:
	range0 = finest_range
	_last = Vector3(INF, INF, INF)


func _grid_mesh(n: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in n + 1:
		for i in n + 1:
			v.append(Vector3(i, 0, j))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			# the diagonal runs a -> d; the shader's geomorph relies on this
			idx.append_array([a, a + 1, a + n + 2, a, a + n + 2, a + n + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.surface_set_material(0, material)
	return m


## Min/max pyramid used for frustum culling boxes.
func _build_bounds() -> void:
	_lo = [_map.block_min]
	_hi = [_map.block_max]
	var w := _map.blocks_x
	var h := _map.blocks_z
	for l in range(1, levels):
		var pw := w
		w = w / 2
		h = h / 2
		var lo := PackedFloat32Array()
		var hi := PackedFloat32Array()
		lo.resize(w * h)
		hi.resize(w * h)
		for j in h:
			for i in w:
				var a := j * 2 * pw + i * 2
				var b := a + pw
				lo[j * w + i] = minf(minf(_lo[l - 1][a], _lo[l - 1][a + 1]), minf(_lo[l - 1][b], _lo[l - 1][b + 1]))
				hi[j * w + i] = maxf(maxf(_hi[l - 1][a], _hi[l - 1][a + 1]), maxf(_hi[l - 1][b], _hi[l - 1][b + 1]))
		_lo.append(lo)
		_hi.append(hi)


## Call every frame with the camera position; cheap unless the camera has moved a few metres.
func update_view(cam: Vector3) -> void:
	if Vector2(cam.x - _last.x, cam.z - _last.z).length_squared() < REFRESH_DIST * REFRESH_DIST:
		return
	_last = cam
	material.set_shader_parameter("lod_center", Vector2(cam.x, cam.z))
	material.set_shader_parameter("lod_range0", range0)
	_used = 0
	var top := levels - 1
	var size := GRID * _map.cell * (1 << top)
	var cols := _map.blocks_x >> top
	var rows := _map.blocks_z >> top
	var j0 := 0
	var j1 := rows
	if _period > 0.0:
		j0 = int(floorf((cam.z - _map.z0 - 700.0) / size))
		j1 = int(floorf((cam.z - _map.z0 + 2600.0) / size)) + 1
	for j in range(j0, j1):
		for i in cols:
			if not _select(i, j, top, cam):
				_add(i, j, top, _full, _map.x0 + i * size, _map.z0 + j * size)
	for k in range(_used, _pool.size()):
		_pool[k].visible = false


func _select(i: int, j: int, l: int, cam: Vector3) -> bool:
	var size := GRID * _map.cell * (1 << l)
	var x := _map.x0 + i * size
	var z := _map.z0 + j * size
	var dx := maxf(maxf(x - cam.x, cam.x - x - size), 0.0)
	var dz := maxf(maxf(z - cam.z, cam.z - z - size), 0.0)
	var d2 := dx * dx + dz * dz
	var r := range0 * (1 << l)
	if d2 > r * r and l < levels - 1:
		return false
	if l == 0:
		_add(i, j, 0, _full, x, z)
		return true
	if d2 > r * r * 0.25:
		_add(i, j, l, _full, x, z)
		return true
	var half := size * 0.5
	for cj in 2:
		for ci in 2:
			if not _select(i * 2 + ci, j * 2 + cj, l - 1, cam):
				_add(i, j, l, _quarter, x + ci * half, z + cj * half)
	return true


func _add(i: int, j: int, l: int, mesh: ArrayMesh, x: float, z: float) -> void:
	var mi: MeshInstance3D
	if _used < _pool.size():
		mi = _pool[_used]
	else:
		mi = MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mi)
		_pool.append(mi)
	_used += 1
	var s := _map.cell * (1 << l)
	var w := _map.blocks_x >> l
	var h := _map.blocks_z >> l
	var drop := 0.0
	if _period > 0.0:
		var lap := int(floorf(float(j) / h))
		drop = lap * _drop
		j -= lap * h
	var lo := _lo[l][j * w + i] - drop
	var hi := _hi[l][j * w + i] - drop
	var n := GRID if mesh == _full else GRID / 2
	mi.mesh = mesh
	mi.custom_aabb = AABB(Vector3(0, lo - 2.0, 0), Vector3(n, hi - lo + 4.0, n))
	mi.transform = Transform3D(Basis(Vector3(s, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, s)), Vector3(x, 0, z))
	mi.visible = true
