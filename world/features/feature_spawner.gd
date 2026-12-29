class_name FeatureSpawner
extends Node3D
## Places the visible models for kickers, pipes, rails, buildings and props listed in the map JSON.
## The physics reads the same JSON through Ground, so visuals and collision cannot drift apart.

const PAINTS := ["ff5a4e", "17b8b0", "ffd166", "2f7df6", "f0488d", "b6ff5c"]
const BANNER_TINTS := ["2f7df6", "ff5a4e", "ffd166", "17b8b0"]


func setup(map: MapData) -> void:
	name = "Features"
	for f in map.info.features:
		add_feature(f)
	for r in map.info.rails:
		add_rail(r)
	var i := 0
	for p in map.info.props:
		var b := Basis(Vector3.UP, deg_to_rad(p.yaw)).scaled(Vector3.ONE * p.s)
		b.z.y = -p.get("k", 0.0) * p.s
		var tint := Color(BANNER_TINTS[i % 4]) if p.m == "banner" else Color(PAINTS[i % PAINTS.size()])
		_place(p.m, Transform3D(b, Vector3(p.x, p.y, p.z)), 0.0, tint)
		i += 1


func add_feature(f: Dictionary) -> MeshInstance3D:
	return _place(f.t + "_" + f.look if Assets.has_model(f.t + "_" + f.look) else f.t + "_park", sheared(f), 900.0)


func add_rail(r: Dictionary) -> MeshInstance3D:
	return _place(r.t, sheared(r), 900.0 if r.t in ["trestle", "wreck"] else 420.0, Color(PAINTS[int(r.paint) % PAINTS.size()]))


## Local frame of a feature: -Z runs along (dx, dz) and follows the slope k, +X is to the right, Y stays vertical.
static func sheared(f: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3(-f.dz, 0, f.dx), Vector3.UP, Vector3(-f.dx, -f.k, -f.dz)), Vector3(f.x, f.y, f.z))


func _place(model: String, xf: Transform3D, view_dist := 0.0, tint := Color.WHITE) -> MeshInstance3D:
	var mi := Assets.instance(model)
	if mi.mesh == null:
		return null
	mi.transform = xf
	var size := mi.mesh.get_aabb().size.length()
	if view_dist <= 0.0:
		view_dist = clampf(size * 75.0, 160.0, 2200.0)
	mi.visibility_range_end = view_dist + size
	if size < 2.2:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if tint != Color.WHITE:
		mi.set_instance_shader_parameter("tint", tint)
	add_child(mi)
	return mi
