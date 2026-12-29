class_name OptionsMenu
extends Menu
## Sound, camera, assists and graphics. Everything applies at once.

const STEPS := [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1.0]


func build() -> void:
	heading("Options")
	var pct := STEPS.map(func(v: float) -> String: return "%d%%" % roundi(v * 100))
	_scale("Music", "music", pct, STEPS)
	_scale("Sound", "sfx", pct, STEPS)
	var feel := [0.0, 0.35, 0.7, 1.0, 1.4]
	_scale("Camera sway", "shake", ["Off", "Soft", "Less", "Handheld", "Wild"], feel)
	_scale("Speed zoom", "fov", ["Off", "Soft", "Less", "Full", "Wild"], feel)
	_toggle("Speed streaks", "wind_lines")
	_toggle("Trick assist", "assist")
	_toggle("Friend's captions", "captions")
	stepper("Speed in", ["km/h", "mph"], 0 if Save.setting("units") == "km/h" else 1, func(i: int) -> void: Save.set_setting("units", ["km/h", "mph"][i]))
	stepper("Graphics", ["Auto", "Low", "Medium", "High"], int(Save.setting("quality")) + 1, func(i: int) -> void: _store("quality", i - 1))
	_toggle("Show performance", "stats")
	if not OS.has_feature("web"):
		stepper("Window", ["Windowed", "Full screen"], 1 if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else 0, func(i: int) -> void:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if i == 1 else DisplayServer.WINDOW_MODE_WINDOWED))
	column.add_child(UiKit.spacer(10))
	item("Done", func() -> void: main.back(), 24)


func _store(key: String, v: Variant) -> void:
	Save.set_setting(key, v)
	Sound.apply_volumes()
	if main.session:
		main.session.apply_settings()


func _scale(text: String, key: String, names: Array, values: Array) -> void:
	var at := 0
	for i in values.size():
		if absf(values[i] - float(Save.setting(key))) < absf(values[at] - float(Save.setting(key))):
			at = i
	stepper(text, names, at, func(i: int) -> void: _store(key, values[i]))


func _toggle(text: String, key: String) -> void:
	stepper(text, ["Off", "On"], 1 if Save.setting(key) else 0, func(i: int) -> void: _store(key, i == 1))
