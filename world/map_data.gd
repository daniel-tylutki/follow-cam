class_name MapData
extends RefCounted
## Decoded contents of one baked map (see tools/mapgen). Pure data: no nodes, safe to use from headless tests.

const DIR := "res://world/maps/data/"

static var _defs: Dictionary = {}

var id := ""
var info: Dictionary = {}          ## the whole placement JSON
var nx := 0
var nz := 0
var cell := 2.0
var x0 := 0.0
var z0 := 0.0
var heights := PackedFloat32Array()
var block_min := PackedFloat32Array()  ## min/max height per 64 m block, for culling
var block_max := PackedFloat32Array()
var blocks_x := 0
var blocks_z := 0
var splat := PackedByteArray()     ## RGBA8: groomed, rock, ice, shade
var lane := PackedByteArray()      ## RG16F: signed distance to the run centre, light pools
var sw := 0
var sh := 0
var trees := PackedFloat32Array()  ## x, y, z, scale, yaw, type
var rocks := PackedFloat32Array()


## Shape, rail and prop definitions shared with the Blender builders.
static func defs() -> Dictionary:
	if _defs.is_empty():
		_defs = JSON.parse_string(FileAccess.get_file_as_string(DIR + "defs.json"))
	return _defs


## Loads a map. If `tick` is given it is awaited now and then with a 0..1 progress so the page stays responsive.
static func load_map(map_id: String, tick := Callable()) -> MapData:
	var m := MapData.new()
	m.id = map_id
	m.info = JSON.parse_string(FileAccess.get_file_as_string(DIR + map_id + ".json"))
	Perf.stage("placements read")
	await m._read_heights(tick)
	Perf.stage("heights read")
	m._read_splat()
	m._read_scatter()
	Perf.stage("splat and scatter read")
	return m


## Opens a data file and skips its four-letter tag. (Not inside assert(): release builds drop those completely.)
func _open(ending: String, tag: String) -> FileAccess:
	var f := FileAccess.open(DIR + id + ending, FileAccess.READ)
	var got := f.get_buffer(4).get_string_from_ascii()
	if got != tag:
		push_error("%s%s is not a %s file (found '%s')" % [id, ending, tag, got])
	return f


func _read_heights(tick: Callable) -> void:
	var f := _open(".height.bin", "FCH1")
	nx = f.get_32()
	nz = f.get_32()
	cell = f.get_float()
	x0 = f.get_float()
	z0 = f.get_float()
	var base := f.get_32()
	if base >= 0x80000000:
		base -= 0x100000000
	var raw_size := f.get_32()
	var raw := f.get_buffer(f.get_32()).decompress(raw_size, FileAccess.COMPRESSION_DEFLATE)
	var n := nx * nz
	blocks_x = (nx - 1) / 32
	blocks_z = (nz - 1) / 32
	var mm := raw.slice(n * 4).to_float32_array()
	block_min.resize(blocks_x * blocks_z)
	block_max.resize(blocks_x * blocks_z)
	for i in blocks_x * blocks_z:
		block_min[i] = mm[i * 2]
		block_max[i] = mm[i * 2 + 1]
	# Undo the 2D prediction: the running sum of residuals along a row is its difference to the row above.
	var r := raw.slice(0, n * 4).to_int32_array()
	var h := PackedFloat32Array()
	h.resize(n)
	var q := 1.0 / 256.0
	var b := base * q
	var acc := 0
	for i in nx:
		acc += r[i]
		h[i] = b + acc * q
	var k := nx
	for j in range(1, nz):
		acc = 0
		for i in nx:
			acc += r[k]
			h[k] = h[k - nx] + acc * q
			k += 1
		if tick.is_valid() and j % 160 == 0:
			await tick.call(float(j) / nz)
	heights = h


func _read_splat() -> void:
	var f := _open(".splat.bin", "FCS1")
	sw = f.get_32()
	sh = f.get_32()
	var raw_size := f.get_32()
	var raw := f.get_buffer(f.get_32()).decompress(raw_size, FileAccess.COMPRESSION_DEFLATE)
	splat = raw.slice(0, sw * sh * 4)
	lane = raw.slice(sw * sh * 4)


func _read_scatter() -> void:
	var f := _open(".scatter.bin", "FCT1")
	var nt := f.get_32()
	var _nr := f.get_32()
	var raw_size := f.get_32()
	if raw_size == 0:
		return
	var raw := f.get_buffer(f.get_32()).decompress(raw_size, FileAccess.COMPRESSION_DEFLATE).to_float32_array()
	trees = raw.slice(0, nt * 6)
	rocks = raw.slice(nt * 6)


func height_texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(nx, nz, false, Image.FORMAT_RF, heights.to_byte_array()))


func splat_texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(sw, sh, false, Image.FORMAT_RGBA8, splat))


func lane_texture() -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(sw, sh, false, Image.FORMAT_RGH, lane))


func run(run_id: String) -> Dictionary:
	for r in info.runs:
		if r.id == run_id:
			return r
	return {}


func spawn(spawn_id: String) -> Dictionary:
	for s in info.spawns:
		if s.id == spawn_id:
			return s
	return info.spawns[0]
