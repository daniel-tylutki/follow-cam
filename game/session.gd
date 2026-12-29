class_name Session
extends Node3D
## One loaded mountain with the rider, the friend's camera, effects and everything to find on it.
## Game modes (game/modes) decide what the ride is about; the session keeps the world turning.

signal prompt(text: String)          ## what the interact key would do right now ("" = nothing)
signal interacted(kind: String, what: Variant)

var world := World.new()
var player := Player.new()
var cam := FollowCam.new()
var spray := SnowSpray.new()
var wind := WindLines.new()
var marker := LandingMarker.new()
var tracker := TrickTracker.new()
var juice := Juice.new()
var friend := Friend.new()
var audio := RideAudio.new()
var zones := Zones.new()
var reels := Reels.new()
var beacons := Beacons.new()
var ambient := AmbientRiders.new()
var birds := Birds.new()
var waypoint := Vector3.INF           ## the player's own map marker
var allow_interact := true
var map_id := ""
var out_timer := 0.0
var _near := ""                       ## "", "mission", "lift", "ride"
var _near_what: Variant = null
var _idle := 0.0
var _ready_now := false
var _look := Vector2.ZERO
var _was_lift: Lift = null


func load_map(id: String, conditions: String, tick := Callable()) -> void:
	map_id = id
	name = "Session"
	add_child(world)
	await world.build(id, conditions, tick)
	for n: Node in [spray, wind, marker, juice, reels, beacons, ambient, birds]:
		add_child(n)
	add_child(player)
	player.setup(world.ground, spray, world.trail_material, Save.data.gear.board)
	add_child(cam)
	cam.setup(player)
	cam.make_current()
	tracker.setup(player, world.map.info.gaps)
	audio.setup(player)
	zones.setup(world.map.info.zones)
	reels.setup(id, world.map.info.reels, world.ground)
	beacons.setup(world.map.info.missions, world.ground)
	ambient.setup(world.ground, world.map.info.runs)
	birds.setup(world.height)
	world.light_effects(spray, marker)
	apply_gear()
	apply_settings()
	player.happened.connect(_react)
	reels.found.connect(func(_i: int, n: int, all: int) -> void:
		Sound.play("reel", 0.9, 1.0, 0.0)
		player.sim.add_stoke(0.25)
		friend.tell("Film can %d of %d!" % [n, all] if n < all else "That's every film can on the mountain!"))
	_ready_now = true


func apply_gear() -> void:
	var g: Dictionary = Save.data.gear
	player.set_discipline(g.board)
	player.rig.side = -1.0 if g.goofy else 1.0
	player.rig.set_outfit(int(g.outfit), int(g.hat))


func apply_settings() -> void:
	cam.shake_amount = float(Save.setting("shake"))
	cam.fov_amount = float(Save.setting("fov"))
	player.sim.assist = Save.setting("assist")
	friend.enabled = Save.setting("captions")
	Perf.on = Save.setting("stats") or Perf.asked
	Quality.apply(self)


func set_conditions(id: String) -> void:
	world.set_conditions(id)
	world.light_effects(spray, marker)
	Quality.apply(self)


## Light between two presets (see WorldLighting.blend); the weather particles stay as they are.
func blend_conditions(from: String, to: String, t: float) -> void:
	world.lighting.blend(from, to, t)
	world.light_effects(spray, marker)


func spawn_at(id: String) -> void:
	for s: Dictionary in world.map.info.spawns:
		if s.id == id:
			place(s.x, s.z, s.yaw)
			return


func place(x: float, z: float, yaw: float, speed := 0.0) -> void:
	player.spawn(x, z, yaw, speed)
	cam.cut()
	out_timer = 0.0
	_idle = 0.0


func tick(dt: float) -> void:
	if not _ready_now:
		return
	juice.tick(dt / maxf(Engine.time_scale, 0.01))
	if player.control and player.bot == null:
		Controls.read(player.sim.input)
	_look_around(dt)
	for l in world.lifts:
		l.tick(dt)
	Perf.begin("player")
	player.tick(dt)
	Perf.end("player")
	Perf.begin("camera")
	cam.orbit = _look
	cam.tick(dt)
	Perf.end("camera")
	Perf.begin("world")
	world.update_view(cam, dt)
	Perf.end("world")
	Assets.tree_material.set_shader_parameter("focus", Vector2(player.pos_now.x, player.pos_now.z))
	Perf.begin("effects")
	spray.tick(dt)
	wind.visible = false
	if Save.setting("wind_lines"):
		wind.tick(player.sim.vel, player.sim.boosting, dt)
	marker.tick(player.sim, world.ground, dt)
	Perf.end("effects")
	Perf.begin("tricks+audio")
	tracker.tick(dt)
	friend.tick(dt)
	audio.tick(dt, 1.0 if world.lighting.preset_id == "storm" else 0.0)
	Perf.end("tricks+audio")
	Perf.begin("life")
	reels.tick(player.pos_now + Vector3.UP * 0.9, dt)
	zones.tick(player.pos_now, dt)
	beacons.tick(dt)
	ambient.tick(player.pos_now, cam.global_position, dt)
	birds.tick(player.pos_now, player.sim.vel, world.lighting.preset_id, dt)
	Perf.end("life")
	_lift_ride(dt)
	if allow_interact:
		_interactions()
	_bounds(dt)
	_idle_talk(dt)


