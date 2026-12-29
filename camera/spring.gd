class_name Spring
extends RefCounted
## Damped springs: the building block of everything that moves like a person holds it.

var x := 0.0
var v := 0.0
var freq := 2.0        ## oscillations per second
var damp := 0.7        ## 1 = no overshoot


func _init(f := 2.0, d := 0.7, start := 0.0) -> void:
	freq = f
	damp = d
	x = start


func step(target: float, dt: float) -> float:
	var w := TAU * freq
	# implicit integration: stable for any frame time
	var a := 1.0 + 2.0 * damp * w * dt + w * w * dt * dt
	v = (v + w * w * dt * (target - x)) / a
	x += v * dt
	return x


func kick(amount: float) -> void:
	v += amount


func reset(value := 0.0) -> void:
	x = value
	v = 0.0
