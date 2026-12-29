class_name LoadingScreen
extends Control
## Green screen, painted like the trail sign of the title, with a skier's line drawn as the bar fills.

var progress := 0.0
var label := ""
var _title := ""
var _a := 1.0


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func start(title: String) -> void:
	_title = title
	progress = 0.0
	label = ""
	_a = 1.0
	visible = true
	queue_redraw()


func update_to(p: float, text: String) -> void:
	progress = p
	label = text
	queue_redraw()


func finish() -> void:
	var t := create_tween().set_ignore_time_scale()
	t.tween_method(func(v: float) -> void:
		_a = v
		queue_redraw(), 1.0, 0.0, 0.45)
	t.tween_callback(func() -> void: visible = false)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(TitleMenu.Wood.GREEN, _a))
	var c := size * 0.5
	UiKit.text(self, c + Vector2(0, -34), _title, 52, Color(TitleMenu.Wood.CREAM, _a), 700, false, 1, 0)
	var w := 420.0
	var pts := PackedVector2Array()
	var done := PackedVector2Array()
	for i in 61:
		var u := i / 60.0
		var p := c + Vector2(-w * 0.5 + w * u, 18 + sin(u * TAU * 2.5) * 9.0)
		pts.append(p)
		if u <= progress:
			done.append(p)
	draw_polyline(pts, Color(TitleMenu.Wood.CREAM, 0.16 * _a), 4.0, true)
	if done.size() > 1:
		draw_polyline(done, Color(TitleMenu.Wood.CREAM, _a), 4.0, true)
		draw_circle(done[-1], 6.0, Color(TitleMenu.Wood.CREAM, _a))
	UiKit.text(self, c + Vector2(0, 66), label, 17, Color(TitleMenu.Wood.CREAM, 0.85 * _a), 600, false, 1, 0)
