class_name WorldLighting
extends Node3D
## Sun, ambient, fog, sky dome and the material uniforms that depend on the time of day.

var sun := DirectionalLight3D.new()
var env := Environment.new()
var dome := MeshInstance3D.new()
var preset: Dictionary = Conditions.PRESETS.bluebird
var preset_id := "bluebird"
var _sky_mat := ShaderMaterial.new()
var _terrain: TerrainRenderer


func _init() -> void:
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	add_child(sun)
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED  # shaders do their own hemisphere light
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_sky_affect = 0.0
	# Neutral, and only here so that the picture always goes through the post pass. Without any post effect Godot
	# tonemaps inside the scene shaders at 100 % resolution but not below, so the first step of the resolution
	# governor would recompile every shader in view (a freeze of 0.8 s in the browser).
	env.adjustment_enabled = true
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_max_distance = 130.0
	sun.directional_shadow_fade_start = 0.82
	sun.directional_shadow_pancake_size = 60.0
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.4
	sun.light_specular = 1.0
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 48
	s.rings = 24
	_sky_mat.shader = load("res://shaders/sky.gdshader")
	_sky_mat.render_priority = -100
	s.material = _sky_mat
	dome.mesh = s
	dome.scale = Vector3.ONE * 7000.0
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dome.custom_aabb = AABB(Vector3.ONE * -1.0, Vector3.ONE * 2.0)
	dome.name = "SkyDome"
	add_child(dome)


func setup(terrain: TerrainRenderer) -> void:
	_terrain = terrain


func apply(id: String) -> void:
	preset_id = id
	_use(Conditions.PRESETS[id])


## Something between two presets, for light that changes during the ride. t = 0 is `from`, 1 is `to`.
func blend(from: String, to: String, t: float) -> void:
	preset_id = from if t < 0.5 else to
	var a: Dictionary = Conditions.PRESETS[from]
	var b: Dictionary = Conditions.PRESETS[to]
	var p := {"name": Conditions.PRESETS[preset_id].name}
	for k: String in a:
		if a[k] is float:
			p[k] = lerpf(a[k], b[k], t)
		elif k != "name":
			p[k] = Color(a[k]).lerp(Color(b[k]), t)
	_use(p)


func _use(p: Dictionary) -> void:
	preset = p
	var sd := Conditions.sun_dir(p)
	sun.look_at_from_position(Vector3.ZERO, -sd, Vector3.UP)
	# the sun is whatever turns shaded snow into lit snow
	var lit := Color(p.lit).srgb_to_linear()
	var shade := Color(p.shade).srgb_to_linear()
	var add := Vector3(maxf(lit.r - shade.r, 0.0), maxf(lit.g - shade.g, 0.0), maxf(lit.b - shade.b, 0.0))
	var e := maxf(maxf(add.x, add.y), maxf(add.z, 0.001))
	sun.light_color = Color(add.x / e, add.y / e, add.z / e).linear_to_srgb()
	sun.light_energy = e
	Assets.set_environment({
		"amb_sky": Vector3(shade.r, shade.g, shade.b),
		"pool_energy": p.pool,
		"amb_bounce": Vector3(lerpf(shade.r, lit.r, p.bounce), lerpf(shade.g, lit.g, p.bounce), lerpf(shade.b, lit.b, p.bounce)) * 0.72,
	})
	env.background_color = Color(p.horizon)
	env.fog_light_color = Color(p.fog)
	env.fog_light_energy = 1.0
	env.fog_depth_begin = p.fog_begin
	env.fog_depth_end = p.fog_end
	env.fog_depth_curve = 0.72
	env.fog_density = p.fog_max
	_sky_mat.set_shader_parameter("zenith", Color(p.zenith))
	_sky_mat.set_shader_parameter("mid", Color(p.mid))
	_sky_mat.set_shader_parameter("horizon", Color(p.horizon))
	_sky_mat.set_shader_parameter("sun_color", Color(p.sun))
	_sky_mat.set_shader_parameter("cloud_color", Color(p.cloud))
	_sky_mat.set_shader_parameter("sun_dir", sd)
	_sky_mat.set_shader_parameter("sun_size", p.sun_size)
	_sky_mat.set_shader_parameter("clouds", p.clouds)
	_sky_mat.set_shader_parameter("stars", p.stars)
	_sky_mat.set_shader_parameter("aurora", p.aurora)
	Assets.glow_material.set_shader_parameter("energy", p.glow)
	Assets.far_glow_material.set_shader_parameter("energy", p.glow)
	Assets.prop_material.set_shader_parameter("fill", p.fill)
	Assets.prop_material.set_shader_parameter("neon", p.neon)
	Assets.tree_material.set_shader_parameter("fill", p.fill * 0.6)
	Assets.tree_material.set_shader_parameter("wind", 0.5 + p.wind * 1.6)
	if _terrain:
		_terrain.material.set_shader_parameter("sparkle", clampf(e * 1.3, 0.2, 1.0))


func set_shadow_quality(level: int) -> void:
	sun.shadow_enabled = level > 0
	Assets.set_environment({"additive_sun": 1.0 if level > 0 else 0.0})
	sun.directional_shadow_max_distance = [0.0, 80.0, 130.0][level]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if level > 1 else DirectionalLight3D.SHADOW_ORTHOGONAL


func follow(cam: Vector3) -> void:
	dome.position = cam
