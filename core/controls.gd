class_name Controls
extends RefCounted
## All input in one place: actions are registered in code, read into a RiderInput, and named for on-screen hints.

enum Device { KEYS, PAD, TOUCH }

## action: [keys (physical), pad buttons, pad axes as [axis, sign]]
const MAP := {
	"steer_left": [[KEY_A, KEY_LEFT], [], [[JOY_AXIS_LEFT_X, -1.0]]],
	"steer_right": [[KEY_D, KEY_RIGHT], [], [[JOY_AXIS_LEFT_X, 1.0]]],
	"tuck": [[KEY_W, KEY_UP], [], [[JOY_AXIS_LEFT_Y, -1.0]]],
	"brake": [[KEY_S, KEY_DOWN], [], [[JOY_AXIS_LEFT_Y, 1.0]]],
	"jump": [[KEY_SPACE], [JOY_BUTTON_A], []],
	"boost": [[KEY_SHIFT], [], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]]],
	"press_tail": [[KEY_Q], [JOY_BUTTON_LEFT_SHOULDER], []],
	"press_nose": [[KEY_E], [JOY_BUTTON_RIGHT_SHOULDER], []],
	"grab_1": [[KEY_J, KEY_Z], [JOY_BUTTON_X], []],
	"grab_2": [[KEY_K, KEY_X], [JOY_BUTTON_Y], []],
	"grab_3": [[KEY_L, KEY_C], [JOY_BUTTON_B], []],
	"grab_4": [[KEY_I, KEY_V], [JOY_BUTTON_LEFT_SHOULDER], []],
	"interact": [[KEY_F], [JOY_BUTTON_DPAD_UP], []],
	"reset": [[KEY_R], [JOY_BUTTON_DPAD_DOWN], []],
	"marker_set": [[KEY_T], [JOY_BUTTON_DPAD_LEFT], []],
	"marker_go": [[KEY_G], [JOY_BUTTON_DPAD_RIGHT], []],
	"map": [[KEY_M, KEY_TAB], [JOY_BUTTON_BACK], []],
	"pause": [[KEY_ESCAPE, KEY_P], [JOY_BUTTON_START], []],
	"view": [[KEY_B], [JOY_BUTTON_LEFT_STICK], []],
	"photo": [[KEY_H], [JOY_BUTTON_RIGHT_STICK], []],
	"look_left": [[], [], [[JOY_AXIS_RIGHT_X, -1.0]]],
	"look_right": [[], [], [[JOY_AXIS_RIGHT_X, 1.0]]],
	"look_up": [[], [], [[JOY_AXIS_RIGHT_Y, -1.0]]],
	"look_down": [[], [], [[JOY_AXIS_RIGHT_Y, 1.0]]],
	"again": [[KEY_R], [JOY_BUTTON_Y], []],
	"ui_accept": [[], [JOY_BUTTON_A], []],       # Godot's own menu actions, which come without these two buttons
	"ui_cancel": [[], [JOY_BUTTON_B], []],
}

## What to call an action in a hint: [keyboard, gamepad, touch]
const LABELS := {
	"steer": ["A D", "LS", "◄ ►"], "tuck": ["W", "LS ▲", "▲"], "brake": ["S", "LS ▼", "▼"], "jump": ["SPACE", "A", "JUMP"],
	"boost": ["SHIFT", "RT", "BOOST"], "press": ["Q E", "LB RB", "BUTTER"], "grab": ["J K L I", "X Y B", "GRAB"], "interact": ["F", "D-PAD ▲", "TAP"],
	"reset": ["R", "D-PAD ▼", "RESET"], "map": ["M", "BACK", "MAP"], "pause": ["ESC", "START", "II"], "marker_set": ["T", "D-PAD ◄", ""],
	"marker_go": ["G", "D-PAD ►", ""], "accept": ["ENTER", "A", "TAP"], "back": ["ESC", "B", "BACK"], "view": ["B", "L3", ""],
	"again": ["R", "Y", ""], "pick": ["Arrows pick", "D-PAD picks", "Tap"],
}

static var device := Device.KEYS
static var touch: TouchPad = null          ## set by the touch overlay when it is in use


static func register() -> void:
	for action: String in MAP:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.3)
		var m: Array = MAP[action]
		for k: int in m[0]:
			var e := InputEventKey.new()
			e.physical_keycode = k as Key
			InputMap.action_add_event(action, e)
		for b: int in m[1]:
			var e := InputEventJoypadButton.new()
			e.button_index = b as JoyButton
			InputMap.action_add_event(action, e)
		for a: Array in m[2]:
			var e := InputEventJoypadMotion.new()
			e.axis = a[0]
			e.axis_value = a[1]
			InputMap.action_add_event(action, e)


## Remembers which device was used last so hints match it. Call from _input.
static func watch(e: InputEvent) -> void:
	if e is InputEventKey or (e is InputEventMouseButton and touch == null):
		device = Device.KEYS
	elif e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.5):
		device = Device.PAD
	elif e is InputEventScreenTouch:
		device = Device.TOUCH


static func label(what: String) -> String:
	return LABELS[what][device] if LABELS.has(what) else what.to_upper()


## Puts button names into a text: "{jump} to pop" becomes "SPACE to pop" or "A to pop".
static func fill_in(text: String) -> String:
	var names := {}
	for what: String in LABELS:
		names[what] = label(what)
	return text.format(names)


## Fills the rider's input for this frame.
static func read(inp: RiderInput) -> void:
	inp.steer = Input.get_axis("steer_left", "steer_right")
	inp.pitch = Input.get_axis("brake", "tuck")
	inp.jump = Input.is_action_pressed("jump")
	inp.boost = Input.is_action_pressed("boost")
	inp.press = Input.get_axis("press_tail", "press_nose")
	inp.grab = 0
	for i in range(1, 5):
		if Input.is_action_pressed("grab_%d" % i):
			inp.grab = i
	inp.grab_alt = inp.boost
	if touch != null:
		touch.fill(inp)


static func rumble(weak: float, strong: float, time: float) -> void:
	if device == Device.PAD:
		for id in Input.get_connected_joypads():
			Input.start_joy_vibration(id, weak, strong, time)
