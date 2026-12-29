extends Node
## Autoload "Assets": loads Blender-made .glb models once and hands out meshes with the shared stylised materials.
##
## Every model uses baked vertex colours, so the whole world renders with a handful of materials and few state changes.

const MODEL_DIR := "res://assets/models/"

var prop_material: ShaderMaterial
var tree_material: ShaderMaterial
var glow_material: ShaderMaterial
var far_glow_material: ShaderMaterial      ## distant town lights: no fog, slight twinkle
var _meshes := {}
var _env := {}
var _env_materials: Array[ShaderMaterial] = []


func _init() -> void:
	prop_material = _shader_mat("res://shaders/prop.gdshader")
	tree_material = _shader_mat("res://shaders/tree.gdshader")
	glow_material = _shader_mat("res://shaders/glow.gdshader")
	far_glow_material = _shader_mat("res://shaders/glow_far.gdshader")
	track(prop_material)
	track(tree_material)


## Registers a material that uses inc/stylized_light, so it follows the weather. Returns it for chaining.
func track(m: ShaderMaterial) -> ShaderMaterial:
	_env_materials = _env_materials.filter(func(x: ShaderMaterial) -> bool: return x.get_reference_count() > 1)
	_env_materials.append(m)
	for k in _env:
		m.set_shader_parameter(k, _env[k])
	return m


## Sets lighting uniforms on every tracked material.
func set_environment(params: Dictionary) -> void:
	_env.merge(params, true)
	for m in _env_materials:
		for k in params:
			m.set_shader_parameter(k, params[k])


static func _shader_mat(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path)
	return m


func has_model(model: String) -> bool:
	return ResourceLoader.exists(MODEL_DIR + model + ".glb")


## First mesh found in a model, with the shared prop material (or `material`) on every surface.
## Surfaces whose Blender material is called "glow" or "glow_far" get an emissive material instead.
func mesh(model: String, material: Material = null) -> Mesh:
	var key := model + ("" if material == null else str(material.get_instance_id()))
	if _meshes.has(key):
		return _meshes[key]
	var path := MODEL_DIR + model + ".glb"
	if not ResourceLoader.exists(path):
		push_error("Missing model: " + path)
		return null
	var scene := (load(path) as PackedScene).instantiate()
	var found: Mesh = null
	for n in scene.find_children("*", "MeshInstance3D", true, false):
		found = (n as MeshInstance3D).mesh
		break
	scene.free()
	if found == null:
		push_error("Model has no mesh: " + path)
		return null
	if material != null:
		found = found.duplicate()
	for i in found.get_surface_count():
		var src := found.surface_get_material(i)
		var kind := src.resource_name if src != null else ""
		found.surface_set_material(i, far_glow_material if kind.begins_with("glow_far") else glow_material if kind.begins_with("glow")
				else material if material != null else prop_material)
	_meshes[key] = found
	return found


## Convenience: a ready MeshInstance3D for one-off props.
func instance(model: String, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh(model)
	mi.name = model
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
