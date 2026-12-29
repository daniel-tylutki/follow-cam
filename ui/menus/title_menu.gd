class_name TitleMenu
extends Menu
## Front page over the live mountain: a painted trail sign, one board per entry.

const POSTS := [64.0, 262.0]            ## where the two posts stand, measured from the left end of the boards


func _init() -> void:
	super()
	closable = false
	shade.visible = false
	column.add_theme_constant_override("separation", 7)
	var posts := Posts.new()
	posts.menu = self
	add_child(posts)
	move_child(posts, 0)


func build() -> void:
	column.add_child(NamePlate.new())
	_board("Drop in", "", 356, 66, 33, -0.7, func() -> void: main.go("ride"))
	var shots := 0
	for id: String in MapList.ids():
		shots += MapList.get_map(id).missions.size()
	_board("Shot list", "%d missions" % shots, 372, 52, 24, 0.5, func() -> void: main.go("shots"))
	_board("One Take", "endless run", 372, 52, 24, -0.4, func() -> void: main.start_one_take())
	_board("Gear", "", 324, 48, 22, 0.8, func() -> void: main.go("gear"))
	_board("How to ride", "", 334, 48, 22, -0.3, func() -> void: main.go("controls"))
	_board("Options", "", 320, 48, 22, 0.4, func() -> void: main.go("options"))
	if not OS.has_feature("web"):
		_board("Quit", "", 312, 44, 20, -0.9, func() -> void: get_tree().quit())


func _board(text: String, aside: String, wide: float, high: float, size: int, tilt: float, on_press: Callable) -> void:
	var b := Board.new()
	b.setup(text, aside, Vector2(wide, high), size, tilt, column.get_child_count())
	b.pressed.connect(on_press)
	column.add_child(b)
	if first == null:
		first = b


## Paint and carpentry shared by the parts of the sign.
class Wood:
	const GREEN := Color("234c43")
	const RED := Color("b8352c")            ## the board that is chosen
	const CREAM := Color("f7f1e1")
	const TIMBER := Color("6d5247")
	const TIMBER_DARK := Color("4c3a38")
	const SNOW := Color("ffffff")
	const SNOW_SHADE := Color("c9d2f0")

	## A filled shape with smooth edges.
	static func shape(c: CanvasItem, pts: PackedVector2Array, color: Color) -> void:
		c.draw_colored_polygon(pts, color)
		var edge := pts.duplicate()
		edge.append(pts[0])
		c.draw_polyline(edge, color, 1.0, true)

	static func shifted(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
		return Transform2D(0.0, by) * pts

	## Snow that settled on an upper edge from x0 to x1.
	static func snow(c: CanvasItem, x0: float, x1: float, y: float, deep: float, dice: int) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = dice * 7919
		var a := rng.randf() * TAU
		var top := PackedVector2Array()
		var low := PackedVector2Array()
		var n := maxi(int((x1 - x0) / 9.0), 6)
		for i in n + 1:
			var u := float(i) / n
			var x := lerpf(x0, x1, u)
			var round_end := sqrt(clampf(minf(u, 1.0 - u) * n / 2.0, 0.0, 1.0))
			top.append(Vector2(x, y - deep * round_end * (0.75 + 0.25 * sin(x * 0.045 + a))))
			low.append(Vector2(x, y + 1.0 + deep * 0.42 * round_end * maxf(0.0, sin(x * 0.09 + a * 2.0) + 0.35)))
		var under := low.duplicate()
		under.reverse()
		var all := top.duplicate()
		all.append_array(under)
		shape(c, shifted(all, Vector2(0, 2.0)), SNOW_SHADE)
		shape(c, all, SNOW)


class Posts extends Control:
	var menu: TitleMenu
	var _at := Vector2.INF

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_dt: float) -> void:
		if is_visible_in_tree() and menu.column.get_child_count() > 0:
			var at: Vector2 = (menu.column.get_child(0) as Control).global_position
			if at != _at:                      # laid out anew, or scrolled on a small window
				_at = at
				queue_redraw()

	func _draw() -> void:
		if menu.column.get_child_count() == 0:
			return
		var plate: Control = menu.column.get_child(0)
		var at := plate.global_position - global_position
		for i in 2:
			var x: float = at.x + POSTS[i]
			var y := at.y + 6.0
			draw_rect(Rect2(x - 11, y, 22, size.y - y), Wood.TIMBER)
			draw_rect(Rect2(x + 4, y, 7, size.y - y), Wood.TIMBER_DARK)
			Wood.snow(self, x - 14, x + 14, y, 11.0, i + 40)


