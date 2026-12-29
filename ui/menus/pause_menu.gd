class_name PauseMenu
extends Menu
## Paused ride.


func build() -> void:
	heading("Paused", main.mode_title())
	item("Keep riding", func() -> void: main.back(), 32)
	if main.can_restart():
		item("Restart", func() -> void: main.restart())
	if main.can_open_map():
		item("Trail map", func() -> void: main.go("map"))
	item("Gear", func() -> void: main.go("gear"))
	item("How to ride", func() -> void: main.go("controls"))
	item("Options", func() -> void: main.go("options"))
	if main.in_mission():
		item("Leave shot", func() -> void: main.leave_mission())
	item("Back to title", func() -> void: main.to_title())
