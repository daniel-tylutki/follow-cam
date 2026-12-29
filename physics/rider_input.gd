class_name RiderInput
extends RefCounted
## One frame of rider controls. Filled by the player from keys/gamepad/touch, or by a bot.

var steer := 0.0          ## -1 left .. 1 right (spin in the air, balance on rails)
var pitch := 0.0          ## 1 forward (tuck / front flip), -1 back (brake / back flip)
var jump := false         ## held
var boost := false
var press := 0.0          ## -1 tail, 1 nose (butter on snow, switch-up on rails)
var grab := 0             ## 0 none, 1..8 see TrickNames.GRABS
var grab_alt := false
var interact := false     ## pressed this frame


func clear() -> void:
	steer = 0.0
	pitch = 0.0
	jump = false
	boost = false
	press = 0.0
	grab = 0
	grab_alt = false
	interact = false
