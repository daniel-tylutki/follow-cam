class_name Captions
extends HudPart
## The friend's voice, typed out bottom left.

var _text := ""
var _t := 99.0
var _hold := 3.0


func say(line: String) -> void:
	_text = line
	_t = 0.0
	_hold = 2.2 + line.length() * 0.035


func tick(dt: float) -> void:
	_t += dt
	queue_redraw()


func _draw() -> void:
	if _t > _hold + 0.4:
		return
	var a := smoothstep(_hold + 0.4, _hold, _t) * smoothstep(0.0, 0.12, _t)
	var n := mini(_text.length(), int(_t * 46.0) + 1)
	var y := size.y - 56.0
	var f := UiKit.font(600, false)
	var w := f.get_string_size(_text.left(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	draw_style_box(UiKit.box(Color(UiKit.INK, 0.74 * a), 12), Rect2(44, y - 25, w + 46, 38))
	# a tiny camera in front of the line
	draw_rect(Rect2(56, y - 12, 13, 10), Color(UiKit.AMBER, a))
	draw_colored_polygon(PackedVector2Array([Vector2(70, y - 8), Vector2(75, y - 12), Vector2(75, y - 2), Vector2(70, y - 6)]), Color(UiKit.AMBER, a))
	UiKit.text(self, Vector2(82, y), _text.left(n), 18, Color(UiKit.PAPER, a), 600, false, 0, 0)
