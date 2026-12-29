class_name HudPart
extends Control
## Base of the hand-drawn HUD pieces: full-screen, never eats clicks, redraws every frame while visible.

var hud: Hud


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func tick(_dt: float) -> void:
	queue_redraw()
