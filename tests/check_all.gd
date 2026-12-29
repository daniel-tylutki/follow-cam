extends Node
## Loads every script, scene, shader and model in the project and fails on the first broken one.
## godot --headless --path . res://tests/check_all.tscn

const SKIP := ["res://addons", "res://.godot", "res://build", "res://tools"]
var bad := 0
var seen := 0


func _ready() -> void:
	_walk("res://")
	print("CHECK ", "OK" if bad == 0 else "FAILED", ": ", seen, " resources, ", bad, " broken")
	get_tree().quit(1 if bad > 0 else 0)


func _walk(dir: String) -> void:
	for s in SKIP:
		if dir.begins_with(s):
			return
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() in ["gd", "tscn", "tres", "gdshader", "glb", "wav", "ogg", "png", "svg", "woff2"]:
			_check(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_walk(dir.path_join(d))


func _check(path: String) -> void:
	if path.contains("/maps/data/") and path.ends_with(".png") and not ResourceLoader.exists(path):
		return
	seen += 1
	var r := load(path)
	if r == null or (r is GDScript and not (r as GDScript).can_instantiate() and not (r as GDScript).is_abstract()):
		bad += 1
		print("BROKEN ", path)
	elif r is Shader:
		pass
