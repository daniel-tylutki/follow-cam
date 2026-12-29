class_name World
extends Node3D
## One loaded mountain: terrain, scatter, features, lifts, lighting and the physics view of all of it.

var map: MapData
var terrain: TerrainRenderer
var lighting: WorldLighting
var scatter: Scatter
var features: FeatureSpawner
var snowfall: Snowfall
var lifts: Array[Lift] = []
var height := Heightfield.new()
var ground := Ground.new()            ## what the riders touch
var trail_material := ShaderMaterial.new()


## Builds the world. `tick` is awaited with (progress, label) between steps so the loading screen can draw.
func build(map_id: String, conditions := "", tick := Callable()) -> void:
	name = "World"
	map = await MapData.load_map(map_id, func(p: float) -> void:
		if tick.is_valid():
			await tick.call(p * 0.4, "Reading the mountain"))
	height.setup(map)
	ground.setup(map, height)
	trail_material.shader = load("res://shaders/fx/trail.gdshader")
	terrain = TerrainRenderer.new()
	add_child(terrain)
	terrain.setup(map, height.period, height.period_drop)
	Perf.stage("terrain set up")
	lighting = WorldLighting.new()
	add_child(lighting)
	lighting.setup(terrain)
	if tick.is_valid():
		await tick.call(0.5, "Planting trees")
	scatter = Scatter.new()
	add_child(scatter)
	if height.period == 0.0:
		scatter.add_chunk(0, map.trees, map.rocks)
	Perf.stage("scatter packed")
	if tick.is_valid():
		await tick.call(0.75, "Shaping the park")
	features = FeatureSpawner.new()
	add_child(features)
	features.setup(map)
	Perf.stage("features built")
	for l in map.info.lifts:
		var lift := Lift.new()
		add_child(lift)
		lift.setup(l, height)
		lifts.append(lift)
	if height.period == 0.0 and Assets.has_model("backdrop_" + map_id):
		var b := Assets.instance("backdrop_" + map_id, false)
		add_child(b)
	Perf.stage("lifts built")
	snowfall = Snowfall.new()
	add_child(snowfall)
	set_conditions(conditions if conditions != "" else map.info.conditions)


func set_conditions(id: String) -> void:
	lighting.apply(id)
	snowfall.set_amount(lighting.preset.snow, Color(1, 1, 1, 0.9))


## Tints loose snow and shadows to match the weather.
func light_effects(spray: SnowSpray, marker: LandingMarker) -> void:
	var p := lighting.preset
	spray.set_light(Color(p.lit), Color(p.shade), Conditions.sun_dir(p))
	marker.set_shade(Color(p.shade))
	var shade := Color(p.shade)
	trail_material.set_shader_parameter("groove", shade.lerp(Color(p.lit), 0.12))


func update_view(cam: Camera3D, dt := 0.0) -> void:
	var p := cam.global_position
	Perf.begin("  terrain")
	terrain.update_view(p)
	Perf.end("  terrain")
	Perf.begin("  trees")
	scatter.update_view(p, -cam.global_basis.z)
	Perf.end("  trees")
	lighting.follow(p)
	snowfall.follow(p, dt)
