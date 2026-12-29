class_name Viewfinder
extends HudPart
## Camcorder overlay: frame corners, REC lamp, timecode. Quiet, but it says whose eyes these are.

var time := 0.0
var recording := true
var strength := 1.0


func tick(dt: float) -> void:
	time += dt
	queue_redraw()


func _draw() -> void:
	var c := Color(UiKit.PAPER, 0.55 * strength)
	var m := 26.0
	var l := 26.0
	for sx: float in [0.0, 1.0]:
		for sy: float in [0.0, 1.0]:
			var p := Vector2(lerpf(m, size.x - m, sx), lerpf(m, size.y - m, sy))
			var dx := l if sx == 0.0 else -l
			var dy := l if sy == 0.0 else -l
			draw_polyline(PackedVector2Array([p + Vector2(dx, 0), p, p + Vector2(0, dy)]), Color(UiKit.INK, 0.30 * strength), 5.0)
			draw_polyline(PackedVector2Array([p + Vector2(dx, 0), p, p + Vector2(0, dy)]), c, 2.0)
	if not recording:
		return
	draw_circle(Vector2(50, 51), 7.5, Color(UiKit.INK, 0.4))
	draw_circle(Vector2(50, 51), 5.5, UiKit.CORAL if fmod(time, 1.2) < 0.75 else Color(UiKit.CORAL, 0.25))
	var h := int(time) / 3600
	UiKit.text(self, Vector2(66, 57), "%02d:%02d:%02d:%02d" % [h, int(time) / 60 % 60, int(time) % 60, int(fmod(time, 1.0) * 24.0)], 16, Color(UiKit.PAPER, 0.9 * strength), 600, false, 0, 6, 1)