# --- looking around ----------------------------------------------------------------------------------------------
var _drag := false


func look_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e.button_index == MOUSE_BUTTON_RIGHT or e.button_index == MOUSE_BUTTON_LEFT):
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		_look += Vector2(e.relative.x, e.relative.y) * 0.006


func _look_around(dt: float) -> void:
	var stick := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
	if stick.length() > 0.2:
		_look = _look.lerp(Vector2(stick.x * 2.8, stick.y * 0.8), 1.0 - exp(-6.0 * dt))
	elif not _drag:
		_look = _look.lerp(Vector2.ZERO, 1.0 - exp(-(2.2 if player.sim.speed() > 3.0 else 0.6) * dt))
		if _look.length() < 0.01:
			_look = Vector2.ZERO
	_look.x = wrapf(_look.x, -PI, PI)
	_look.y = clampf(_look.y, -0.6, 1.0)


# --- lifts and missions nearby -----------------------------------------------------------------------------------------
func _interactions() -> void:
	var s := player.sim
	var kind := ""
	var what: Variant = null
	var text := ""
	if s.mode == RiderSim.Mode.LIFT:
		kind = "ride"
		what = s.lift
		text = "Skip to the top"
	elif s.mode == RiderSim.Mode.GROUND:
		for l in world.lifts:
			if player.pos_now.distance_to(l.bottom) < 17.0:
				kind = "lift"
				what = l
				text = "Ride the " + str(l.info.name)
		if kind == "" and s.speed() < 16.0:
			var m := beacons.near(player.pos_now)
			if not m.is_empty():
				kind = "mission"
				what = m
				text = "Film: " + str(m.name)
	if kind != _near or (kind == "mission" and what.id != _near_what.id):
		_near = kind
		prompt.emit(text)
	_near_what = what
	if kind != "" and player.control and Input.is_action_just_pressed("interact"):
		interact()


func interact() -> void:
	match _near:
		"lift":
			var l: Lift = _near_what
			LiftMode.enter(player.sim, l)
			cam.cut()
		"ride":
			var l: Lift = _near_what
			place(l.top.x, l.top.z, atan2(-l.dir.x, -l.dir.z), 4.0)
			interacted.emit("skip", l)
			return
	interacted.emit(_near, _near_what)


## Chairs hurry up while the player sits on one; nobody wants to watch a cable for four minutes.
func _lift_ride(dt: float) -> void:
	var l := player.sim.lift
	if l != _was_lift and _was_lift != null:
		_was_lift.speed = Lift.SPEED
	if l != null:
		l.speed = move_toward(l.speed, Lift.SPEED * 3.2, dt * 6.0) if player.sim.lift_in >= 1.0 else Lift.SPEED
	_was_lift = l


# --- keeping the rider on the map ------------------------------------------------------------------------------------------
func _bounds(dt: float) -> void:
	var p := player.pos_now
	var m := world.map
	var w: float = m.info.size[0] * 0.5
	var l: float = m.info.size[1]
	var out := absf(p.x) > w - 26.0 or p.z < 24.0 or p.z > l - 26.0
	if world.height.period > 0.0:
		out = absf(p.x) > w - 14.0
	out_timer = out_timer + dt if out else 0.0
	if out_timer > 1.6 or absf(p.x) > w - 6.0 or p.y < world.height.height(p.x, p.z) - 30.0:
		out_timer = 0.0
		interacted.emit("out", null)


func _idle_talk(dt: float) -> void:
	var s := player.sim
	if s.mode == RiderSim.Mode.GROUND and s.speed() < 0.6 and player.control:
		_idle += dt
		if _idle > 16.0:
			_idle = 0.0
			friend.say("idle")
	else:
		_idle = 0.0
	if s.speed() > 33.0:
		friend.say("fast", 0.004)


# --- juice and commentary ----------------------------------------------------------------------------------------------------
func _react(event: String, d: Dictionary) -> void:
	match event:
		"land":
			var big: bool = d.air > 1.5 or absf(d.spin) > 8.0 or absf(d.flip) > 5.0
			if d.grade == AirMode.Grade.BAIL:
				return
			if big and d.grade >= AirMode.Grade.CLEAN:
				juice.stop(0.075 if d.grade == AirMode.Grade.PERFECT else 0.045)
				cam.punch(-6.0)
				Sound.duck(0.5)
			elif d.impact > 9.0:
				juice.stop(0.035)
			Controls.rumble(0.3, clampf(d.impact / 14.0, 0.0, 1.0), 0.16)
			if d.grade == AirMode.Grade.SKETCHY and d.air > 0.7:
				friend.say("sketchy", 0.6)
		"hit":
			juice.stop(0.10)
			Controls.rumble(0.8, 1.0, 0.3)
			friend.say("tree" if d.kind == 0 else "bail")
		"bail":
			Sound.duck(0.8)
			if d.reason != "tree" and d.reason != "rock" and d.reason != "wall":
				juice.slow(0.35, 0.16, 0.30)
				friend.say("bail")
		"near_miss":
			friend.say("near", 0.35)
			Controls.rumble(0.4, 0.0, 0.1)
		"lift_on":
			friend.say("lift")
		"grind_end":
			if d.dist > 14.0 and d.why != "fall":
				friend.say("grind", 0.4)
