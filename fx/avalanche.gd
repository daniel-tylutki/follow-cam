class_name Avalanche
extends Node3D
## A wall of snow chasing the rider along a path. Drawn with big puffs and tumbling blocks from a private pool.

const WANT := 40.0
var speed := 0.0
var base := 0.0                    ## pace when it is WANT metres behind the rider; far leads make it surge, close calls ease it
var width := 34.0
var session: Session
var _path := PackedVector2Array()
var _cum := PackedFloat32Array()
var _s := -26.0                    ## how far the front has come along the path
var _near := 0                     ## path segment the rider was on
var _go := false
var _mine: SnowSpray
var _acc := 0.0
var _rng := RandomNumberGenerator.new()


func setup(s: Session, points: PackedVector2Array) -> void:
	session = s
	_path = points
	_cum = PackedFloat32Array([0.0])
	for i in range(1, points.size()):
		_cum.append(_cum[-1] + points[i].distance_to(points[i - 1]))
	_mine = SnowSpray.new(260)
	add_child(_mine)
	relight()


func relight() -> void:
	var p := session.world.lighting.preset
	_mine.set_light(Color(p.lit), Color(p.shade), Conditions.sun_dir(p))


func release(pace: float) -> void:
	base = pace
	speed = pace * 0.6
	_go = true


## Adds path ahead (endless mode).
func extend(p: Vector2) -> void:
	_cum.append(_cum[-1] + p.distance_to(_path[-1]))
	_path.append(p)


func front() -> Vector2:
	return _at(maxf(_s, 0.0)) + (Vector2.ZERO if _s >= 0.0 else (_path[0] - _path[1]).normalized() * -_s)


## Metres along the path between the front and the rider.
func lead() -> float:
	return progress(session.player.pos_now) - _s


func progress(p3: Vector3) -> float:
	var p := Vector2(p3.x, p3.z)
	var best := 0.0
	var d := INF
	# the rider moves a segment or two at a time, so only look around the last place
	for i in range(maxi(_near - 4, 0), mini(_near + 12, _path.size() - 1)):
		var a := _path[i]
		var b := _path[i + 1]
		var t := clampf((p - a).dot(b - a) / a.distance_squared_to(b), 0.0, 1.0)
		var q := p.distance_squared_to(a.lerp(b, t))
		if q < d:
			d = q
			best = lerpf(_cum[i], _cum[i + 1], t)
			_near = i
	return best


func _at(s: float) -> Vector2:
	var i := clampi(_cum.bsearch(s) - 1, 0, _path.size() - 2)
	return _path[i].lerp(_path[i + 1], clampf((s - _cum[i]) / maxf(_cum[i + 1] - _cum[i], 0.01), 0.0, 1.0))


func tick(dt: float) -> void:
	_mine.tick(dt)
	if not _go:
		return
	var gap := lead()
	var pace := base * clampf(1.0 + (gap - WANT) / 90.0, 0.82, 1.7)
	if session.player.sim.mode == RiderSim.Mode.BAIL:
		pace *= 0.55                       # a fall is scary enough without being unfair
	speed = move_toward(speed, pace, 5.0 * dt)
	_s += speed * dt
	Sound.loop("rumble", clampf(1.25 - gap / 110.0, 0.15, 1.25), 0.85 + 0.25 * smoothstep(60.0, 5.0, gap))
	session.cam.shake(clampf((34.0 - gap) / 34.0, 0.0, 1.0) * dt * 1.7 + 0.12 * dt)
	var f := front()
	var dir := (_at(maxf(_s, 0.0) + 6.0) - _at(maxf(_s, 0.0))).normalized()
	var right := Vector2(-dir.y, dir.x)
	var g := session.world.ground
	_acc += dt * 62.0
	while _acc > 1.0:
		_acc -= 1.0
		var side := _rng.randf_range(-1.0, 1.0)
		var bulge := (1.0 - side * side) * 9.0
		var p := f + right * side * width + dir * (bulge - _rng.randf_range(0.0, 10.0))
		var y := g.height(p.x, p.y)
		var v := Vector3(dir.x, 0, dir.y) * speed * _rng.randf_range(0.7, 1.05)
		_mine.puff(Vector3(p.x, y + _rng.randf_range(1.0, 5.0), p.y), v + Vector3(0, _rng.randf_range(1.0, 5.0), 0), _rng.randf_range(8.0, 17.0), _rng.randf_range(1.3, 2.4), 0.92)
		if _rng.randf() < 0.75:
			_mine.chunk(Vector3(p.x, y + 1.0, p.y) + Vector3(dir.x, 0, dir.y) * 5.0, v * 1.12 + Vector3(_rng.randf_range(-4, 4), _rng.randf_range(4, 11), 0), _rng.randf_range(0.5, 1.7), _rng.randf_range(1.0, 1.9), Color.WHITE, 12.0, 0.25)


func stop() -> void:
	_go = false
	Sound.loop("rumble", 0.0)


func _exit_tree() -> void:
	Sound.loop("rumble", 0.0)
