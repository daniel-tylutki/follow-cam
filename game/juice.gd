class_name Juice
extends Node
## Time tricks: hit-stop on heavy moments and short slow motion on huge ones.
## Works on Engine.time_scale but counts unscaled seconds, so effects always end.

var _left := 0.0        ## seconds the effect still holds
var _out := 0.0         ## seconds of easing back that remain after that
var _ease := 0.0
var _scale := 1.0


func _init() -> void:
	name = "Juice"


## Freeze for a handful of frames.
func stop(seconds: float) -> void:
	_hold(0.04, seconds, 0.0)


## Slow motion that eases back to normal over `ease_out` seconds.
func slow(time_scale: float, seconds: float, ease_out := 0.35) -> void:
	_hold(time_scale, seconds, ease_out)


func _hold(s: float, seconds: float, ease_out: float) -> void:
	if _left > 0.0 and s >= _scale:
		return
	_scale = s
	_left = seconds
	_ease = ease_out
	_out = ease_out


func clear() -> void:
	_left = 0.0
	_out = 0.0
	Engine.time_scale = 1.0


## `real` is the frame time as the player's clock sees it.
func tick(real: float) -> void:
	if _left > 0.0:
		_left -= real
		Engine.time_scale = _scale
	elif _out > 0.0:
		_out -= real
		Engine.time_scale = lerpf(1.0, _scale, clampf(_out / _ease, 0.0, 1.0))
	else:
		Engine.time_scale = 1.0