## The board with the name of the game. The lettering is one pair of ski tracks (ui/logo.svg).
class NamePlate extends Control:
	const LOGO := preload("res://ui/logo.svg")

	func _init() -> void:
		custom_minimum_size = Vector2(470, 158)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(0, 24, 464, 126)
		var k := 9.0
		var pts := PackedVector2Array([r.position + Vector2(k, 0), Vector2(r.end.x - k, r.position.y), Vector2(r.end.x, r.position.y + k), r.end - Vector2(0, k),
				r.end - Vector2(k, 0), Vector2(k, r.end.y), Vector2(0, r.end.y - k), Vector2(0, r.position.y + k)])
		Wood.shape(self, Wood.shifted(pts, Vector2(0, 5)), Wood.GREEN.darkened(0.45))
		Wood.shape(self, pts, Wood.GREEN)
		var wide := 414.0
		draw_texture_rect(LOGO, Rect2(26, 29, wide, wide * LOGO.get_height() / LOGO.get_width()), false)
		Wood.snow(self, 4, r.end.x - 4, r.position.y, 13.0, 3)


## One entry: a board with a pointed end. The chosen one is red and pushed out toward the piste.
class Board extends Button:
	var _label := ""
	var _aside := ""
	var _size := 24
	var _tilt := 0.0
	var _dice := 0
	var _out := 0.0

	func setup(label: String, aside: String, box: Vector2, font_size: int, tilt: float, dice: int) -> void:
		_label = label
		_aside = aside
		_size = font_size
		_tilt = deg_to_rad(tilt)
		_dice = dice
		custom_minimum_size = box
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for k in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())
		mouse_entered.connect(grab_focus)
		focus_entered.connect(func() -> void:
			Sound.ui("move")
			_slide(1.0))
		focus_exited.connect(_slide.bind(0.0))
		pressed.connect(func() -> void: Sound.ui("ok"))

	func _slide(to: float) -> void:
		var t := create_tween().set_trans(Tween.TRANS_BACK if to > 0.0 else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		t.tween_method(func(v: float) -> void:
			_out = v
			queue_redraw(), _out, to, 0.16)

	func _draw() -> void:
		var h := size.y - 5.0
		var tip := size.x + _out * 16.0
		var neck := tip - h * 0.42
		var mid := h * 0.5
		draw_set_transform_matrix(Transform2D(_tilt, Vector2(POSTS[0], mid)) * Transform2D(0.0, Vector2(-POSTS[0], -mid)))      # nailed to the left post
		var paint: Color = Wood.RED if has_focus() else Wood.GREEN
		var pts := PackedVector2Array([Vector2(4, 0), Vector2(neck, 0), Vector2(tip, mid), Vector2(neck, h), Vector2(4, h), Vector2(0, h - 4), Vector2(0, 4)])
		Wood.shape(self, Wood.shifted(pts, Vector2(0, 5)), paint.darkened(0.45))
		Wood.shape(self, pts, paint)
		var f := UiKit.font(700)
		var base := mid + (f.get_ascent(_size) - f.get_descent(_size)) * 0.5 + 1.0
		var w := UiKit.text(self, Vector2(24, base), _label, _size, Wood.CREAM, 700, false, 0, 0)
		if _aside != "":
			UiKit.text(self, Vector2(24 + w + 14, base), _aside, 16, Color(Wood.CREAM, 0.85), 500, false, 0, 0)
		Wood.snow(self, 3, neck - 2, 0.0, 6.0, _dice)
