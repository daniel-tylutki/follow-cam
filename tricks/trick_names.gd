class_name TrickNames
extends RefCounted
## What moves are called and what they are worth before landing quality and combo multiplier.

const GRABS := {
	false: ["", "Safety", "Mute", "Japan", "Tail Grab", "Truck Driver", "Stale", "Double Safety", "Rocket Air"],
	true: ["", "Indy", "Mute", "Melon", "Tail Grab", "Method", "Stalefish", "Nose Grab", "Rocket Air"],
}
## Longer names are harder grabs (the Shift variants).
const GRAB_VALUE := [0.0, 1.0, 1.0, 1.15, 1.1, 1.5, 1.35, 1.55, 1.7]
const TIMES := ["", "", "Double ", "Triple ", "Quad "]


## Half turns that count, with a forgiving margin.
static func half_turns(spin: float) -> int:
	return floori((absf(spin) + 0.62) / PI)


static func full_flips(flip: float) -> int:
	return floori((absf(flip) + 1.15) / TAU)


static func spin_points(halves: int) -> int:
	return [0, 100, 300, 560, 900, 1320, 1850][mini(halves, 6)] + maxi(0, halves - 6) * 620


static func flip_points(flips: int) -> int:
	return [0, 520, 1450, 2900][mini(flips, 3)] + maxi(0, flips - 3) * 1800


## Name for an aerial. Spin plus flip becomes the proper off-axis trick name.
static func aerial(spin: float, flip: float, grab: String, switch: bool, board: bool) -> String:
	var h := half_turns(spin)
	var f := full_flips(flip)
	var parts: PackedStringArray = []
	if switch:
		parts.append("Switch")
	if f > 0:
		var many: String = TIMES[mini(f, 4)]
		var back := flip > 0.0
		if h == 0:
			parts.append(many + ("Backflip" if back else "Frontflip"))
		else:
			var degrees := h * 180 + f * 360
			var kind := "Misty"
			if back:
				kind = ("Rodeo" if h == 1 else "Cork") if not board else ("Rodeo" if h <= 2 else "Cork")
			parts.append("%s%s %d" % [many, kind, degrees])
	elif h > 0:
		parts.append(str(h * 180))
	if grab != "":
		parts.append(grab)
	return " ".join(parts)


static func slide(yaw: float, press: float, board: bool) -> String:
	var q := posmod(roundi(yaw / (PI * 0.5)), 4)
	if absf(press) > 0.5 and q % 2 == 0:
		return "Nose Press" if press > 0.0 else "Tail Press"
	match q:
		0:
			return "50-50" if board else "Straight Slide"
		1:
			return "Lipslide" if board else "Left Slide"
		2:
			return "Switch 50-50" if board else "Switch Slide"
	return "Boardslide" if board else "Right Slide"
