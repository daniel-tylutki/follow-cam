class_name RiderSim
extends RefCounted
## The rider's body: state, orientation and the switch between movement modes.
##
## There is no node in here. Feed `input`, call step() at Tuning.STEP, then read pos/basis and drain `events`.
## The movement itself lives in physics/modes/*.gd as static functions that take the sim.

enum Mode { GROUND, AIR, GRIND, BAIL, LIFT }

var ground: Ground
var input := RiderInput.new()
var tune: Dictionary = Tuning.SKI
var is_board := false

var mode := Mode.GROUND
var mode_time := 0.0
var pos := Vector3.ZERO            ## where the skis touch
var vel := Vector3.ZERO
var fwd := Vector3.FORWARD         ## where the ski tips point (unit, in the surface plane while riding)
var up := Vector3.UP               ## smoothed surface normal
var n := Vector3.UP                ## exact surface normal
var travel := 1.0                  ## 1 riding forward, -1 riding switch
var surface := Ground.Surface.PISTE
var on_patch: SurfacePatch = null  ## ramp or pipe under the skis
var on_platform: Platform = null   ## roof or deck under the skis
var events: Array = []             ## [name, data] pairs for tricks, effects, sound and camera

# --- on snow
var edge := 0.0                    ## -1..1 how hard the skis are on edge
var slip := 0.0                    ## angle between travel and the skis
var load_g := 1.0                  ## smoothed ground pressure in g
var charge := 0.0                  ## jump crouch 0..1
var jump_was := false
var braking := 0.0
var tucking := 0.0
var power := 0.0                   ## power-carve charge in seconds
var power_dir := 0.0
var surge := 0.0                   ## seconds of slingshot acceleration left
var press := 0.0                   ## active butter: -1 tail, 1 nose
var press_time := 0.0
var press_spin := 0.0              ## radians turned in this butter
var still := false                 ## standing, waiting for the first push

# --- in the air
var air_time := 0.0
var air_up := Vector3.UP
var air_fwd := Vector3.FORWARD
var spin := 0.0                    ## accumulated radians; + turns right
var flip := 0.0                    ## accumulated radians; + is a back flip
var spin_vel := 0.0
var flip_vel := 0.0
var takeoff_pos := Vector3.ZERO
var takeoff_speed := 0.0
var takeoff_up := Vector3.UP
var takeoff_patch: SurfacePatch = null
var jumped := false
var grab := 0
var grab_time := 0.0
var pitch_armed := true
var from_rail := false
var peak_height := 0.0
var eta := 0.0                     ## predicted seconds until landing
var land_pos := Vector3.ZERO
var land_n := Vector3.UP
var predict_in := 0.0

# --- on a rail
var rail: RailPath = null
var rail_s := 0.0
var rail_v := 0.0
var rail_yaw := 0.0                ## board angle relative to the direction of travel
var rail_yaw_to := 0.0
var rail_dist := 0.0
var rail_press := 0.0
var balance := 0.0                 ## -1..1, falls off at the ends
var balance_v := 0.0
var switch_held := false
var last_rail: RailPath = null
var last_rail_time := 0.0

# --- bailing
var tumble := Vector3.ZERO
var tumble_basis := Basis.IDENTITY
var bail_wait := 0.0
var rise := 0.0                ## getting back up: 0 still tumbling, 1 on the feet
var rise_from := Basis.IDENTITY
var rise_side := 1.0           ## 1 when the downhill side is on the right, -1 on the left
var stance := 1.0              ## snowboard: 1 regular, -1 goofy (faces the other way)

# --- lift
var lift: Lift = null
var lift_chair := 0            ## number of the chair
var lift_from := Vector3.ZERO   ## where the rider waits for it
var lift_up := Vector3.UP       ## slope of the snow there
var lift_in := 0.0              ## 0 waiting on the snow, 1 seated

# --- meters
var stoke := 0.35                  ## boost energy 0..1
var boosting := false
var assist := true                 ## rotation and rail help
var invulnerable := 0.0
var time := 0.0

var _near := {}                    ## obstacle id -> closest gap, for near misses
var _rng := RandomNumberGenerator.new()


func setup(g: Ground, board := false) -> void:
	ground = g
	set_discipline(board)
	_rng.seed = 12


func set_discipline(board: bool) -> void:
	is_board = board
	tune = Tuning.BOARD if board else Tuning.SKI


