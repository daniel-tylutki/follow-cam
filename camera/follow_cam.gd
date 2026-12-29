class_name FollowCam
extends Camera3D
## The friend who skis behind you with a camera.
##
## It is not a camera on a stick. An imaginary skier follows the rider's own track a few metres back, on springs:
##  * position: springs toward a point on the track, so turns are cut with a delay and jumps are hit a beat later;
##  * aim: a second, slightly loose spring points the lens, so the rider drifts around the frame;
##  * framing: the friend wanders from side to side and stands on the outside of long turns;
##  * hands: layered noise for sway, more chatter at speed; every landing, carve and crash shoves the springs.

enum View { FOLLOW, WIDE, HELMET }
const VIEW_NAMES := ["Follow cam", "Wide", "Helmet"]

var player: Player
var view := View.FOLLOW
var shake_amount := 1.0          ## user setting 0..1.5
var fov_amount := 1.0            ## user setting
var orbit := Vector2.ZERO        ## look around with the mouse or right stick (yaw, pitch)
var track := RiderTrack.new()
var showcase := false            ## gear screen: stand in front of the rider
var menu_frame := false          ## a menu covers the left side: keep the rider on the right

var _pos := Vector3.ZERO
var _vel := Vector3.ZERO
var _aim := Vector3.FORWARD
var _aim_v := Vector3.ZERO
var _lag := Vector3.ZERO         ## smoothed target velocity
var _last_target := Vector3.ZERO
var _head := Vector3.FORWARD     ## smoothed direction of travel
var _side := Spring.new(0.28, 1.0)
var _dist := Spring.new(0.9, 0.9, 5.4)
var _fov := Spring.new(1.5, 0.85, 64.0)
var _bob := Spring.new(2.1, 0.42)       ## knees of the friend: vertical bumps
var _nod := Spring.new(2.6, 0.45)       ## pitch kicks
var _tilt := Spring.new(0.9, 0.8)       ## roll into turns
var _yank := Spring.new(1.6, 0.5)       ## sideways shoves
var _trauma := 0.0
var _friend_air := false
var _t := 0.0
var _noise := FastNoiseLite.new()
var _pipe := 0.0
var _low := 0.0                  ## the rider is getting up from the snow: aim lower
var _cut := true


func _init() -> void:
	name = "FollowCam"
	near = 0.3                      # as far out as possible: distant ridges live on what depth precision is left
	far = 13000.0
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE


func setup(p: Player) -> void:
	player = p
	p.happened.connect(_on_event)
	cut()


## Jump straight to the rider (spawns, fast travel).
func cut() -> void:
	_cut = true


func next_view() -> void:
	view = ((view + 1) % View.size()) as View
	cut()


func _n(channel: float, speed: float) -> float:
	return _noise.get_noise_2d(_t * speed, channel * 37.3)


func tick(dt: float) -> void:
	if player == null or dt <= 0.0:
		return
	_t += dt
	var s := player.sim
	var p := player.pos_now
	var v := s.vel if s.mode != RiderSim.Mode.LIFT else Vector3.ZERO
	var speed := v.length()
	var flat := Vector3(v.x, 0, v.z)
	var want_head := flat.normalized() if flat.length() > 1.5 else Vector3(s.heading().x, 0, s.heading().z).normalized()
	if s.mode == RiderSim.Mode.LIFT:
		want_head = Vector3(s.fwd.x, 0, s.fwd.z).normalized()
	if _cut:
		_head = want_head
		track.reset(p, -(v.normalized() if speed > 1.0 else s.heading()))
	_head = _head.slerp(want_head, 1.0 - exp(-(3.2 if speed > 4.0 else 1.4) * dt)).normalized() if _head.dot(want_head) > -0.98 else (_head + _head.cross(Vector3.UP) * 0.1).normalized()
	track.push(p, s.mode == RiderSim.Mode.AIR)
	if showcase:
		_show_off(dt)
	elif view == View.HELMET:
		_helmet(dt, s, speed)
	else:
		_follow(dt, s, p, v, speed)
	h_offset = lerpf(h_offset, -2.2 if menu_frame and not showcase else 0.0, 1.0 if _cut else 1.0 - exp(-4.0 * dt))
	_cut = false
	_trauma = maxf(0.0, _trauma - dt * 1.5)


