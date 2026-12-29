class_name Bot
extends RefCounted
## Autopilot. Drives a RiderSim along a polyline; used by the headless tests, the title screen and the pro rider.

var sim: RiderSim
var path := PackedVector2Array()
var index := 0
var style := 0.5               ## 0 cruises, 1 throws tricks off everything
var target_speed := 24.0
var side_offset := 0.0
var rails := 0.0               ## 0..1 how keen it is to jump onto rails and logs
var butter := false            ## presses into a butter now and then (tests)
var pipes := false             ## works the walls of a half pipe instead of rolling down the middle
var done := false
var _press_t := 0.0
var _wall := 1.0               ## the pipe wall it is heading for: 1 right, -1 left
var _plan_spin := 0.0
var _plan_flip := 0.0
var _plan_grab := 0
var _planned := false
var _rail: RailPath = null     ## the rail it is lining up for
var _rail_said_no := {}
var _rng := RandomNumberGenerator.new()


func setup(s: RiderSim, points: Array, rng_seed := 1) -> void:
	sim = s
	path.clear()
	for p in points:
		path.append(Vector2(p[0], p[1]))
	index = 0
	done = false
	_rng.seed = rng_seed


## Start position and yaw at the first path point.
func start_pose() -> Dictionary:
	var d := path[1] - path[0]
	return {"x": path[0].x, "z": path[0].y, "yaw": atan2(-d.x, -d.y)}


## Signed distance to the path (right of travel is positive).
func cross_track() -> float:
	var i := clampi(index, 0, path.size() - 2)
	var d := (path[i + 1] - path[i]).normalized()
	var r := Vector2(sim.pos.x, sim.pos.z) - path[i]
	return r.dot(Vector2(-d.y, d.x))


func think(dt: float) -> void:
	var inp := sim.input
	inp.clear()
	_press_t += dt
	if path.size() < 2:
		return
	var here := Vector2(sim.pos.x, sim.pos.z)
	while index < path.size() - 2 and (here - path[index + 1]).dot(path[index + 1] - path[index]) > 0.0:
		index += 1
	if index >= path.size() - 2 and here.distance_to(path[-1]) < 25.0:
		done = true
	match sim.mode:
		RiderSim.Mode.GROUND:
			if pipes and sim.on_patch != null and sim.on_patch.kind == SurfacePatch.Kind.PIPE:
				_ride_pipe(inp, sim.on_patch)
			else:
				_ride(inp, here)
			_planned = false
		RiderSim.Mode.AIR:
			_fly(inp)
		RiderSim.Mode.GRIND:
			inp.steer = clampf(-sim.balance * 3.0 - sim.balance_v * 1.6, -1.0, 1.0)
			# leave the end with a pop
			var left := sim.rail.length - sim.rail_s if sim.rail_v > 0.0 else sim.rail_s
			var t := left / maxf(absf(sim.rail_v), 1.0)
			inp.jump = t < 0.55 and t > 0.05
		RiderSim.Mode.BAIL:
			inp.jump = fmod(sim.mode_time, 0.3) > 0.15


func _aim(here: Vector2, ahead: float) -> Vector2:
	var i := index
	var p := path[i + 1]
	var left := ahead - here.distance_to(p)
	while left > 0.0 and i < path.size() - 2:
		var seg := path[i + 1].distance_to(path[i + 2])
		if seg >= left:
			return path[i + 1].lerp(path[i + 2], left / seg)
		left -= seg
		i += 1
		p = path[i + 1]
	return p


