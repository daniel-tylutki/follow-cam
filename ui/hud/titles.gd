class_name Titles
extends HudPart
## Big words: zone names, countdown, records, and the short prompt for the interact key.

var _title := ""
var _sub := ""
var _t := 99.0
var _hold := 3.0
var _splash := ""
var _splash_t := 99.0
var _splash_c := UiKit.PAPER
var _calls: Array = []
var prompt := ""
var _prompt_a := 0.0


func title(text: String, sub := "", hold := 3.0) -> void:
	_title = text
	_sub = sub
	_t = 0.0
	_hold = hold


## One huge word in the middle: countdown, GO, NEW GAP.
func splash(text: String, color := UiKit.PAPER) -> void:
	_splash = text
	_splash_t = 0.0
	_splash_c = color


## Small call-out next to the rider.
func call_out(text: String, good := true) -> void:
	_calls.push_front([text, 0.0, UiKit.AMBER if good else UiKit.CORAL])
	if _calls.size() > 2:
		_calls.pop_back()


func busy() -> bool:
	return _t < _hold + 0.6


func reset() -> void:
	_t = 99.0
	_splash_t = 99.0
	_calls.clear()


func tick(dt: float) -> void:
	_t += dt
	_splash_t += dt
	_prompt_a = move_toward(_prompt_a, 1.0 if prompt != "" else 0.0, dt * 6.0)
	for c: Array in _calls:
		c[1] += dt
	_calls = _calls.filter(func(c: Array) -> bool: return c[1] < 1.3)
	queue_redraw()


func _draw() -> void:
	var cx := size.x * 0.5
	if _t < _hold + 0.6:
		var a := smoothstep(_hold + 0.6, _hold, _t) * smoothstep(0.0, 0.25, _t)
		var slide := (1.0 - ease(clampf(_t / 0.5, 0.0, 1.0), 0.25)) * 46.0
		UiKit.text(self, Vector2(cx - slide, 172), _title, 58, Color(UiKit.PAPER, a), 900, true, 1, 12)
		var w := UiKit.font(900, true).get_string_size(_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 58).x
		UiKit.slab(self, Rect2(cx - w * 0.5 * a, 184, w * a, 5), Color(UiKit.CORAL, a))
		UiKit.text(self, Vector2(cx + slide, 216), _sub, 20, Color(UiKit.PAPER, a), 600, false, 1, 7)
	if _splash_t < 0.9:
		var a := smoothstep(0.9, 0.5, _splash_t)
		var s := int(120 * (1.0 + 0.5 * exp(-_splash_t * 11.0)))
		if _splash.length() > 5:
			s = int(s * 0.55)
		UiKit.text(self, Vector2(cx, size.y * 0.40), _splash, s, Color(_splash_c, a), 900, true, 1, 18)
	for i in _calls.size():
		var c: Array = _calls[i]
		var a := smoothstep(1.3, 0.8, c[1]) * smoothstep(0.0, 0.06, c[1])
		UiKit.text(self, Vector2(cx + 150, size.y * 0.52 - i * 32 - c[1] * 20.0), c[0], 23, Color(c[2], a), 900, true, 0, 8)
	if _prompt_a > 0.01 and prompt != "":
		var key := Controls.label("interact")
		var f := UiKit.font(700)
		var kw := f.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 22
		var tw := f.get_string_size(prompt, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		var full := kw + tw + 40
		var x := cx - full * 0.5
		var y := size.y - (170.0 if hud.session.tracker.combo.active() else 62.0)
		draw_style_box(UiKit.box(Color(UiKit.INK, 0.80 * _prompt_a), 12), Rect2(x, y - 26, full, 42))
		draw_style_box(UiKit.box(Color(UiKit.AMBER, _prompt_a), 7), Rect2(x + 9, y - 18, kw, 26))
		UiKit.text(self, Vector2(x + 9 + kw * 0.5, y + 1), key, 17, Color(UiKit.INK, _prompt_a), 800, false, 1, 0)
		UiKit.text(self, Vector2(x + kw + 22, y + 2), prompt, 19, Color(UiKit.PAPER, _prompt_a), 700, false, 0, 0)
