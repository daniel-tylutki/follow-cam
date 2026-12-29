class_name MapCard
extends Button
## A mountain as a postcard: picture, name, what to expect, how much has been found.
## The pictures are frames from the game itself (tools/build/postcards.sh).

var info: Dictionary
var _pic: Texture2D


func setup(map_info: Dictionary) -> void:
	info = map_info
	custom_minimum_size = Vector2(258, 318)
	focus_mode = Control.FOCUS_ALL
	for path: String in ["res://ui/cards/%s.webp" % info.id, info.picture]:
		if ResourceLoader.exists(path):
			_pic = load(path)
			break
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(k, StyleBoxEmpty.new())
	mouse_entered.connect(grab_focus)
	focus_entered.connect(func() -> void: Sound.ui("move"))
	pressed.connect(func() -> void: Sound.ui("ok"))


func _draw() -> void:
	var on := has_focus()
	var r := Rect2(Vector2.ZERO, size).grow(0.0 if on else -4.0)
	draw_style_box(UiKit.box(UiKit.AMBER if on else Color(UiKit.NAVY, 0.92), 14), r)
	var pic := Rect2(r.position + Vector2(7, 7), Vector2(r.size.x - 14, 192))
	if _pic:
		var tw := float(_pic.get_width())
		var th := minf(tw * pic.size.y / pic.size.x, _pic.get_height())
		draw_texture_rect_region(_pic, pic, Rect2(0, (_pic.get_height() - th) * 0.2, tw, th))
	var ink := UiKit.INK if on else UiKit.PAPER
	var soft := Color(ink, 0.78)
	UiKit.text(self, r.position + Vector2(16, 228), info.title, 25, ink, 900, true, 0, 0)
	var wide := UiKit.font(600).get_string_size(info.tagline, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	UiKit.text(self, r.position + Vector2(17, 250), info.tagline, floori(13.0 * minf(1.0, (r.size.x - 32.0) / wide)), soft, 600, false, 0, 0)
	UiKit.text(self, r.position + Vector2(17, 280), info.kind, 13, ink, 800, true, 0, 0)
	UiKit.text(self, r.position + Vector2(r.size.x - 16, 280), "%s drop" % info.vert, 13, soft, 700, false, 2, 0)
	var found := (Save.data.reels.get(info.id, []) as Array).size()
	UiKit.text(self, r.position + Vector2(17, 301), "Film cans %d / %d" % [found, info.reels], 13, soft, 600, false, 0, 0)
