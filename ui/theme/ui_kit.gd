class_name UiKit
extends RefCounted
## Fonts, colours and small builders shared by every screen. One place to change the look.

const INK := Color("141b35")
const NAVY := Color("243056")
const PAPER := Color("f6f8ff")
const MIST := Color("c3cce6")
const AMBER := Color("ffb347")
const CORAL := Color("ff5a4e")
const ICE := Color("7fd4ff")
const MINT := Color("5fe0a8")
const MEDALS := [Color("8b94b3"), Color("d98f5c"), Color("cfd8ea"), Color("ffcf4d")]
const MEDAL_NAMES := ["", "Bronze", "Silver", "Gold"]

static var _fonts := {}


static func font(weight := 600, italic := false, spacing := 0) -> Font:
	var key := "%d%s%d" % [weight, italic, spacing]
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = load("res://ui/fonts/Inter.woff2")
		var ts := TextServerManager.get_primary_interface()
		f.variation_opentype = {ts.name_to_tag("wght"): weight, ts.name_to_tag("opsz"): 32 if weight > 700 else 18}
		if italic:
			f.variation_transform = Transform2D(Vector2(1, 0.19), Vector2(0, 1), Vector2.ZERO)
		f.spacing_glyph = spacing
		_fonts[key] = f
	return _fonts[key]


static func label(text: String, size := 20, weight := 600, color := PAPER, italic := false, spacing := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font(weight, italic, spacing))
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func outlined(l: Label, width := 8, color := INK) -> Label:
	l.add_theme_constant_override("outline_size", width)
	l.add_theme_color_override("font_outline_color", color)
	return l


static func box(color: Color, radius := 10, pad := Vector4(16, 10, 16, 10)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad.x
	s.content_margin_top = pad.y
	s.content_margin_right = pad.z
	s.content_margin_bottom = pad.w
	s.anti_aliasing_size = 0.6
	return s


static func panel(color := Color(INK, 0.82), radius := 14, pad := Vector4(22, 18, 22, 18)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius, pad))
	return p


## A menu button: quiet until focused, then a solid slab with a slanted accent.
static func button(text: String, size := 26, on_press := Callable()) -> Button:
	var b := Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", font(800, true))
	b.add_theme_font_size_override("font_size", size)
	for k in ["font_color", "font_pressed_color"]:
		b.add_theme_color_override(k, PAPER)
	for k in ["font_hover_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, INK)
	b.add_theme_color_override("font_disabled_color", Color(MIST, 0.45))
	var pad := Vector4(18, 7, 26, 8)
	b.add_theme_stylebox_override("normal", box(Color(INK, 0.0), 6, pad))
	b.add_theme_stylebox_override("disabled", box(Color(INK, 0.0), 6, pad))
	b.add_theme_stylebox_override("hover", box(AMBER, 6, pad))
	b.add_theme_stylebox_override("pressed", box(CORAL, 6, pad))
	b.add_theme_stylebox_override("focus", box(AMBER, 6, pad))
	b.mouse_entered.connect(func() -> void:
		if not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			b.grab_focus())
	b.focus_entered.connect(func() -> void: Sound.ui("move"))
	b.pressed.connect(func() -> void: Sound.ui("ok"))
	if on_press.is_valid():
		b.pressed.connect(on_press)
	return b


static func spacer(h := 10.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


static func full(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c


static func number(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.right(3) + out
		s = s.left(s.length() - 3)
	return ("-" if n < 0 else "") + s + out


static func clock(t: float) -> String:
	return "%d:%05.2f" % [int(t) / 60, fmod(t, 60.0)]


## Draws one line of outlined text on any canvas item. align: 0 left, 1 centre, 2 right. Returns its width.
static func text(c: CanvasItem, pos: Vector2, s: String, size: int, color := PAPER, weight := 800, italic := false, align := 0, outline := 7, spacing := 0) -> float:
	if s == "" or color.a <= 0.01:
		return 0.0
	var f := font(weight, italic, spacing)
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(pos.x - (w * 0.5 if align == 1 else (w if align == 2 else 0.0)), pos.y)
	if outline > 0:
		c.draw_string_outline(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(INK, color.a * 0.82))
	c.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
	return w


## A slanted bar, the shape used for meters and tags.
static func slab(c: CanvasItem, r: Rect2, color: Color, lean := 0.22) -> void:
	if r.size.x < 0.5:
		return
	var k := r.size.y * lean
	c.draw_colored_polygon(PackedVector2Array([r.position + Vector2(k, 0), r.position + Vector2(r.size.x + k, 0),
			r.position + Vector2(r.size.x, r.size.y), r.position + Vector2(0, r.size.y)]), color)
