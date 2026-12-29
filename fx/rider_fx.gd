class_name RiderFx
extends Node3D
## Snow kicked up by one rider: carve rooster tails, brake walls, powder wake, landing bursts, trails on the ground.

var player: Player
var snow: SnowSpray
var _trails: Array[CarveTrail] = []
var _acc := 0.0
var _puff_acc := 0.0
var _rng := RandomNumberGenerator.new()


func setup(p: Player, spray: SnowSpray, trail_mat: Material) -> void:
	name = "RiderFx"
	top_level = true
	player = p
	snow = spray
	for i in 2:
		var t := CarveTrail.new()
		t.setup(trail_mat)
		add_child(t)
		_trails.append(t)
	p.happened.connect(_on_event)


func lift_pen() -> void:
	for t in _trails:
		t.draw(Vector3.ZERO, Vector3.RIGHT, 0.0, 0.0)


func tick(dt: float) -> void:
	var s := player.sim
	var on_snow := s.mode == RiderSim.Mode.GROUND and s.surface != Ground.Surface.ROOF and s.surface != Ground.Surface.METAL
	_marks(s, on_snow)
	if on_snow:
		_spray(s, dt)
	elif s.mode == RiderSim.Mode.GRIND and s.speed() > 4.0:
		_acc += dt * 26.0
		while _acc > 1.0:
			_acc -= 1.0
			var v := s.vel * 0.55 + Vector3(_rng.randf_range(-1.6, 1.6), _rng.randf_range(0.6, 2.6), _rng.randf_range(-1.6, 1.6))
			snow.chunk(s.pos, v, 0.045, 0.45, Color(1.0, 0.78, 0.42) if s.rail.type != "log" else Color(0.85, 0.7, 0.55), 11.0)


func _marks(s: RiderSim, on_snow: bool) -> void:
	var v := s.speed()
	if not on_snow or v < 0.6:
		lift_pen()
		return
	var g := s.ground
	var basis_g := s.orientation()
	var skid := clampf(absf(sin(s.slip)) * 2.2 + s.braking * 0.8, 0.0, 1.0)
	var soft := 1.25 if s.surface == Ground.Surface.POWDER else (0.45 if s.surface == Ground.Surface.ICE else 1.0)
	var depth := (0.30 + 0.34 * absf(s.edge) + 0.25 * skid) * soft
	var dir := s.vel.normalized()
	var across := dir.cross(s.n).normalized()
	if s.is_board:
		var half := lerpf(lerpf(0.13, 0.055, absf(s.edge)), 0.62, skid)
		var p := s.pos + across * s.edge * s.travel * 0.10 * (1.0 - skid)
		p.y = g.drawn_height(p.x, p.z, s.pos.y + 0.5) + 0.02
		_trails[0].draw(p, across, half, minf(depth, 0.8))
		return
	for i in 2:
		var gear := player.anim.pose.gear_l if i == 0 else player.anim.pose.gear_r
		var p := s.pos + basis_g * Vector3(gear.x, 0, gear.z)
		p.y = g.drawn_height(p.x, p.z, s.pos.y + 0.5) + 0.02
		var half := lerpf(lerpf(0.050, 0.036, absf(s.edge)), 0.55, skid)
		_trails[i].draw(p, across, half, minf(depth, 0.8) * (0.0 if skid > 0.6 and i == 1 else 1.0))


