class_name TouchPad
extends Control
## On-screen controls for phones and tablets: a floating stick on the left, buttons on the right.

const R := 74.0
var _stick_id := -1
var _origin := Vector2.ZERO
var _stick := Vector2.ZERO
var _held := {}                 ## touch index -> button id


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	name = "TouchPad"


static func wanted() -> bool:
	return DisplayServer.is_touchscreen_available() and (OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile"))


func _buttons() -> Dictionary:
	var w := size.x
	var h := size.y
	return {"jump": [Vector2(w - 120, h - 130), 66.0], "boost": [Vector2(w - 262, h - 92), 46.0], "grab": [Vector2(w - 232, h - 222), 46.0],
		"butter": [Vector2(w - 100, h - 276), 40.0], "interact": [Vector2(w * 0.5, h * 0.70), 60.0], "pause": [Vector2(w - 52, 140), 28.0], "reset": [Vector2(52, 200), 28.0]}


func _hit(p: Vector2) -> String:
	var b := _buttons()
	for id: String in b:
		if p.distance_to(b[id][0]) < b[id][1] * 1.25:
			return id
	return ""


func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventScreenTouch:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		if e.pressed:
			var id := _hit(p)
			if id != "":
				_held[e.index] = id
				_press(id, true)
			elif p.x < size.x * 0.5 and _stick_id < 0:
				_stick_id = e.index
				_origin = p
				_stick = Vector2.ZERO
		else:
			if _held.has(e.index):
				_press(_held[e.index], false)
				_held.erase(e.index)
			if e.index == _stick_id:
				_stick_id = -1
				_stick = Vector2.ZERO
		queue_redraw()
	elif e is InputEventScreenDrag and e.index == _stick_id:
		var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * e.position
		_stick = ((p - _origin) / R).limit_length(1.0)
		queue_redraw()


## Buttons that stand for a key are sent as real events, because menus and the pause listen for events.
func _press(id: String, down: bool) -> void:
	if id not in ["interact", "pause", "reset"]:
		return
	var e := InputEventAction.new()
	e.action = id
	e.pressed = down
	Input.parse_input_event(e)


func fill(inp: RiderInput) -> void:
	var on := _held.values()
	if _stick_id >= 0:
		inp.steer = _stick.x if absf(_stick.x) > 0.15 else 0.0
		inp.pitch = -_stick.y if absf(_stick.y) > 0.45 else 0.0
	inp.jump = inp.jump or "jump" in on
	inp.boost = inp.boost or "boost" in on
	if "grab" in on:
		# the stick direction picks the grab
		inp.grab = 1
		if _stick.length() > 0.4:
			inp.grab = 1 + posmod(roundi(_stick.angle() / (PI * 0.5)), 4)
	if "butter" in on:
		inp.press = -1.0


func _draw() -> void:
	if _stick_id >= 0:
		draw_circle(_origin, R, Color(UiKit.INK, 0.25))
		draw_arc(_origin, R, 0, TAU, 40, Color(UiKit.PAPER, 0.6), 2.5, true)
		draw_circle(_origin + _stick * R, 28, Color(UiKit.PAPER, 0.65))
	var on := _held.values()
	var b := _buttons()
	for id: String in b:
		if id == "interact":
			continue
		var c := UiKit.AMBER if id in on else UiKit.PAPER
		draw_circle(b[id][0], b[id][1], Color(UiKit.INK, 0.30))
		draw_arc(b[id][0], b[id][1], 0, TAU, 40, Color(c, 0.75), 2.5, true)
		UiKit.text(self, b[id][0] + Vector2(0, 6), "II" if id == "pause" else ("R" if id == "reset" else id.to_upper()), 15, Color(c, 0.95), 800, false, 1, 4)
