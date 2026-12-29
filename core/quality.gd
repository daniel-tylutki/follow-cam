class_name Quality
extends RefCounted
## Graphics presets plus a governor that trades 3D resolution for frame rate while playing: fewer pixels when the
## game is slow, more than the preset (up to the native resolution) when it keeps up without effort.

enum Level { LOW, MEDIUM, HIGH }
const NAMES := ["Low", "Medium", "High"]
## terrain detail range, trees near/far, shadow quality, msaa, largest 3D pixel height
const PRESETS := [
	{"terrain": 95.0, "near": 60.0, "far": 420.0, "shadows": 0, "msaa": Viewport.MSAA_DISABLED, "lines": 648.0, "npc": 2},
	{"terrain": 140.0, "near": 85.0, "far": 640.0, "shadows": 1, "msaa": Viewport.MSAA_2X, "lines": 1080.0, "npc": 3},
	{"terrain": 190.0, "near": 110.0, "far": 900.0, "shadows": 2, "msaa": Viewport.MSAA_2X, "lines": 1440.0, "npc": 4},
]

const CLIMB := 0.12                  ## one step above the preset resolution
const FLOOR := 0.55                  ## smallest share of the preset resolution the governor may pick
const JUDGE := 1.6                   ## seconds before a step down is judged
const HOLD := 45.0                   ## how long to leave things alone when fewer pixels did not help (doubles each time)

static var level := Level.HIGH
static var scale := 1.0              ## governor result, multiplies the preset resolution
static var _slow := 0.0
static var _good := 0.0
static var _patience := 6.0
static var _avg := 1.0 / 60.0
static var _hold := 0.0
static var _next_hold := HOLD
static var _judge := 0.0             ## runs down after a step; at zero the step is judged
static var _before := 0.0            ## frame time and scale of the last state known to be worth its pixels
static var _kept := 1.0
static var _top := 9.0               ## highest scale worth trying; drops for good when a climb costs frames
static var _climbing := false        ## the step being judged was one up


## The saved level, or a guess: browsers and small GPUs start on medium.
static func pick() -> int:
	var q := int(Save.setting("quality"))
	if q >= 0:
		return q
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return Level.LOW
	return Level.MEDIUM if OS.has_feature("web") else Level.HIGH


static func apply(s: Session) -> void:
	level = pick() as Level
	var p: Dictionary = PRESETS[level]
	s.world.terrain.set_quality(p.terrain)
	s.world.scatter.set_quality(p.near, p.far)
	s.world.lighting.set_shadow_quality(p.shadows)
	s.ambient.count = p.npc
	s.get_viewport().msaa_3d = p.msaa
	scale = 1.0
	_kept = 1.0
	_top = 1.0 if level == Level.LOW else 9.0
	_slow = 0.0
	_good = 0.0
	_judge = 0.0
	_climbing = false
	_patience = 6.0
	_next_hold = HOLD
	_hold = 3.0                         # let things settle after loading
	resize(s.get_viewport())


static func resize(v: Viewport) -> void:
	var px: float = v.get_visible_rect().size.y * v.get_screen_transform().get_scale().y
	var want: float = PRESETS[level].lines
	v.scaling_3d_scale = clampf(minf(1.0, want / maxf(px, 1.0)) * scale, 0.35, 1.0)


## Call once per rendered frame with the real frame time. Lowers the 3D resolution while the game is slow, but only
## as long as that helps: if the limit is elsewhere (scripts, a 30 Hz screen) the pixels are given back.
static func govern(v: Viewport, dt: float) -> void:
	if dt > 0.25:
		return                          # a loading hitch or a hidden tab says nothing about the GPU
	_avg = lerpf(_avg, dt, 0.05)
	if _hold > 0.0:
		_hold -= dt
		return
	if _avg > 1.0 / 48.0:
		_slow += dt
		_good = 0.0
	elif _avg < 1.0 / 56.0:
		_good += dt
		_slow = maxf(0.0, _slow - dt)
	if _judge > 0.0:
		_judge -= dt
		if _judge > 0.0:
			return
		if _climbing:
			_climbing = false
			if _avg > _before * 1.1:
				_step_back(v)
			return
		if _avg < _before * 0.94:
			_kept = scale               # worth it; go on from here
			_before = _avg
		elif scale <= FLOOR:
			scale = _kept
			_hold = _next_hold
			_next_hold *= 2.0
			_slow = 0.0
			resize(v)
			return
	if _slow > 0.4 and scale > 1.0:
		_step_back(v)
	elif _slow > 0.9 and scale > FLOOR:
		if scale == _kept:
			_before = _avg
		scale = maxf(FLOOR, scale - (0.14 if _avg > 1.0 / 35.0 else 0.08))
		_slow = 0.0
		_judge = JUDGE
		_patience = minf(_patience * 2.0, 90.0)   # do not bounce up and down
		resize(v)
	elif _good > _patience and scale < 1.0:
		scale = minf(1.0, scale + 0.07)
		_kept = scale
		_good = 0.0
		resize(v)
	elif _good > 7.0 and scale >= 1.0 and scale < _top and v.scaling_3d_scale < 0.999:
		_before = _avg
		_climbing = true
		_judge = JUDGE
		scale += CLIMB
		_kept = scale
		_good = 0.0
		resize(v)


## The last step up was one too many. Undo it and never try again.
static func _step_back(v: Viewport) -> void:
	scale = maxf(1.0, scale - CLIMB)
	_top = scale
	_kept = scale
	_slow = 0.0
	resize(v)


static func fps() -> float:
	return 1.0 / _avg
