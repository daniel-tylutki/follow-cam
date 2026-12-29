class_name Player
extends Node3D
## The rider on screen: steps the simulation at a fixed rate, poses the rig and drives snow effects.
## Call tick() once per frame. Other systems listen to `happened` and read `sim`.

signal happened(event: String, data: Dictionary)

const SAFE_EVERY := 0.35
const COM := 0.85                 ## height of the point the body rotates around in the air

var sim := RiderSim.new()
var rig := RiderRig.new()
var anim := RiderAnimator.new()
var ground: Ground
var bot: Bot = null               ## set to let the autopilot ride
var control := true               ## false while menus or intros hold the rider still
var frozen := false               ## true stops the simulation completely (countdowns)
var braking_in := false           ## with control off: come to a stop politely
var spray: SnowSpray
var fx: RiderFx
var pos_now := Vector3.ZERO
var basis_now := Basis.IDENTITY

var _left := 0.0
var _pos0 := Vector3.ZERO
var _basis0 := Basis.IDENTITY
var _pos1 := Vector3.ZERO
var _basis1 := Basis.IDENTITY
var _drop := 0.0                  ## drawn facet height minus physics height, smoothed
var _safe: Array[Vector4] = []    ## x, z, yaw, time
var _safe_in := 0.0


func _init() -> void:
	name = "Player"
	add_child(rig)
	anim.setup(rig)


func setup(g: Ground, snow: SnowSpray, trail_mat: Material, board := false) -> void:
	ground = g
	spray = snow
	sim.setup(g, board)
	rig.set_board(board)
	if snow != null:
		fx = RiderFx.new()
		add_child(fx)
		fx.setup(self, snow, trail_mat)


func set_discipline(board: bool) -> void:
	sim.set_discipline(board)
	rig.set_board(board)


func spawn(x: float, z: float, yaw: float, speed := 0.0) -> void:
	sim.spawn(x, z, yaw, speed)
	_safe.clear()
	_safe_in = 0.0
	_left = 0.0
	_capture()
	_pos0 = _pos1
	_basis0 = _basis1
	if fx:
		fx.lift_pen()
	_place(0.0)


## Back to a good spot a moment ago. Returns false if there is none.
func rescue() -> bool:
	while _safe.size() > 1 and sim.time - _safe[-1].w < 1.4:
		_safe.pop_back()
	if _safe.is_empty():
		return false
	var q: Vector4 = _safe[-1]
	sim.spawn(q.x, q.y, q.z, 5.0)
	_left = 0.0
	_capture()
	_pos0 = _pos1
	_basis0 = _basis1
	if fx:
		fx.lift_pen()
	return true


func tick(dt: float) -> void:
	if ground == null:
		return
	Perf.begin("  physics")
	sim.stance = rig.side
	if not frozen:
		_left = minf(_left + dt, 0.10)
		while _left >= Tuning.STEP:
			_left -= Tuning.STEP
			_pos0 = _pos1
			_basis0 = _basis1
			if bot != null:
				bot.think(Tuning.STEP)
			elif not control:
				sim.input.clear()
				if braking_in and sim.speed() > 1.0:
					sim.input.pitch = -1.0
			sim.step(Tuning.STEP)
			_capture()
			_drain()
	Perf.end("  physics")
	_remember(dt)
	Perf.begin("  pose")
	anim.update(sim, dt)
	_place(dt)
	Perf.end("  pose")
	if fx:
		Perf.begin("  trails")
		fx.tick(dt)
		Perf.end("  trails")


func _capture() -> void:
	_basis1 = sim.orientation().orthonormalized()
	var up := sim.air_up if sim.mode == RiderSim.Mode.AIR else (sim.up if sim.mode != RiderSim.Mode.BAIL else sim.n)
	var com := COM if sim.mode != RiderSim.Mode.BAIL else 0.42
	_pos1 = sim.pos + up * com - _basis1.y * com


func _place(dt: float) -> void:
	if sim.mode == RiderSim.Mode.LIFT:
		LiftMode.follow(sim, _left)     # exactly on the chair as it is drawn this frame
		_capture()
		_pos0 = _pos1
		_basis0 = _basis1
		if sim.lift_in <= 0.0 or sim.lift_in >= 1.0:
			basis_now = _basis1
	var k := _left / Tuning.STEP
	if _pos0.distance_squared_to(_pos1) > 9.0:
		k = 1.0
	pos_now = _pos0.lerp(_pos1, k)
	var target := _basis0.slerp(_basis1, k).orthonormalized()
	# soften the few places where the simulation turns the body in one step
	var soft := 1.0 - exp(-(32.0 if sim.mode_time > 0.22 else 17.0) * dt)
	basis_now = target if dt == 0.0 else basis_now.slerp(target, soft).orthonormalized()
	var want := 0.0
	if sim.mode == RiderSim.Mode.GROUND:
		var from := pos_now.y + 0.5
		want = ground.drawn_height(pos_now.x, pos_now.z, from) - ground.height(pos_now.x, pos_now.z, from)
	_drop = lerpf(_drop, clampf(want, -0.12, 0.12), 1.0 - exp(-20.0 * dt))
	rig.global_transform = Transform3D(basis_now, pos_now + Vector3.UP * (_drop + 0.015))


func _drain() -> void:
	if sim.events.is_empty():
		return
	var list := sim.events
	sim.events = []
	for e: Array in list:
		if e[0] == "land":
			anim.on_land(e[1].impact)
		happened.emit(e[0], e[1])


func _remember(dt: float) -> void:
	_safe_in -= dt
	if _safe_in > 0.0 or sim.mode != RiderSim.Mode.GROUND or sim.n.y < 0.80 or sim.mode_time < 0.4 or sim.surface == Ground.Surface.ROCK:
		return
	_safe_in = SAFE_EVERY
	var h := sim.heading()
	_safe.append(Vector4(sim.pos.x, sim.pos.z, atan2(-h.x, -h.z), sim.time))
	if _safe.size() > 14:
		_safe.pop_front()
