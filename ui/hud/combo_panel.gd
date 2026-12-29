class_name ComboPanel
extends HudPart
## Trick names, the growing line and its timer at the bottom centre; the total score top right.

var _shown := 0.0
var _live := ""
var _live_a := 0.0
var _live_points := 0
var _rows: Array = []             ## [text, points, age, colour]
var _flash := 0.0
var _bank := ""
var _bank_t := 9.0
var _bank_good := true
var _score_pop := 0.0
var show_score := true


func bind(t: TrickTracker) -> void:
	t.trick.connect(_on_trick)
	t.banked.connect(func(points: int, _n: int, mult: int) -> void:
		_bank = "+%s" % UiKit.number(points)
		_bank_t = 0.0
		_bank_good = true
		_score_pop = 1.0
		if points >= 400:
			Sound.play("bank", clampf(0.3 + points / 20000.0, 0.3, 0.85), 1.0 + minf(mult, 10) * 0.02, 0.0))
	t.lost.connect(func(points: int) -> void:
		_bank = "%s lost" % UiKit.number(points)
		_bank_t = 0.0
		_bank_good = false
		_rows.clear()
		if points > 300:
			Sound.play("lose", 0.6))


func _on_trick(i: Dictionary) -> void:
	var c: Color = [UiKit.MIST, UiKit.ICE, UiKit.PAPER, UiKit.AMBER][clampi(i.grade, 0, 3)]
	var tag := ""
	if i.grade == 3 and i.points > 200:
		tag = "  PERFECT"
	elif i.grade == 1:
		tag = "  sketchy"
	_rows.push_front([i.name + tag, i.points, 0.0, c])
	if _rows.size() > 4:
		_rows.pop_back()
	_flash = 1.0
	Sound.play("score", 0.55, pow(2.0, minf(i.mult, 14) * 2.0 / 12.0) * 0.84, 0.0)


func reset() -> void:
	_rows.clear()
	_bank_t = 9.0
	_live_a = 0.0
	_shown = 0.0


func tick(dt: float) -> void:
	var t := hud.session.tracker
	if t.live != "":
		_live = t.live
		_live_points = t.live_points
	_live_a = move_toward(_live_a, 1.0 if t.live != "" else 0.0, dt * (9.0 if t.live != "" else 6.0))
	_shown = lerpf(_shown, t.score, 1.0 - exp(-9.0 * dt))
	if absf(_shown - t.score) < 1.0:
		_shown = t.score
	_flash = move_toward(_flash, 0.0, dt * 3.5)
	_score_pop = move_toward(_score_pop, 0.0, dt * 2.5)
	_bank_t += dt
	for r: Array in _rows:
		r[2] += dt
	_rows = _rows.filter(func(r: Array) -> bool: return r[2] < 3.4)
	queue_redraw()


func _draw() -> void:
	var t := hud.session.tracker
	var cx := size.x * 0.5
	var y := size.y - 66.0
	# --- the running line
	if t.combo.active():
		var total := "%s" % UiKit.number(t.combo.points)
		var grow := int(30 + 7 * _flash)
		var alone: bool = t.combo.mult <= 1
		var w := UiKit.text(self, Vector2(cx if alone else cx - 8, y), total, grow, UiKit.PAPER, 900, true, 1 if alone else 2, 8)
		if t.combo.mult > 1:
			var m := "×%d" % t.combo.mult
			var mw := UiKit.font(900, true).get_string_size(m, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			UiKit.slab(self, Rect2(cx, y - 28, mw + 20, 36), UiKit.CORAL.lerp(UiKit.AMBER, _flash))
			UiKit.text(self, Vector2(cx + 13, y), m, 30, UiKit.PAPER, 900, true, 0, 0)
		var k := clampf(t.combo.timer / Combo.GRACE, 0.0, 1.0)
		var bw := maxf(150.0, w + 60.0)
		draw_rect(Rect2(cx - bw * 0.5, y + 15, bw, 4), Color(UiKit.INK, 0.45))
		draw_rect(Rect2(cx - bw * 0.5 * k, y + 15, bw * k, 4), UiKit.AMBER if k > 0.35 else UiKit.CORAL)
		y -= 48
	elif _bank_t < 1.7:
		var a := smoothstep(1.7, 1.1, _bank_t)
		var pop := 1.0 + 0.35 * exp(-_bank_t * 9.0)
		var c := UiKit.AMBER if _bank_good else UiKit.MIST
		UiKit.text(self, Vector2(cx, y - _bank_t * (16.0 if _bank_good else -10.0)), _bank, int(38 * pop), Color(c, a), 900, true, 1, 9)
		y -= 52
	# --- landed tricks drift upward
	var yy := y - (42.0 if _live_a > 0.02 else 0.0)
	for r: Array in _rows:
		var a := smoothstep(3.4, 2.6, r[2]) * smoothstep(0.0, 0.08, r[2])
		var line: String = r[0]
		UiKit.text(self, Vector2(cx, yy), "%s   %s" % [line, UiKit.number(r[1])], int(21 + 6 * exp(-r[2] * 8.0)), Color(r[3], a), 800, true, 1, 7)
		yy -= 29.0
	# --- in progress
	if _live_a > 0.02:
		var s := _live
		if _live_points > 0:
			s += "   %s" % UiKit.number(_live_points)
		UiKit.text(self, Vector2(cx, y), s, 32, Color(UiKit.PAPER, _live_a), 900, true, 1, 9)
	# --- score
	if show_score:
		UiKit.text(self, Vector2(size.x - 48, 78), UiKit.number(int(_shown)), int(36 + 8 * _score_pop), UiKit.PAPER.lerp(UiKit.AMBER, _score_pop), 900, true, 2, 9)
		UiKit.text(self, Vector2(size.x - 48, 98), "SCORE", 12, Color(UiKit.PAPER, 0.85), 800, true, 2, 5, 2)
