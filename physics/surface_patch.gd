class_name SurfacePatch
extends RefCounted
## One kicker, roller or pipe: an analytic height added on top of the terrain.
## Must match tools/mapgen/feature_defs.py height(), which the visible meshes are built from.

enum Kind { KICKER, ROLLER, PIPE }

var type := ""
var kind := Kind.KICKER
var pos := Vector3.ZERO
var dx := 0.0
var dz := 1.0
var slope := 0.0
var length := 1.0
var half := 1.0        ## half width of the flat part (for pipes: the coping)
var rise := 1.0
var power := 1.5
var berm := 1.0
var flat := 0.0        ## pipe: half width of the bottom
var radius := 1.0      ## pipe: transition radius
var deck := 0.0        ## pipe: width of the walkway on top
var taper := 1.0
var reach := 1.0       ## largest |v| with any height

## Results of eval().
var h := 0.0
var gx := 0.0          ## d(height)/dx in world space
var gz := 0.0
var fill := 0.0          ## 1 on a ramp: its own base plane replaces whatever the snow does underneath
var base := 0.0          ## height of that plane at (x, z)
var u := 0.0
var v := 0.0


static func from_json(f: Dictionary) -> SurfacePatch:
	var s := SurfacePatch.new()
	var d: Dictionary = MapData.defs().shapes[f.t]
	s.type = f.t
	s.pos = Vector3(f.x, f.y, f.z)
	s.dx = f.dx
	s.dz = f.dz
	s.slope = f.k
	s.length = d.L
	s.rise = d.H
	s.berm = d.berm
	match d.kind:
		"kicker":
			s.kind = Kind.KICKER
			s.half = d.W * 0.5
			s.power = d.p
			s.reach = s.half + s.berm
		"roller":
			s.kind = Kind.ROLLER
			s.half = d.W * 0.5
			s.reach = s.half + s.berm
		"pipe":
			s.kind = Kind.PIPE
			s.flat = d.F
			s.radius = d.R
			s.deck = d.deck
			s.taper = d.taper
			s.half = d.F + sqrt(maxf(0.0, d.R * d.R - (d.R - d.H) * (d.R - d.H)))
			s.reach = s.half + s.deck + s.berm
	return s


## Fills h/gx/gz for a world position. Returns false outside the footprint.
func eval(x: float, z: float) -> bool:
	var rx := x - pos.x
	var rz := z - pos.z
	u = rx * dx + rz * dz
	if u < 0.0 or u > length:
		return false
	v = rz * dx - rx * dz
	var a := absf(v)
	if a >= reach:
		return false
	var hu := 0.0
	var hv := 0.0
	if kind == Kind.PIPE:
		var ta := clampf(u / taper, 0.0, 1.0)
		var tb := clampf((u - length + 5.0) / 5.0, 0.0, 1.0)
		var sa := ta * ta * (3.0 - 2.0 * ta)
		var sb := 1.0 - tb * tb * (3.0 - 2.0 * tb)
		var tap := sa * sb
		if a <= flat:
			h = 0.0
		elif a < half:
			var q := a - flat
			var c := sqrt(maxf(radius * radius - q * q, 0.0001))
			h = radius - c
			hv = q / c
		elif a <= half + deck:
			h = rise
		else:
			var t := (a - half - deck) / berm
			h = rise * (1.0 - t * t * (3.0 - 2.0 * t))
			hv = -rise * 6.0 * t * (1.0 - t) / berm
		hu = h * (6.0 * ta * (1.0 - ta) / taper * sb - 6.0 * tb * (1.0 - tb) / 5.0 * sa)
		h *= tap
		hv *= tap
		fill = 0.0
	else:
		var side := 1.0
		var dside := 0.0
		if a > half:
			var t := (a - half) / berm
			side = 1.0 - t * t * (3.0 - 2.0 * t)
			dside = -6.0 * t * (1.0 - t) / berm
		if kind == Kind.KICKER:
			var q := u / length
			var p := pow(q, power)
			h = rise * p * side
			hu = rise * power * p / maxf(u, 0.05) * side
			hv = rise * p * dside
			fill = side
			base = pos.y + slope * u
		else:
			fill = 0.0
			var w := PI * u / length
			var sn := sin(w)
			h = rise * sn * sn * side
			hu = rise * PI / length * sin(2.0 * w) * side
			hv = rise * sn * sn * dside
	if v < 0.0:
		hv = -hv
	gx = hu * dx - hv * dz
	gz = hu * dz + hv * dx
	return true
