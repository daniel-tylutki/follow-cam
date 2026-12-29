extends Node
## Autoload "Save": settings and progress, kept in user:// (IndexedDB in the browser).

signal changed

const PATH := "user://follow_cam.json"
const FRESH := {
	"version": 1,
	"settings": {"quality": -1, "music": 0.7, "sfx": 0.9, "fov": 1.0, "shake": 1.0, "assist": true, "captions": true, "units": "km/h", "wind_lines": true, "invert": false, "stats": false},
	"gear": {"board": false, "goofy": false, "outfit": 0, "hat": 0},
	"medals": {},        # mission id -> 1 bronze, 2 silver, 3 gold
	"best": {},          # mission id -> best value
	"reels": {},         # map id -> found indices
	"gaps": [],
	"one_take": {"distance": 0, "score": 0},
	"records": {"air": 0.0, "combo": 0, "speed": 0.0, "grind": 0.0, "trick": 0, "trick_name": ""},
	"totals": {"distance": 0.0, "tricks": 0, "bails": 0, "time": 0.0},
	"tips": [],
	"last_map": "kestrel",
}

var data: Dictionary = FRESH.duplicate(true)
var enabled := true              ## tests switch this off so they never touch the player's file
var _dirty := false
var _wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if FileAccess.file_exists(PATH):
		var got = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if got is Dictionary:
			_merge(data, got)


## Copies known keys only, so an old or damaged file can never break the game.
func _merge(into: Dictionary, from: Dictionary) -> void:
	for k in from:
		if into.get(k) is Dictionary and from[k] is Dictionary and not (into[k] as Dictionary).is_empty():
			_merge(into[k], from[k])
		elif not into.has(k) or typeof(into[k]) == typeof(from[k]) or (into[k] is int and from[k] is float):
			into[k] = int(from[k]) if into.get(k) is int and from[k] is float else from[k]


func touch() -> void:
	_dirty = true
	changed.emit()


func _process(dt: float) -> void:
	_wait -= dt
	if _dirty and _wait <= 0.0:
		_wait = 2.0
		flush()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if _dirty:
			flush()


func flush() -> void:
	_dirty = false
	if not enabled:
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data, "\t"))


# --- settings ------------------------------------------------------------------------------------------------
func setting(key: String) -> Variant:
	return data.settings[key]


func set_setting(key: String, value: Variant) -> void:
	data.settings[key] = value
	touch()


# --- progress ------------------------------------------------------------------------------------------------
func medal(id: String) -> int:
	return int(data.medals.get(id, 0))


## Stores a mission result. Returns true for a new personal best.
func record_mission(id: String, medal_won: int, value: float, lower_is_better: bool) -> bool:
	if medal_won > medal(id):
		data.medals[id] = medal_won
	var old = data.best.get(id)
	var better: bool = old == null or (value < old if lower_is_better else value > old)
	if better and medal_won > 0:
		data.best[id] = snappedf(value, 0.01)
	touch()
	return better


## Shots collected: gold counts 3, silver 2, bronze 1, a film can 1. Unlocks outfits and maps.
func stars() -> int:
	var n := 0
	for id in data.medals:
		n += int(data.medals[id])
	for m in data.reels:
		n += (data.reels[m] as Array).size()
	return n


func reels(map_id: String) -> Array:
	if not data.reels.has(map_id):
		data.reels[map_id] = []
	return data.reels[map_id]


func find_reel(map_id: String, index: int) -> bool:
	var list := reels(map_id)
	for v in list:
		if int(v) == index:
			return false
	list.append(index)
	touch()
	return true


func find_gap(gap_name: String) -> bool:
	if gap_name in data.gaps:
		return false
	data.gaps.append(gap_name)
	touch()
	return true


## Keeps the higher value; returns true if it was beaten.
func record(key: String, value: float) -> bool:
	if value > data.records[key]:
		data.records[key] = snappedf(value, 0.01) if data.records[key] is float else int(value)
		touch()
		return true
	return false
