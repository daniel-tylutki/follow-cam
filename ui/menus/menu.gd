class_name Menu
extends Control
## A screen of the menu: shaded left side, a column of controls, keyboard/gamepad/mouse friendly.
## Subclasses fill `column` in build(), which runs every time the menu opens.

var main: Main
var column := VBoxContainer.new()
var shade := TextureRect.new()
var first: Control = null
var closable := true
var hint := ""                  ## line at the bottom; {accept} and the like become button names
var _hint := UiKit.label("", 15, 600, Color(UiKit.PAPER, 0.8))
var _scroll := ScrollContainer.new()
var _back := UiKit.button("‹  Back", 24, func() -> void: main.back())      ## touch screens only: there is no Esc


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(UiKit.INK, 0.92), Color(UiKit.INK, 0.72), Color(UiKit.INK, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 256
	t.height = 4
	shade.texture = t
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.anchor_right = 0.72
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	_scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scroll.offset_left = 72
	_scroll.offset_top = 56
	_scroll.offset_right = -40
	_scroll.offset_bottom = -64
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_scroll)
	_slim_bar(_scroll.get_v_scroll_bar())
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 4)
	_scroll.add_child(column)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_hint.position = Vector2(74, -44)
	add_child(_hint)
	_back.focus_mode = Control.FOCUS_NONE
	_back.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_back.position = Vector2(56, -66)
	add_child(_back)
	visible = false


static func _slim_bar(bar: VScrollBar) -> void:
	bar.custom_minimum_size.x = 6
	bar.add_theme_stylebox_override("scroll", UiKit.box(Color(UiKit.PAPER, 0.10), 3, Vector4(3, 0, 3, 0)))
	for k in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(k, UiKit.box(Color(UiKit.AMBER, 0.85), 3, Vector4(3, 0, 3, 0)))


func build() -> void:
	pass


func open() -> void:
	for c in column.get_children():
		column.remove_child(c)
		c.queue_free()
	first = null
	build()
	visible = true
	show_hint()
	_back.visible = closable and Controls.touch != null
	_hint.visible = not _back.visible
	if first:
		first.grab_focus.call_deferred()


func close() -> void:
	visible = false


## Also called when the player switches between keyboard and gamepad.
func show_hint() -> void:
	_hint.text = Controls.fill_in(hint if hint != "" else ("{accept} select    {back} back" if closable else ""))


func _unhandled_input(e: InputEvent) -> void:
	if not is_visible_in_tree() or not closable:
		return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("pause"):
		get_viewport().set_input_as_handled()
		Sound.ui("back")
		main.back()


# --- builders ---------------------------------------------------------------------------------------------------
func heading(text: String, sub := "") -> void:
	column.add_child(UiKit.label(text, 54, 900, UiKit.PAPER, true))
	if sub != "":
		column.add_child(UiKit.label(sub, 18, 500, UiKit.MIST))
	column.add_child(UiKit.spacer(16))


func item(text: String, on_press: Callable, size := 27) -> Button:
	var b := UiKit.button(text, size, on_press)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(b)
	if first == null:
		first = b
	return b


func note(text: String, size := 16, color := UiKit.MIST, width := 460.0) -> Label:
	var l := UiKit.label(text, size, 500, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(l)
	return l


## A row that is changed with left and right.
func stepper(text: String, options: Array, index: int, on_change: Callable) -> Stepper:
	var s := Stepper.new()
	s.setup(text, options, index, on_change)
	column.add_child(s)
	if first == null:
		first = s
	return s