func _ride(inp: RiderInput, here: Vector2) -> void:
	var v := sim.speed()
	if rails > 0.0 and v > 6.0 and _hunt(inp, here, v):
		return
	# knocked off the line: rejoin it further down the hill instead of climbing back to it
	var goal := _aim(here, 9.0 + v * 0.75 + maxf(absf(cross_track()) - 6.0, 0.0) * 1.6)
	if side_offset != 0.0:
		var d := (goal - here).normalized()
		goal += Vector2(-d.y, d.x) * side_offset
	var want := goal - here
	var head := sim.heading() if v < 2.0 else sim.vel
	var a := Vector2(head.x, head.z).angle_to(want)
	inp.steer = clampf(a * 2.6, -1.0, 1.0)
	_avoid(inp, here, v)
	if v < target_speed * 0.85 and absf(a) < 0.35:
		inp.pitch = 1.0
	elif v > target_speed * 1.15 or absf(a) > 1.1:
		inp.pitch = -1.0 if absf(a) < 0.3 or v > 16.0 else 0.0
	if butter and v > 9.0 and absf(a) < 0.2 or sim.press != 0.0:
		if _press_t > 4.0:
			_press_t = 0.0
		if _press_t < 1.1:
			inp.press = 1.0
			return
	# crouch before a lip and release on it
	if v > 8.0:
		var g := sim.ground
		var now := g.height(sim.pos.x, sim.pos.z, sim.pos.y + 1.0)
		var t1 := sim.pos + sim.vel * 0.45
		var t2 := sim.pos + sim.vel * 0.10
		var drop1 := t1.y - g.height(t1.x, t1.z, t1.y + 1.0)
		var drop2 := t2.y - g.height(t2.x, t2.z, t2.y + 1.0)
		if sim.charge > 0.0:
			inp.jump = drop2 < 0.3 and sim.charge < 1.0 or drop2 < 0.3 and drop1 > 0.5
		elif drop1 > 0.8 and now < sim.pos.y + 0.5:
			inp.jump = true


## Across the flat, straight up the wall, pop at the lip, then the other wall.
func _ride_pipe(inp: RiderInput, p: SurfacePatch) -> void:
	var down := Vector3(p.dx, 0, p.dz)
	var right := Vector3(-p.dz, 0, p.dx)
	var v := sim.speed()
	var across := (sim.pos - p.pos).dot(right)
	if _planned:                                                    # just came down from an air
		_wall = -signf(across)
	var out := sim.vel.dot(right) * _wall
	if across * _wall > p.flat + 1.2 and out + maxf(sim.vel.y, 0.0) > 2.0:
		inp.jump = across * _wall < p.half - 0.25
		if across * _wall > p.flat + 2.0 and sim.vel.y < 0.5:       # not enough speed to reach the lip
			_wall = -_wall
		return
	var way := RiderSim.tangent(down + right * _wall * 2.4, sim.n)
	var head := RiderSim.tangent(sim.vel if v > 2.0 else sim.heading(), sim.n)
	var a := -head.signed_angle_to(way, sim.n)
	inp.steer = clampf(a * 2.6, -1.0, 1.0)
	if absf(a) < 0.5:
		inp.pitch = 1.0 if v < target_speed else 0.0


## Straight down a pipe and out at the end, for riding it with `pipes`.
static func pipe_path(p: SurfacePatch) -> Array:
	var pts: Array = []
	for u: float in [-14.0, 8.0, p.length * 0.25, p.length * 0.5, p.length * 0.75, p.length + 10.0, p.length + 45.0]:
		pts.append([p.pos.x + p.dx * u, p.pos.z + p.dz * u])
	return pts