# --- the friend -----------------------------------------------------------------------------------------------
func _follow(dt: float, s: RiderSim, p: Vector3, v: Vector3, speed: float) -> void:
	var wide := view == View.WIDE
	var air := s.mode == RiderSim.Mode.AIR
	var fast := smoothstep(3.0, 34.0, speed)
	# --- where the friend skis
	var dist := lerpf(3.9, 5.1, fast)
	if air:
		dist += 1.5 * smoothstep(0.3, 1.6, s.air_time + s.eta * 0.5)
	if s.boosting or s.surge > 0.0:
		dist += 1.0
	if s.mode == RiderSim.Mode.BAIL:
		dist += 0.8 if s.rise == 0.0 else 1.1
	if s.mode == RiderSim.Mode.LIFT:
		dist = 0.9                          # beside the chair: from behind, the backrest hides the rider
	if wide:
		dist = dist * 1.65 + 1.5
	dist = _dist.step(dist, dt) if not _cut else dist
	if _cut:
		_dist.reset(dist)
	var q := track.behind(p, dist)
	var target := Vector3(q.x, q.y, q.z)
	var right := _head.cross(Vector3.UP).normalized()
	# a slow or stopped rider gets the friend squarely behind instead of on a stale track
	var straight := p - _head * dist
	var lazy := 1.0 - smoothstep(2.0, 7.0, speed)
	target = target.lerp(straight, lazy * 0.8)
	# --- framing: wander across the track, stand outside of held turns, step aside for rails
	var wander := _n(1.0, 0.11) * 2.6 * smoothstep(4.0, 14.0, speed)
	var turn := s.edge * s.travel if s.mode == RiderSim.Mode.GROUND else 0.0
	var side := wander - turn * 0.9 * fast
	if s.mode == RiderSim.Mode.GRIND:
		side = 1.7 if wander >= 0.0 else -1.7
	if s.mode == RiderSim.Mode.LIFT:
		side = 5.0
	if s.mode == RiderSim.Mode.BAIL and s.rise > 0.0:
		side = 1.9 if _side.x >= 0.0 else -1.9        # getting up looks best from a corner
	side = _side.step(side, dt) if not _cut else side
	if _cut:
		_side.reset(side)
	target += right * (side + _yank.step(0.0, dt))
	# the friend carves too
	target += right * sin(_t * 3.6) * 0.16 * smoothstep(9.0, 20.0, speed)
	# --- inside a pipe the friend stays near the flat bottom and looks up at the walls
	var patch := s.on_patch if s.mode == RiderSim.Mode.GROUND else s.takeoff_patch
	var in_pipe := patch != null and patch.kind == SurfacePatch.Kind.PIPE and s.mode != RiderSim.Mode.GRIND
	_pipe = move_toward(_pipe, 1.0 if in_pipe else 0.0, dt * 1.6)
	if _pipe > 0.0 and patch != null and patch.kind == SurfacePatch.Kind.PIPE:
		var ax := Vector3(patch.dx, 0, patch.dz)
		var rel := p - patch.pos
		var along := rel.dot(ax)
		var c := patch.pos + ax * (along - dist - 1.0)
		var across := Vector3(-patch.dz, 0, patch.dx)
		c += across * rel.dot(across) * 0.38
		c.y = s.ground.height(c.x, c.z)
		target = target.lerp(c, _pipe * _pipe * (3.0 - 2.0 * _pipe))
	# --- height: a person's chest above the snow, partly following the rider's arc through the air
	var g := s.ground
	var floor_y := g.height(target.x, target.z, target.y + 1.5)
	var lift := maxf(target.y - floor_y, 0.0)
	var y := floor_y + lift * (0.86 if _pipe < 0.5 else 0.25) + lerpf(1.55, 1.75, fast) + (1.3 if wide else 0.0)
	if air and _pipe < 0.5:
		y += clampf(p.y - target.y, 0.0, 9.0) * 0.38       # the friend sees the jump coming and rises with it
		y = maxf(y, p.y + 0.5 - 0.46 * Vector2(p.x - target.x, p.z - target.z).length())   # never film straight up
	if s.mode == RiderSim.Mode.LIFT:
		y = p.y + 1.3
	target.y = y
	# --- spring to it, moving along with the target so speed alone causes no lag
	var tv := (target - _last_target) / dt if not _cut else v
	if tv.length() > 90.0:
		tv = v
	_last_target = target
	_lag = _lag.lerp(tv, 1.0 - exp(-7.0 * dt)) if not _cut else tv
	if _cut:
		_pos = target
		_vel = _lag
	var kh := 26.0
	var kv := 34.0
	var acc := Vector3((target.x - _pos.x) * kh, (target.y - _pos.y) * kv, (target.z - _pos.z) * kh) + (_lag - _vel) * 8.5
	_vel += acc * dt
	_pos += _vel * dt
	# --- the friend lands too
	var friend_air := q.w > 0.5 and lift > 0.5
	if _friend_air and not friend_air:
		_bob.kick(-clampf(absf(_vel.y) * 0.16, 0.3, 1.7))
		_nod.kick(-0.10)
	_friend_air = friend_air
	var c := _pos + Vector3.UP * _bob.step(0.0, dt)
	# keep the lens out of the snow and out of trunks
	var ground_y := g.height(c.x, c.z, c.y)
	c.y = maxf(c.y, ground_y + 0.75)
	var mid := (c + p) * 0.5
	var mid_y := g.height(mid.x, mid.z, maxf(c.y, p.y)) + 0.55
	var ray_y := (c.y + p.y + 1.0) * 0.5
	if mid_y > ray_y:
		c.y += (mid_y - ray_y) * 1.6
		_pos.y += (mid_y - ray_y) * 4.0 * dt
	# --- aim: chest height, slightly ahead, leaving snow in front of the rider visible
	var body := p + Vector3.UP * 0.95
	if air:
		body = p + s.air_up * 0.85
	_low = lerpf(_low, 1.0 if s.mode == RiderSim.Mode.BAIL and s.rise > 0.0 else 0.0, 1.0 - exp(-6.0 * dt)) if not _cut else 0.0
	body.y -= 0.35 * _low
	var look := body + v * 0.055 + _head * 0.6
	var to := (look - c).normalized()
	var up_shift := lerpf(0.075, 0.115, fast)            # rider sits below the centre of the frame
	if air:
		up_shift = lerpf(up_shift, -0.03, smoothstep(0.25, 0.8, s.air_time) * (0.4 + 0.6 * smoothstep(0.8, 0.2, s.eta)))
	if _pipe > 0.5:
		up_shift = 0.0
	up_shift *= 1.0 - _low
	to = to.rotated(to.cross(Vector3.UP).normalized(), up_shift)
	if orbit.length_squared() > 0.0001:
		var o := Basis(Vector3.UP, -orbit.x)
		c = p + Vector3.UP + o * (c - p - Vector3.UP)
		c.y = maxf(c.y + orbit.y * 3.0, g.height(c.x, c.z, c.y + 2.0) + 0.6)
		to = (body - c).normalized().rotated((body - c).cross(Vector3.UP).normalized(), up_shift * 0.5)
	if _cut or orbit.length_squared() > 0.0001:
		_aim = to
		_aim_v = Vector3.ZERO
	var ka := 95.0
	_aim_v += ((to - _aim) * ka - _aim_v * 13.5) * dt
	_aim = (_aim + _aim_v * dt).normalized()
	var off := _aim.angle_to(to)
	if off > 0.20:
		_aim = _aim.slerp(to, 1.0 - 0.20 / off).normalized()
	# --- hands
	var sway := shake_amount * (0.55 + 0.75 * fast)
	var chatter := shake_amount * smoothstep(17.0, 38.0, speed) * 0.0030 + (0.0035 if s.mode == RiderSim.Mode.GRIND else 0.0) * shake_amount
	var tr := _trauma * _trauma * shake_amount
	var yaw := (_n(2.0, 0.55) * 0.017 + _n(3.0, 1.9) * 0.0045) * sway + _n(4.0, 13.0) * chatter + _n(5.0, 15.0) * 0.075 * tr
	var pitch := (_n(6.0, 0.62) * 0.014 + _n(7.0, 2.1) * 0.0045) * sway + _n(8.0, 14.0) * chatter + _n(9.0, 16.0) * 0.075 * tr + _nod.step(0.0, dt) * shake_amount
	var roll := _n(10.0, 0.43) * 0.020 * sway + _n(11.0, 14.0) * 0.06 * tr
	roll += _tilt.step(-turn * 0.060 * fast * shake_amount + sin(_t * 3.6 + 0.9) * 0.006 * fast * shake_amount, dt)
	c += right * _n(12.0, 0.8) * 0.05 * sway + Vector3.UP * _n(13.0, 1.1) * 0.045 * sway
	global_position = c
	var b := Basis.looking_at(_aim, Vector3.UP)
	b = b * Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	global_basis = b.orthonormalized()
	# --- lens
	var f := lerpf(58.0, 78.0, smoothstep(5.0, 36.0, speed) * fov_amount)
	if s.boosting or s.surge > 0.0:
		f += 6.5 * fov_amount
	f -= s.charge * 2.5 * fov_amount
	if s.mode == RiderSim.Mode.LIFT:
		f = 58.0
	fov = clampf(_fov.step(f, dt) if not _cut else f, 45.0, 105.0)
	if _cut:
		_fov.reset(f)


