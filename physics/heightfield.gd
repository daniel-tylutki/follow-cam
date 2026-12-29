class_name Heightfield
extends RefCounted
## Smooth, exact sampling of the baked terrain grid.
##
## Uses Catmull-Rom bicubic interpolation: it passes through every grid vertex (so the rider touches the rendered
## mesh) and has continuous slope (so skiing across triangle edges is perfectly smooth).
## With `period` > 0 the field repeats downhill, dropping by `period_drop` each lap: that is the endless mode.

var data := PackedFloat32Array()
var nx := 0
var nz := 0
var cell := 2.0
var x0 := 0.0
var z0 := 0.0
var period := 0.0
var period_drop := 0.0
var _start := 0.0                   ## where lap 0 begins

## Results of the last sample() call.
var h := 0.0
var dhdx := 0.0
var dhdz := 0.0


func setup(map: MapData) -> void:
	data = map.heights
	nx = map.nx
	nz = map.nz
	cell = map.cell
	x0 = map.x0
	z0 = map.z0
	period = float(map.info.get("period", 0.0))
	period_drop = float(map.info.get("period_drop", 0.0))
	_start = z0
	if period > 0.0:
		_wrap()


## Repeats one row before and two after the lap, so the smooth interpolation runs straight across the seam.
func _wrap() -> void:
	var rows := nz - 1                          # the last baked row is the first one of the next lap
	var out := PackedFloat32Array()
	for j in [rows - 1]:
		for i in nx:
			out.append(data[j * nx + i] + period_drop)
	out.append_array(data)
	for j in [1, 2]:
		for i in nx:
			out.append(data[j * nx + i] - period_drop)
	data = out
	nz += 3
	z0 -= cell


## Evaluates height and gradient at world x, z; read the results from h, dhdx, dhdz.
func sample(x: float, z: float) -> void:
	var lap := 0.0
	if period > 0.0:
		lap = floorf((z - _start) / period)
		z -= lap * period
	var gx := clampf((x - x0) / cell, 1.0, nx - 2.001)
	var gz := clampf((z - z0) / cell, 1.0, nz - 2.001)
	var i := int(gx)
	var j := int(gz)
	var t := gx - i
	var s := gz - j
	var t2 := t * t
	var t3 := t2 * t
	var a0 := 0.5 * (-t3 + 2.0 * t2 - t)
	var a1 := 0.5 * (3.0 * t3 - 5.0 * t2 + 2.0)
	var a2 := 0.5 * (-3.0 * t3 + 4.0 * t2 + t)
	var a3 := 0.5 * (t3 - t2)
	var b0 := 0.5 * (-3.0 * t2 + 4.0 * t - 1.0)
	var b1 := 0.5 * (9.0 * t2 - 10.0 * t)
	var b2 := 0.5 * (-9.0 * t2 + 8.0 * t + 1.0)
	var b3 := 0.5 * (3.0 * t2 - 2.0 * t)
	var k := (j - 1) * nx + i - 1
	var d := data
	var p := d[k]
	var q := d[k + 1]
	var u := d[k + 2]
	var v := d[k + 3]
	var r0 := p * a0 + q * a1 + u * a2 + v * a3
	var g0 := p * b0 + q * b1 + u * b2 + v * b3
	k += nx
	p = d[k]
	q = d[k + 1]
	u = d[k + 2]
	v = d[k + 3]
	var r1 := p * a0 + q * a1 + u * a2 + v * a3
	var g1 := p * b0 + q * b1 + u * b2 + v * b3
	k += nx
	p = d[k]
	q = d[k + 1]
	u = d[k + 2]
	v = d[k + 3]
	var r2 := p * a0 + q * a1 + u * a2 + v * a3
	var g2 := p * b0 + q * b1 + u * b2 + v * b3
	k += nx
	p = d[k]
	q = d[k + 1]
	u = d[k + 2]
	v = d[k + 3]
	var r3 := p * a0 + q * a1 + u * a2 + v * a3
	var g3 := p * b0 + q * b1 + u * b2 + v * b3
	t2 = s * s
	t3 = t2 * s
	a0 = 0.5 * (-t3 + 2.0 * t2 - s)
	a1 = 0.5 * (3.0 * t3 - 5.0 * t2 + 2.0)
	a2 = 0.5 * (-3.0 * t3 + 4.0 * t2 + s)
	a3 = 0.5 * (t3 - t2)
	h = r0 * a0 + r1 * a1 + r2 * a2 + r3 * a3 - lap * period_drop
	dhdx = (g0 * a0 + g1 * a1 + g2 * a2 + g3 * a3) / cell
	dhdz = (r0 * 0.5 * (-3.0 * t2 + 4.0 * s - 1.0) + r1 * 0.5 * (9.0 * t2 - 10.0 * s)
			+ r2 * 0.5 * (-9.0 * t2 + 8.0 * s + 1.0) + r3 * 0.5 * (3.0 * t2 - 2.0 * s)) / cell


## Cheap bilinear height for cameras, particles and placement.
func height(x: float, z: float) -> float:
	var lap := 0.0
	if period > 0.0:
		lap = floorf((z - _start) / period)
		z -= lap * period
	var gx := clampf((x - x0) / cell, 0.0, nx - 1.001)
	var gz := clampf((z - z0) / cell, 0.0, nz - 1.001)
	var i := int(gx)
	var j := int(gz)
	var t := gx - i
	var s := gz - j
	var k := j * nx + i
	var a := data[k] + (data[k + 1] - data[k]) * t
	k += nx
	var b := data[k] + (data[k + 1] - data[k]) * t
	return a + (b - a) * s - lap * period_drop


## Height of the drawn low-poly facet at (x, z): what trails, shadows and markers should sit on.
func facet(x: float, z: float) -> float:
	var lap := 0.0
	if period > 0.0:
		lap = floorf((z - _start) / period)
		z -= lap * period
	var gx := clampf((x - x0) / cell, 0.0, nx - 1.001)
	var gz := clampf((z - z0) / cell, 0.0, nz - 1.001)
	var i := int(gx)
	var j := int(gz)
	var t := gx - i
	var s := gz - j
	var k := j * nx + i
	var a := data[k]
	var d := data[k + nx + 1]
	var y := 0.0
	if t > s:
		var b := data[k + 1]
		y = a + t * (b - a) + s * (d - b)
	else:
		var c := data[k + nx]
		y = a + s * (c - a) + t * (d - c)
	return y - lap * period_drop