## Lines up with the next rail and pops onto it. Returns true while it is busy doing so.
func _hunt(inp: RiderInput, here: Vector2, v: float) -> bool:
	var dir := Vector2(sim.vel.x, sim.vel.z).normalized()
	if _rail == null:
		for k: float in [10.0, 26.0]:
			var q := here + dir * k
			for r: RailPath in sim.ground.rails_near(q.x, q.y):
				if r == sim.last_rail and sim.last_rail_time < 2.0 or _rail_said_no.has(r):
					continue
				if _reachable(r, here, dir):
					if _rng.randf() < rails:
						_rail = r
						break
					_rail_said_no[r] = true
			if _rail != null:
				break
	if _rail == null or not _reachable(_rail, here, dir):
		_rail = null
		return false
	var ends := _ends(_rail, here, dir)
	var axis: Vector2 = (ends[1] - ends[0]).normalized()
	var to: Vector2 = ends[0] - here
	var f := to.dot(dir)
	# aim at a point a little before the start so the skis are lined up when they leave the snow
	var a := dir.angle_to(ends[0] - axis * minf(f * 0.45, 9.0) - here if f > 9.0 else ends[0] + axis * 3.0 - here)
	inp.steer = clampf(a * 4.0, -1.0, 1.0)
	# a ramp or snow pad up to the rail needs no jump
	var y: float = _rail.pts[0].y if ends[0].distance_squared_to(Vector2(_rail.pts[0].x, _rail.pts[0].z)) < 0.01 else _rail.pts[-1].y
	var foot: Vector2 = ends[0] - axis * 0.8
	if y - sim.ground.height(foot.x, foot.y, y + 0.5) > 0.45:
		inp.jump = f > v * 0.42 and f < v * 0.42 + maxf(v * 0.45, 5.0)
	return true


## [near end, far end] of a rail as seen by someone travelling along `dir`.
static func _ends(r: RailPath, here: Vector2, dir: Vector2) -> Array:
	var a := Vector2(r.pts[0].x, r.pts[0].z)
	var b := Vector2(r.pts[-1].x, r.pts[-1].z)
	return [a, b] if (a - here).dot(dir) < (b - here).dot(dir) else [b, a]


static func _reachable(r: RailPath, here: Vector2, dir: Vector2) -> bool:
	if r.length < 3.0:
		return false
	var e := _ends(r, here, dir)
	var to: Vector2 = e[0] - here
	var f := to.dot(dir)
	return f > 1.0 and f < 40.0 and absf(to.dot(dir.orthogonal())) < 1.2 + f * 0.24 and (e[1] - e[0]).normalized().dot(dir) > 0.80


## Nudges the line around trees and rocks straight ahead.
func _avoid(inp: RiderInput, here: Vector2, v: float) -> void:
	if v < 4.0:
		return
	var dir := Vector2(sim.vel.x, sim.vel.z).normalized()
	var right := Vector2(-dir.y, dir.x)
	var g := sim.ground
	for k in [0.35, 0.8, 1.25]:
		var q: Vector2 = here + dir * v * k
		for id in g.obstacles_near(q.x, q.y):
			var o := Vector2(g.ob_x[id], g.ob_z[id]) - here
			var f := o.dot(dir)
			var s := o.dot(right)
			if f > 1.0 and absf(s) < g.ob_r[id] + 1.5:
				inp.steer = -1.0 if s > 0.0 else 1.0
				return


func _fly(inp: RiderInput) -> void:
	if _rail != null and sim.air_time < 0.9:
		return                        # nothing fancy on the way to a rail
	_rail = null
	if not _planned and sim.air_time < 0.12:
		return                        # wait until the landing is known
	if not _planned:
		_planned = true
		_plan_spin = 0.0
		_plan_flip = 0.0
		_plan_grab = 0
		if sim.eta > 0.75 and _rng.randf() < style:
			var room := (sim.eta - 0.35) * Tuning.SPIN_RATE
			_plan_spin = floorf(room / PI) * PI * (1.0 if _rng.randf() < 0.5 else -1.0)
			if sim.eta > 1.25 and _rng.randf() < 0.45:
				_plan_flip = TAU * (1.0 if _rng.randf() < 0.6 else -1.0)
				_plan_spin *= 0.5
				_plan_spin = roundf(_plan_spin / PI) * PI
			_plan_grab = _rng.randi_range(1, 4)
	if absf(_plan_spin) - absf(sim.spin) > 0.5:
		inp.steer = signf(_plan_spin)
	if absf(_plan_flip) - absf(sim.flip) > 1.3:
		inp.pitch = -signf(_plan_flip)
	if _plan_grab > 0 and sim.air_time > 0.15 and sim.eta > 0.35:
		inp.grab = _plan_grab