## Puts the rider on the snow facing `yaw` (radians, Godot convention).
func spawn(x: float, z: float, yaw: float, speed := 0.0) -> void:
	ground.sample(x, z, INF)
	pos = Vector3(x, ground.h, z)
	n = ground.n
	stand()
	up = n
	fwd = tangent(Vector3(-sin(yaw), 0, -cos(yaw)), n)
	travel = 1.0
	vel = fwd * speed
	still = speed < 0.1
	edge = 0.0
	charge = 0.0
	power = 0.0
	surge = 0.0
	press = 0.0
	braking = 0.0
	tucking = 0.0
	lift = null
	rail = null
	grab = 0
	rise = 0.0
	invulnerable = 0.6
	_near.clear()
	set_mode(Mode.GROUND)
	events.clear()


## Remembers what ground.sample() just found under the skis: the next rider's question overwrites it.
func stand() -> void:
	on_patch = ground.patch
	on_platform = ground.platform
	surface = ground.surface_at(pos.x, pos.z)


func set_mode(m: Mode) -> void:
	mode = m
	mode_time = 0.0


func emit(event: String, data := {}) -> void:
	events.append([event, data])


func step(dt: float) -> void:
	time += dt
	mode_time += dt
	invulnerable = maxf(0.0, invulnerable - dt)
	last_rail_time += dt
	if surge > 0.0:
		surge = maxf(0.0, surge - dt)
	match mode:
		Mode.GROUND:
			GroundMode.step(self, dt)
		Mode.AIR:
			AirMode.step(self, dt)
		Mode.GRIND:
			GrindMode.step(self, dt)
		Mode.BAIL:
			BailMode.step(self, dt)
		Mode.LIFT:
			LiftMode.step(self, dt)
	jump_was = input.jump


# --- helpers -------------------------------------------------------------------------------------------------
static func tangent(v: Vector3, normal: Vector3) -> Vector3:
	var t := v - normal * v.dot(normal)
	return t.normalized() if t.length_squared() > 1e-8 else normal.cross(Vector3.RIGHT).normalized()


func speed() -> float:
	return vel.length()


## Direction of motion along the snow (falls back to where the skis point).
func heading() -> Vector3:
	return fwd * travel


## Orientation of the equipment: -Z tips, +Y up.
func orientation() -> Basis:
	match mode:
		Mode.AIR:
			return air_basis()
		Mode.BAIL:
			return tumble_basis
		Mode.LIFT:
			return Basis(fwd.cross(up).normalized(), up, -fwd)
	return Basis(fwd.cross(up).normalized(), up, -fwd)


func air_basis() -> Basis:
	var f := tangent(air_fwd, air_up)
	var d := f * travel
	var lateral := d.cross(air_up).normalized()
	var base := Basis(f.cross(air_up).normalized(), air_up, -f)
	return Basis(lateral, flip) * base * Basis(Vector3.UP, -spin)


## Common bookkeeping for leaving the snow or a rail.
func take_off(did_jump: bool) -> void:
	air_time = 0.0
	air_up = up
	air_fwd = fwd
	takeoff_up = up
	takeoff_pos = pos
	takeoff_speed = vel.length()
	spin = 0.0
	flip = 0.0
	flip_vel = 0.0
	jumped = did_jump
	grab = 0
	grab_time = 0.0
	peak_height = 0.0
	predict_in = 0.0
	eta = 1.0
	press = 0.0
	power = 0.0
	pitch_armed = absf(input.pitch) < 0.3 or (did_jump and charge > 0.0 and pitch_after_jump)
	set_mode(Mode.AIR)


var pitch_after_jump := false      ## up/down was pressed while crouching: a wound-up flip


func bail(reason: String, impulse := Vector3.ZERO) -> void:
	if mode == Mode.BAIL:
		return
	var b := orientation()
	vel += impulse
	emit("bail", {"reason": reason, "speed": vel.length(), "pos": pos})
	tumble_basis = b
	var axis := Vector3.UP.cross(vel)
	axis = axis.normalized() if axis.length() > 0.1 else Vector3.RIGHT
	tumble = axis * clampf(vel.length() * 0.55, 3.0, 11.0) + Vector3(_rng.randf_range(-2, 2), _rng.randf_range(-3, 3), _rng.randf_range(-2, 2))
	rail = null
	lift = null
	charge = 0.0
	press = 0.0
	power = 0.0
	surge = 0.0
	boosting = false
	bail_wait = 0.0
	rise = 0.0
	set_mode(Mode.BAIL)


