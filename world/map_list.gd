class_name MapList
extends RefCounted
## The mountains that exist, read once from their JSON headers.

const DIR := "res://world/maps/data/"
const IDS := ["kestrel", "starlight", "fang"]
static var _maps := {}


static func ids() -> Array:
	return IDS.filter(func(id: String) -> bool: return FileAccess.file_exists(DIR + id + ".json"))


static func get_map(id: String) -> Dictionary:
	if not _maps.has(id):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + id + ".json"))
		_maps[id] = {"id": id, "title": d.title, "tagline": d.tagline, "kind": d.kind, "vert": d.vert, "conditions": d.conditions,
				"missions": d.missions, "reels": d.reels.size(), "picture": DIR + id + "_map.png", "music": d.get("music", "first_chair")}
	return _maps[id]


static func mission(id: String) -> Array:
	for m: String in ids():
		for q: Dictionary in get_map(m).missions:
			if q.id == id:
				return [m, q]
	return []
