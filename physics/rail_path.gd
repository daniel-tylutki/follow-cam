class_name RailPath
extends RefCounted
## A polyline you can grind: park rails, boxes, logs, fences, roof ridges, the mine trestle.

var type := "rail"
var label := "Rail"
var pts := PackedVector3Array()
var cum := PackedFloat32Array()
var length := 0.0
var half := 0.0               ## rideable half width; 0 for a round rail
var chunk := 0

## Results of closest() and at().
var s := 0.0
var point := Vector3.ZERO
var dir := Vector3.FORWARD

const LABELS := {
	"rail_flat": "Rail", "rail_long": "Long Rail", "rail_kink": "Kink Rail", "rail_rainbow": "Rainbow Rail", "box_flat": "Box", "box_wide": "Wide Box",
	"box_arch": "Rainbow Box", "log": "Log", "log_long": "Fallen Pine", "handrail": "Handrail", "trestle": "Trestle", "chalet_a": "Chalet Ridge",
	"chalet_b": "Chalet Ridge", "lodge": "Lodge Ridge", "patrol_hut": "Patrol Hut", "mine": "Mine Roof", "container": "Container", "bridge": "Bridge Rail",
	"fence": "Fence", "bench": "Bench", "picnic_table": "Picnic Table", "dock": "Dock Edge", "ski_rack": "Ski Rack",
	"wreck": "Mail Plane", "bus": "Bus", "ledge": "Ledge",
}


static func make(kind: String, points: PackedVector3Array, half_width: float) -> RailPath:
	var r := RailPath.new()
	r.type = kind
	r.label = LABELS.get(kind, "Rail")
	r.pts = points
	r.half = half_width
	r.cum.append(0.0)
	for i in range(1, points.size()):
		r.length += points[i].distance_to(points[i - 1])
		r.cum.append(r.length)
	return r


func closest(p: Vector3) -> float:
	var best := INF
	for i in pts.size() - 1:
		var a := pts[i]
		var ab := pts[i + 1] - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var q := a + ab * t
		var d := p.distance_squared_to(q)
		if d < best:
			best = d
			point = q
			dir = ab.normalized()
			s = cum[i] + ab.length() * t
	return sqrt(best)


func at(dist: float) -> void:
	s = clampf(dist, 0.0, length)
	var i := 0
	while i < pts.size() - 2 and s > cum[i + 1]:
		i += 1
	var ab := pts[i + 1] - pts[i]
	dir = ab.normalized()
	point = pts[i] + dir * (s - cum[i])