# --- standing in front of the rider ---------------------------------------------------------------------------------
func _show_off(dt: float) -> void:
	var p := player.pos_now
	var f := player.sim.heading()
	f = Vector3(f.x, 0, f.z).normalized()
	var right := f.cross(Vector3.UP)
	var swing := sin(_t * 0.35) * 0.45
	var from := p + (f.rotated(Vector3.UP, 0.55 + swing)) * 3.5 + Vector3.UP * 1.25
	from.y = maxf(from.y, player.ground.height(from.x, from.z) + 0.6)
	# the rider stands right of the menu: aim to the side of them
	var view_right := (p - from).cross(Vector3.UP).normalized()
	var want := Basis.looking_at((p + Vector3.UP * 0.82 - view_right * 0.95 - from).normalized(), Vector3.UP)
	var k := 1.0 if _cut else 1.0 - exp(-5.0 * dt)
	global_position = global_position.lerp(from, k)
	global_basis = global_basis.orthonormalized().slerp(want, k).orthonormalized()
	fov = lerpf(fov, 46.0, k)
	if right == Vector3.ZERO:
		return


## While paused: the gear screen still moves, everything else holds the frame.
func idle(dt: float, gear: bool) -> void:
	if gear:
		_t += dt
		_show_off(dt)
		player.anim.update(player.sim, dt)


