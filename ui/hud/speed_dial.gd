class_name SpeedDial
extends HudPart
## Speed and stoke (boost energy) in the bottom right corner. On touch screens the thumbs need that corner, so it
## moves up next to the score.

const SEGMENTS := 12
var speed := 0.0
var stoke := 0.0
var boosting := false
var _pulse := 0.0


func tick(dt: float) -> void:
	var s := hud.session.player.sim
	speed = lerpf(speed, s.speed() if s.mode != RiderSim.Mode.LIFT else 0.0, 1.0 - exp(-12.0 * dt))
	if s.stoke > stoke + 0.03:
		_pulse = 1.0
	stoke = s.stoke
	boosting = s.boosting
	_pulse = move_toward(_pulse, 0.0, dt * 2.0)
	queue_redraw()


func _draw() -> void:
	var units: String = Save.setting("units")
	var v := speed * (3.6 if units == "km/h" else 2.237)
	var at := Vector2(size.x - 48, size.y - 58) if Controls.touch == null else Vector2(size.x - 236, 92)
	var p := at + Vector2(0, -16)
	var hot := smoothstep(24.0, 36.0, speed)
	var w := UiKit.text(self, p + Vector2(-54, 0), str(int(v)), 62, UiKit.PAPER.lerp(UiKit.AMBER, hot), 900, true, 2, 10)
	UiKit.text(self, p + Vector2(-46, 0), units, 17, Color(UiKit.PAPER, 0.92), 700, true, 0, 6)
	var bw := 13.0
	var full := SEGMENTS * (bw + 4.0)
	var o := at - Vector2(full, 0)
	for i in SEGMENTS:
		var on := stoke * SEGMENTS - i
		var r := Rect2(o + Vector2(i * (bw + 4.0), 0), Vector2(bw, 12.0))
		UiKit.slab(self, r.grow(1.5), Color(UiKit.INK, 0.55))
		if on > 0.0:
			var c := UiKit.AMBER.lerp(UiKit.CORAL, float(i) / SEGMENTS)
			if boosting:
				c = c.lerp(Color.WHITE, 0.4 + 0.3 * sin(Time.get_ticks_msec() * 0.03 + i))
			c = c.lerp(Color.WHITE, _pulse * 0.6)
			UiKit.slab(self, Rect2(r.position, Vector2(bw * minf(on, 1.0), r.size.y)), c)
	if w < 0.0:
		return
	UiKit.text(self, o + Vector2(-8, 11), "STOKE", 13, Color(UiKit.PAPER, 0.9), 800, true, 2, 5, 1)
