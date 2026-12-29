class_name Platform
extends RefCounted
## A roof, deck or container top: rideable from above and, when solid, a wall from the side.

var type := ""
var pos := Vector3.ZERO
var ax := Vector2.RIGHT       ## world direction of local +X (x, z)
var az := Vector2.DOWN        ## world direction of local +Z
var hw := 1.0
var hl := 1.0
var eave := 0.0
var ridge := 0.0
var tilt := 0.0               ## rise per metre along local -Z (things standing square on a slope)
var solid := true
var snow := true

var h := 0.0                  ## results of eval()
var gx := 0.0
var gz := 0.0
var lx := 0.0
var lz := 0.0


static func from_prop(p: Dictionary, d: Dictionary) -> Platform:
	var q := Platform.new()
	q.type = p.m
	q.pos = Vector3(p.x, p.y, p.z)
	var yaw := deg_to_rad(p.yaw)
	q.ax = Vector2(cos(yaw), -sin(yaw))
	q.az = Vector2(sin(yaw), cos(yaw))
	var s: float = p.s
	q.hw = d.hw * s
	q.hl = d.hl * s
	q.eave = d.eave * s
	q.ridge = d.ridge * s
	q.tilt = p.get("k", 0.0)
	q.solid = d.solid
	q.snow = not (p.m in ["container", "groomer"])
	return q


## Surface height and slope at world x, z; false when outside the footprint.
func eval(x: float, z: float) -> bool:
	var rx := x - pos.x
	var rz := z - pos.z
	lx = rx * ax.x + rz * ax.y
	lz = rx * az.x + rz * az.y
	if absf(lx) > hw or absf(lz) > hl:
		return false
	var k := (ridge - eave) / hw
	h = pos.y + ridge - k * absf(lx) - tilt * lz
	var g := -k * signf(lx)
	gx = g * ax.x - tilt * az.x
	gz = g * ax.y - tilt * az.y
	return true


## Highest point of the wall next to the last evaluated spot, even just outside the footprint.
func top() -> float:
	return pos.y + ridge - tilt * clampf(lz, -hl, hl)


## Pushes a point (radius r) out of the walls. Returns the outward normal, or zero when not touching.
func push_out(p: Vector3, r: float) -> Vector3:
	if not solid:
		return Vector3.ZERO
	var rx := p.x - pos.x
	var rz := p.z - pos.z
	var x := rx * ax.x + rz * ax.y
	var z := rx * az.x + rz * az.y
	# walls stand in from the eaves a little
	var w := hw - 0.55 + r
	var l := hl - 0.55 + r
	if absf(x) >= w or absf(z) >= l:
		return Vector3.ZERO
	var px := w - absf(x)
	var pz := l - absf(z)
	var n := ax * signf(x) if px < pz else az * signf(z)
	depth = minf(px, pz)
	return Vector3(n.x, 0.0, n.y)


var depth := 0.0
