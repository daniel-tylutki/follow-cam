class_name TitleMenu
extends Menu
## Front page over the live mountain.


func _init() -> void:
	super()
	closable = false


func build() -> void:
	var logo := Logo.new()
	column.add_child(logo)
	column.add_child(UiKit.spacer(18))
	item("Drop in", func() -> void: main.go("ride"), 34)
	item("Shot list", func() -> void: main.go("shots"))
	item("One Take", func() -> void: main.start_one_take())
	item("Gear", func() -> void: main.go("gear"))
	item("How to ride", func() -> void: main.go("controls"))
	item("Options", func() -> void: main.go("options"))
	if not OS.has_feature("web"):
		item("Quit", func() -> void: get_tree().quit())
	hint = ("%s select    " % Controls.label("accept") if Controls.touch == null else "") + "★ %d collected" % Save.stars()


class Logo extends Control:
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(620, 188)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		UiKit.text(self, Vector2(0, 84), "FOLLOW", 104, UiKit.PAPER, 900, true, 0, 0)
		var w := UiKit.text(self, Vector2(0, 166), "CAM", 104, UiKit.AMBER, 900, true, 0, 0)
		draw_circle(Vector2(w + 34, 134), 15, UiKit.CORAL if fmod(_t, 1.2) < 0.75 else Color(UiKit.CORAL, 0.35))
		UiKit.text(self, Vector2(w + 64, 128), "SKI IT. SEND IT.", 17, Color(UiKit.PAPER, 0.9), 800, true, 0, 0, 1)
		UiKit.text(self, Vector2(w + 60, 151), "GET THE SHOT.", 17, Color(UiKit.PAPER, 0.9), 800, true, 0, 0, 1)
