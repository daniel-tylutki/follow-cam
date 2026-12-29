class_name Coach
extends HudPart
## Teaches the controls one at a time, only when they are useful, and never again once done.

## id, text with %s for the control name, control label(s)
const TIPS := {
	"push": ["Hold %s to push off and tuck", ["tuck"]],
	"steer": ["%s carves. Hold a turn to lean in", ["steer"]],
	"jump": ["Hold %s to crouch, let go on the lip to pop", ["jump"]],
	"spin": ["In the air: %s spins, %s / %s flips", ["steer", "tuck", "brake"]],
	"grab": ["Hold %s in the air to grab", ["grab"]],
	"boost": ["Tricks fill your stoke. %s burns it for speed", ["boost"]],
	"power": ["Fast turn? Hold %s while steering, then release for a slingshot", ["brake"]],
	"butter": ["%s presses into a butter. Spin it with %s", ["press", "steer"]],
	"map": ["%s opens the trail map: fast travel, lifts, shots", ["map"]],
	"reset": ["Stuck? %s puts you back on your line", ["reset"]],
}
var _now := ""
var _t := 0.0
var _a := 0.0
var _gap := 1.5
var _use := 0.0
var _slow := 0.0


func _done(id: String) -> bool:
	return id in Save.data.tips


func _finish() -> void:
	Save.data.tips.append(_now)
	Save.touch()
	_now = ""
	_gap = 2.2
	_use = 0.0


func tick(dt: float) -> void:
	var s := hud.session.player.sim
	var i := s.input
	_t += dt
	_gap -= dt
	_slow = _slow + dt if s.speed() < 1.0 and not s.still and s.mode == RiderSim.Mode.GROUND else 0.0
	if _now == "" and _gap <= 0.0:
		_now = _pick(s)
		_t = 0.0
	if _now != "":
		var doing := false
		match _now:
			"push":
				doing = i.pitch > 0.5
			"steer":
				doing = absf(i.steer) > 0.5
			"jump":
				doing = s.mode == RiderSim.Mode.AIR and s.jumped
				_use += 0.5 if doing else 0.0
			"spin":
				doing = s.mode == RiderSim.Mode.AIR and (absf(i.steer) > 0.5 or absf(i.pitch) > 0.5)
			"grab":
				doing = s.grab > 0
			"boost":
				doing = s.boosting
			"power":
				doing = s.power > 0.3
			"butter":
				doing = s.press != 0.0
			"map", "reset":
				doing = _t > 6.0
		if doing:
			_use += dt
		if _use > 0.55 or _t > 14.0:
			_finish()
	_a = move_toward(_a, 1.0 if _now != "" else 0.0, dt * 4.0)
	queue_redraw()


func _pick(s: RiderSim) -> String:
	if s.still and not _done("push"):
		return "push"
	if s.mode == RiderSim.Mode.AIR and s.eta + s.air_time > 1.0:
		for id: String in ["spin", "grab"]:
			if not _done(id):
				return id
	if s.mode != RiderSim.Mode.GROUND:
		return ""
	if _slow > 3.0 and not _done("reset"):
		return "reset"
	var v := s.speed()
	if v > 5.0 and not _done("steer"):
		return "steer"
	if v > 10.0 and _done("steer") and not _done("jump"):
		return "jump"
	if v > 9.0 and _done("jump") and s.stoke > 0.3 and not _done("boost"):
		return "boost"
	if v > 13.0 and _done("boost") and not _done("power"):
		return "power"
	if v > 8.0 and _done("power") and not _done("butter"):
		return "butter"
	if _done("butter") and not _done("map"):
		return "map"
	return ""


func _draw() -> void:
	if _a <= 0.01 or _now == "":
		return
	var tip: Array = TIPS[_now]
	var keys: Array = tip[1].map(func(k: String) -> String: return Controls.label(k))
	var s: String = tip[0] % keys
	var w := UiKit.font(700).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var x := size.x * 0.5 - w * 0.5
	var y := 292.0 if hud.titles.busy() else 124.0
	draw_style_box(UiKit.box(Color(UiKit.INK, 0.78 * _a), 12), Rect2(x - 20, y - 28, w + 40, 43))
	draw_rect(Rect2(x - 20, y - 18, 4, 23), Color(UiKit.AMBER, _a))
	UiKit.text(self, Vector2(x, y), s, 20, Color(UiKit.PAPER, _a), 700, false, 0, 0)