func _spray(s: RiderSim, dt: float) -> void:
	var v := s.speed()
	if v < 3.0:
		return
	var powder := s.surface == Ground.Surface.POWDER
	var ice := s.surface == Ground.Surface.ICE
	var skid := absf(sin(s.slip))
	var edge := absf(s.edge)
	var power := clampf(s.power * 1.4, 0.0, 1.0)
	var amount := v * (edge * 1.1 + skid * 3.2 + power * 3.0 + s.braking * 3.4 * smoothstep(3.0, 9.0, v))
	if powder:
		amount += v * 1.5
	if ice:
		amount *= 0.35
	if s.press != 0.0:
		amount += v * 1.2
	var dir := s.vel / v
	var right := dir.cross(s.n).normalized()
	var turn := signf(s.edge * s.travel) if edge > 0.08 else 0.0
	var b := s.orientation()
	_acc += minf(amount * 1.15, 125.0) * dt
	while _acc > 1.0:
		_acc -= 1.0
		var along := _rng.randf_range(-0.55, 0.45)
		var foot := s.pos + b * Vector3(_rng.randf_range(-0.2, 0.2), 0.03, along)
		# snow leaves toward the outside of the turn, brakes throw it forward
		var out := -turn if turn != 0.0 else (1.0 if _rng.randf() < 0.5 else -1.0)
		var fling := (0.9 + 2.6 * edge * smoothstep(5.0, 22.0, v) + 3.2 * power) * _rng.randf_range(0.5, 1.15)
		var vel := s.vel * _rng.randf_range(0.42, 0.72) + right * out * fling + s.n * _rng.randf_range(0.7, 2.4 + 1.6 * power + 1.4 * edge)
		if s.braking > 0.4:
			vel = s.vel * _rng.randf_range(0.75, 1.10) + s.n * _rng.randf_range(1.0, 3.4) + right * _rng.randf_range(-1.6, 1.6)
		snow.chunk(foot, vel, _rng.randf_range(0.035, 0.11) * (1.0 + 0.5 * power), _rng.randf_range(0.35, 0.8))
	_puff_acc += minf(amount * 0.30, 24.0) * dt
	while _puff_acc > 1.0:
		_puff_acc -= 1.0
		var out := -turn if turn != 0.0 else _rng.randf_range(-1.0, 1.0)
		var size := _rng.randf_range(0.5, 0.95) * (1.0 + 0.7 * power + (0.55 if powder else 0.0) + 0.5 * s.braking)
		snow.puff(s.pos + s.n * 0.12 - dir * 0.35, s.vel * 0.30 + right * out * _rng.randf_range(0.6, 2.6) + s.n * _rng.randf_range(0.4, 1.3),
				size, _rng.randf_range(0.5, 1.0), 0.34 + 0.18 * power)


func _on_event(event: String, d: Dictionary) -> void:
	var s := player.sim
	match event:
		"land":
			var k: float = clampf(d.impact / 11.0, 0.15, 1.3)
			if d.air > 0.18 and s.on_platform == null:
				snow.burst(d.pos + s.n * 0.05, s.n, s.vel * 0.6, 2.2 + 4.2 * k, int(10 + 46 * k))
			if d.grade == AirMode.Grade.PERFECT and d.air > 0.7:
				snow.burst(d.pos + s.n * 0.1, s.n, s.vel * 0.75, 6.0, 20, Color(1.0, 0.80, 0.38))
		"jump":
			if d.perfect:
				snow.burst(s.pos, s.n, s.vel * 0.4, 3.4, 18)
			else:
				snow.burst(s.pos, s.n, s.vel * 0.4, 2.0, 8)
		"slingshot":
			snow.burst(s.pos, s.n, s.vel * 0.4, 4.5, 18 * d.stage, Color(1.0, 0.86, 0.55))
		"hit":
			snow.burst(d.pos, Vector3.UP, s.vel * 0.3, 5.0, 40)
			if d.kind == 0:
				for i in 16:
					snow.chunk(d.pos + Vector3(_rng.randf_range(-1, 1), _rng.randf_range(0.5, 3.0), _rng.randf_range(-1, 1)),
							Vector3(_rng.randf_range(-2, 2), _rng.randf_range(0, 2), _rng.randf_range(-2, 2)), 0.10, 1.3, Color(0.25, 0.5, 0.42), 5.0)
		"tumble_hit":
			snow.burst(d.pos, s.n, s.vel * 0.5, clampf(d.speed * 0.4, 1.5, 6.0), int(clampf(d.speed * 2.4, 8, 36)))
		"shake_off":
			snow.burst(s.pos + s.n * 1.0, s.n, s.vel * 0.5, 1.7, 16)
		"slam":
			snow.burst(s.pos, s.n, s.vel * 0.5, 6.0, 44)
		"scrape":
			snow.burst(d.pos, Vector3.UP, s.vel * 0.4, 2.0, 7, Color(0.7, 0.8, 0.8))
