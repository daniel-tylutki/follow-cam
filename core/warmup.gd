class_name Warmup
extends RefCounted
## Draws one example of everything, wherever it stands, so the graphics driver compiles its shaders behind the
## loading screen instead of in the middle of the first jump.


## `step` is awaited with 0..1 after each new kind of object; it should let one frame be drawn.
static func run(root: Node, step: Callable) -> void:
	var kinds := {}
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var key := _kind(n)
		if key != "" and not kinds.has(key):
			kinds[key] = n
	var done := 0
	for key: String in kinds:
		var g: GeometryInstance3D = kinds[key]
		var was := [g.visible, g.custom_aabb, g.visibility_range_end]
		g.visible = true
		g.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)     # never culled
		g.visibility_range_end = 0.0
		done += 1
		await step.call(float(done) / kinds.size())
		if is_instance_valid(g):
			g.visible = was[0]
			g.custom_aabb = was[1]
			g.visibility_range_end = was[2]


## Objects of one kind share all their shader programs.
static func _kind(g: GeometryInstance3D) -> String:
	var many := g is MultiMeshInstance3D
	var mesh: Mesh = null
	if many and (g as MultiMeshInstance3D).multimesh:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	elif g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	if mesh == null:
		return ""
	var out := "%s %d" % [many, g.cast_shadow]
	for i in mesh.get_surface_count():
		var m := g.material_override if g.material_override else mesh.surface_get_material(i)
		if m == null and g is MeshInstance3D:
			m = (g as MeshInstance3D).get_active_material(i)
		if m == null:
			push_warning("%s has a surface without a material" % g.get_path())
		elif m is ShaderMaterial:
			out += " " + (m as ShaderMaterial).shader.resource_path
		else:
			out += " " + m.get_class()
	return out