func add_stoke(amount: float) -> void:
	stoke = clampf(stoke + amount, 0.0, 1.0)


## Trees, rocks, posts and walls. Returns true when the rider crashed.
func collide(dt: float) -> bool:
	var feet := pos.y
	var hv := Vector2(vel.x, vel.z)
	var sp := hv.length()
	for id in ground.obstacles_near(pos.x, pos.z):
		var dx := pos.x - ground.ob_x[id]
		var dz := pos.z - ground.ob_z[id]
		var d := sqrt(dx * dx + dz * dz)
		var r := ground.ob_r[id] + 0.30
		var gap := d - r
		if feet > ground.ob_top[id] or feet < ground.ob_y[id] - 3.0:
			continue
		if gap < 0.0:
			var nx := dx / maxf(d, 0.01)
			var nz := dz / maxf(d, 0.01)
			var into := -(vel.x * nx + vel.z * nz)
			pos.x -= nx * gap
			pos.z -= nz * gap
			if into > 0.0:
				_near.erase(id)
				if into > Tuning.TREE_BAIL and invulnerable <= 0.0:
					vel -= Vector3(nx, 0, nz) * -into * 1.35
					vel *= 0.55
					emit("hit", {"kind": ground.ob_kind[id], "speed": into, "pos": Vector3(pos.x - nx * 0.4, feet + 1.0, pos.z - nz * 0.4)})
					bail("tree" if ground.ob_kind[id] == 0 else "rock")
					return true
				# glancing blow: slide around it
				vel += Vector3(nx, 0, nz) * into * 1.05
				vel *= 1.0 - clampf(into * 0.03, 0.0, 0.3)
				emit("scrape", {"kind": ground.ob_kind[id], "speed": into, "pos": Vector3(pos.x - nx * 0.4, feet + 0.9, pos.z - nz * 0.4)})
		elif gap < 1.25 and sp > 12.0 and ground.ob_kind[id] != 1:
			_near[id] = minf(_near.get(id, 9.0), gap)
	if not _near.is_empty():
		for id: int in _near.keys():
			var ox := ground.ob_x[id] - pos.x
			var oz := ground.ob_z[id] - pos.z
			if ox * vel.x + oz * vel.z < 0.0:
				if ox * ox + oz * oz < 36.0:
					emit("near_miss", {"gap": _near[id], "speed": sp, "pos": Vector3(ground.ob_x[id], feet + 1.0, ground.ob_z[id])})
				_near.erase(id)
	for q: Platform in ground.platforms_near(pos.x, pos.z):
		if not q.solid or feet < q.pos.y - 6.0 - absf(q.tilt) * q.hl:
			continue
		if q.eval(pos.x, pos.z) and feet > q.h - 0.75:
			continue
		if feet > q.top():
			continue
		var wall := q.push_out(pos, 0.32)
		if wall != Vector3.ZERO:
			var into := -vel.dot(wall)
			pos += wall * q.depth
			if into > 0.0:
				if into > Tuning.TREE_BAIL and invulnerable <= 0.0:
					vel += wall * into * 1.3
					vel *= 0.5
					emit("hit", {"kind": 2, "speed": into, "pos": pos + Vector3.UP})
					bail("wall")
					return true
				vel += wall * into * 1.02
				emit("scrape", {"kind": 2, "speed": into, "pos": pos + Vector3.UP})
	return false


## Looks for a rail to lock onto. `reach_up`/`reach_down`: how far above/below the feet it may be.
func try_rail(reach_up: float, reach_down: float) -> bool:
	for r: RailPath in ground.rails_near(pos.x, pos.z):
		if r == last_rail and last_rail_time < 0.35:
			continue
		r.closest(pos)
		var q := r.point
		var side := Vector2(pos.x - q.x, pos.z - q.z)
		var catch := Tuning.RAIL_CATCH + r.half
		var dy := q.y - pos.y
		if side.length() > catch or dy > reach_up or dy < -reach_down:
			continue
		if (r.s <= 0.01 and vel.dot(r.dir) < 0.0) or (r.s >= r.length - 0.01 and vel.dot(r.dir) > 0.0):
			continue  # already past the end
		var along := vel.dot(r.dir)
		var sp := vel.length()
		if absf(along) < 1.5 or absf(along) < sp * 0.42:
			continue
		GrindMode.enter(self, r, along)
		return true
	return false
