class_name Stepper
extends Control
## "Label   < value >" row for menus. Left/right or clicks change it.

var text := ""
var options: Array = []
var index := 0
var _on_change := Callable()
var _over := -1


func setup(label: String, values: Array, start: int, on_change: Callable) -> void:
	text = label
	options = values
	index = clampi(start, 0, values.size() - 1)
	_on_change = on_change
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(480, 42)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	mouse_entered.connect(grab_focus)
	focus_entered.connect(func() -> void:
		Sound.ui("move")
		queue_redraw())
	focus_exited.connect(queue_redraw)


func change(by: int) -> void:
	index = posmod(index + by, options.size())
	Sound.ui("move")
	queue_redraw()
	_on_change.call(index)


func _gui_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_left", true):
		change(-1)
		accept_event()
	elif e.is_action_pressed("ui_right", true) or e.is_action_pressed("ui_accept"):
		change(1)
		accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		change(-1 if e.position.x < 270.0 and e.position.x > 200.0 else 1)
		accept_event()


func _draw() -> void:
	var on := has_focus()
	if on:
		draw_style_box(UiKit.box(UiKit.AMBER, 6), Rect2(Vector2.ZERO, size))
	var c := UiKit.INK if on else UiKit.PAPER
	UiKit.text(self, Vector2(18, 28), text, 20, c, 700, false, 0, 0)
	UiKit.text(self, Vector2(236, 28), "‹", 24, Color(c, 0.75), 800, false, 1, 0)
	UiKit.text(self, Vector2(size.x - 24, 28), "›", 24, Color(c, 0.75), 800, false, 1, 0)
	UiKit.text(self, Vector2((236 + size.x - 24) * 0.5, 28), str(options[index]), 20, c, 800, true, 1, 0)
