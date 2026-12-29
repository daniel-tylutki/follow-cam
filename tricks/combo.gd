class_name Combo
extends RefCounted
## The running line of tricks: points add up, every trick raises the multiplier, a bail loses it all.

const GRACE := 3.2           ## seconds on snow before the line is banked
const MAX_MULT := 20

var items: Array[Dictionary] = []   ## {name, points, grade}
var points := 0
var mult := 0
var timer := 0.0
var _used := {}              ## how often each trick was done lately, for staleness


func active() -> bool:
	return not items.is_empty()


func total() -> int:
	return points * maxi(mult, 1)


## Adds a finished trick and returns the points it was worth. Repeats are worth less.
func add(trick: String, base: int, grade := 2, counts := true) -> int:
	var seen: int = _used.get(trick, 0)
	var worth := int(roundf(base * maxf(0.35, 1.0 - 0.2 * seen) / 10.0)) * 10
	_used[trick] = seen + 1
	points += worth
	if counts:
		mult = mini(mult + 1, MAX_MULT)
	items.append({"name": trick, "points": worth, "grade": grade})
	timer = GRACE
	return worth


## How often this trick was done lately.
func seen(trick: String) -> int:
	return _used.get(trick, 0)


## Keeps the line open without adding a trick.
func hold() -> void:
	timer = maxf(timer, 0.8)


## Closes the line and returns its value.
func bank() -> int:
	var t := total()
	_clear()
	return t


func lose() -> int:
	var t := total()
	_clear()
	return t


## Old tricks slowly feel fresh again.
func refresh(names := 1) -> void:
	for k: String in _used.keys():
		_used[k] -= names
		if _used[k] <= 0:
			_used.erase(k)


func _clear() -> void:
	items.clear()
	points = 0
	mult = 0
	timer = 0.0