# --- helmet view -------------------------------------------------------------------------------------------------
func _helmet(dt: float, s: RiderSim, speed: float) -> void:
	var head := player.rig.global_transform * player.rig.head_xf
	var body := player.rig.global_basis
	var fwd := s.vel.normalized() if speed > 2.0 and s.mode != RiderSim.Mode.AIR else -body.z * s.travel
	var up := body.y.lerp(Vector3.UP, 0.35 if s.mode != RiderSim.Mode.AIR else 0.0).normalized()
	var want := Basis.looking_at(fwd if absf(fwd.dot(up)) < 0.98 else -body.z, up)
	var cur := global_basis.orthonormalized()
	global_basis = want if _cut else cur.slerp(want, 1.0 - exp(-14.0 * dt)).orthonormalized()
	global_position = head.origin + up * 0.12 + fwd * 0.16 + Vector3.UP * _bob.step(0.0, dt) * 0.4
	fov = _fov.step(lerpf(78.0, 96.0, smoothstep(5.0, 36.0, speed) * fov_amount), dt)
	_nod.step(0.0, dt)


# --- shoves ----------------------------------------------------------------------------------------------------------
func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)


## Zoom punch in degrees; negative zooms in.
func punch(degrees: float) -> void:
	_fov.kick(degrees * 9.0)


func _on_event(event: String, d: Dictionary) -> void:
	match event:
		"land":
			var k := clampf(d.impact / 13.0, 0.0, 1.3) * smoothstep(0.1, 0.7, d.air)
			_bob.kick(-2.4 * k)
			_nod.kick(-0.34 * k)
			shake(0.18 * k)
			punch(2.5 * k)
		"jump":
			_nod.kick(0.10)
			_bob.kick(0.35)
		"slingshot":
			_yank.kick(-1.6 * d.stage * signf(player.sim.edge + 0.001))
			punch(3.0 * d.stage)
		"carve_charge":
			_yank.kick(0.8 * signf(player.sim.edge + 0.001))
		"boost":
			punch(5.0)
			_nod.kick(0.12)
		"grind_start":
			_bob.kick(-0.7)
			_nod.kick(-0.12)
			shake(0.12)
		"grind_end":
			_nod.kick(0.06)
		"hit":
			shake(clampf(0.35 + d.speed * 0.03, 0.0, 0.95))
			_yank.kick(randf_range(-2.0, 2.0))
		"scrape":
			shake(clampf(d.speed * 0.025, 0.04, 0.3))
		"bail":
			shake(clampf(0.25 + d.speed * 0.012, 0.0, 0.7))
			_bob.kick(-1.2)
		"tumble_hit":
			shake(clampf(d.speed * 0.018, 0.0, 0.22))
		"near_miss":
			shake(0.10)
			_yank.kick(randf_range(-0.8, 0.8))
		"stumble":
			_nod.kick(-0.15)
			shake(0.1)
		"lift_on", "lift_off":
			_dist.kick(0.4)
