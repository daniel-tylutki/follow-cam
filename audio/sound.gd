extends Node
## Autoload "Sound": loops shaped by the riding, one-shots, interface clicks and music.
##
## The browser build plays "samples" (no bus effects, no generators), so all character is baked into the files and
## the game only moves volume and pitch. Music is two loops in sync: the full mix and an airy version for big jumps.

const SFX := "res://audio/sfx/"
const MUSIC := "res://audio/music/"
const LOOPS := ["wind_low", "wind_high", "glide", "carve", "powder", "ice", "grind_metal", "grind_wood", "rumble", "lift_hum"]
const VOICES := 12
## Headroom. There is no limiter in the browser, so the three layers have to fit together by themselves:
## music sits near -20 dB, the ride loops grow up to it at full speed, hits come out on top.
const LOOP_GAIN := 0.47
const SHOT_GAIN := 0.70

var muted_world := false                 ## menus duck the mountain
var _loops := {}
var _loop_vol := {}
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _cache := {}
var _full := AudioStreamPlayer.new()
var _air := AudioStreamPlayer.new()
var _track := ""
var _air_mix := 0.0
var _duck := 0.0
var _music_fade := 1.0
var _music_to := 1.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for n: String in ["Music", "Sfx"]:
		if AudioServer.get_bus_index(n) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
	for id: String in LOOPS:
		var p := AudioStreamPlayer.new()
		p.stream = _stream(SFX + id)
		p.bus = "Sfx"
		p.volume_db = -80.0
		add_child(p)
		_loops[id] = p
		_loop_vol[id] = 0.0
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "Sfx"
		add_child(p)
		_voices.append(p)
	for p: AudioStreamPlayer in [_full, _air]:
		p.bus = "Music"
		add_child(p)
	apply_volumes()


func apply_volumes() -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(maxf(float(Save.setting("music")), 0.0001)))
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Sfx"), linear_to_db(maxf(float(Save.setting("sfx")), 0.0001)))


func _stream(path: String) -> AudioStream:
	if not _cache.has(path):
		_cache[path] = load(path + ".wav") if ResourceLoader.exists(path + ".wav") else null
		if _cache[path] == null:
			push_warning("Missing sound: " + path)
	return _cache[path]


## Loads every sound effect ahead of time. Browsers also decode them now, not in the middle of a landing.
func prepare() -> void:
	for f in ResourceLoader.list_directory(SFX):
		if f.ends_with(".wav"):
			_register(_stream(SFX + f.get_basename()))


## The same for one music track (full mix and airy version).
func prepare_music(track: String) -> void:
	for ending: String in ["", "_air"]:
		_register(_stream(MUSIC + track + ending))


func _register(s: AudioStream) -> void:
	if s != null and OS.has_feature("web") and not AudioServer.is_stream_registered_as_sample(s):
		AudioServer.register_stream_as_sample(s)


# --- one-shots ------------------------------------------------------------------------------------------------
func play(id: String, volume := 1.0, pitch := 1.0, wobble := 0.05) -> void:
	var s := _stream(SFX + id)
	if s == null or volume <= 0.01:
		return
	var p := _voices[_next]
	_next = (_next + 1) % VOICES
	p.stream = s
	p.volume_db = linear_to_db(volume * SHOT_GAIN)
	p.pitch_scale = maxf(0.05, pitch * _rng.randf_range(1.0 - wobble, 1.0 + wobble))
	p.play()


func any(prefix: String, variants: Array, volume := 1.0, pitch := 1.0) -> void:
	play(prefix + "_" + str(variants[_rng.randi() % variants.size()]), volume, pitch)


func ui(id: String) -> void:
	play("ui_" + id, 0.7, 1.0, 0.0)


# --- loops ----------------------------------------------------------------------------------------------------
## Sets the target loudness (0..1, linear) and pitch of a loop; the change is smoothed here.
func loop(id: String, volume: float, pitch := 1.0) -> void:
	_loop_vol[id] = clampf(volume, 0.0, 1.5) * LOOP_GAIN
	(_loops[id] as AudioStreamPlayer).pitch_scale = clampf(pitch, 0.3, 3.0)


func silence() -> void:
	for id: String in LOOPS:
		_loop_vol[id] = 0.0


func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.05) if Engine.time_scale < 1.0 else dt
	real = minf(real, 0.1)
	for id: String in LOOPS:
		var p: AudioStreamPlayer = _loops[id]
		var want: float = 0.0 if muted_world else _loop_vol[id]
		var have := db_to_linear(p.volume_db) if p.playing else 0.0
		have = lerpf(have, want, 1.0 - exp(-13.0 * real))
		if have < 0.004 and want < 0.004:
			if p.playing:
				p.stop()
			continue
		p.volume_db = linear_to_db(maxf(have, 0.0002))
		if not p.playing and is_inside_tree():
			p.play(_rng.randf() * 2.0)
	_music_fade = move_toward(_music_fade, _music_to, real * 1.4)
	_duck = move_toward(_duck, 0.0, real * 1.2)
	if _full.playing:
		var level := 0.62 * _music_fade * (1.0 - 0.6 * _duck)
		_full.volume_db = linear_to_db(maxf(level * cos(_air_mix * PI * 0.5), 0.0002))
		_air.volume_db = linear_to_db(maxf(level * 1.25 * sin(_air_mix * PI * 0.5), 0.0002))
		if _music_to == 0.0 and _music_fade == 0.0:
			_full.stop()
			_air.stop()


# --- music ------------------------------------------------------------------------------------------------------
func music(track: String) -> void:
	_music_to = 1.0
	if track == _track and _full.playing:
		return
	_track = track
	_full.stop()
	_air.stop()
	if track == "":
		return
	_full.stream = _stream(MUSIC + track)
	_air.stream = _stream(MUSIC + track + "_air")
	_music_fade = 0.0
	_full.volume_db = -80.0
	_air.volume_db = -80.0
	_full.play()
	_air.play()


func music_off() -> void:
	_music_to = 0.0


## 0 = full track, 1 = only the airy version (big jumps, slow motion).
func set_air(amount: float, dt: float) -> void:
	_air_mix = lerpf(_air_mix, clampf(amount, 0.0, 1.0), 1.0 - exp(-5.0 * dt))


func duck(amount := 1.0) -> void:
	_duck = maxf(_duck, amount)
