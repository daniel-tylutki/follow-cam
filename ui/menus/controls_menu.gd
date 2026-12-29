class_name ControlsMenu
extends Menu
## One page that explains the riding.

const ROWS := [
	["Steer / spin in the air", "A D  or  ← →", "Left stick"],
	["Tuck / front flip", "W  or  ↑", "Stick up"],
	["Brake / back flip", "S  or  ↓", "Stick down"],
	["Power carve (hold while steering)", "S + A / D", "Stick down-left / right"],
	["Crouch, release to pop", "Space", "A"],
	["Burn stoke for speed", "Shift", "RT"],
	["Grabs (add Shift for the hard ones)", "J K L I  or  Z X C V", "X Y B LB"],
	["Tail / nose butter, rail switch-ups", "Q  E", "LB  RB"],
	["Ride lifts, start shots, skip", "F", "D-pad up"],
	["Back on track / restart shot", "R", "D-pad down"],
	["Trail map", "M  or  Tab", "Back"],
	["Drop marker / go to marker", "T  /  G", "D-pad left / right"],
	["Change view, look around", "B, drag mouse", "L3, right stick"],
	["Photo", "H", "R3"],
]

const TOUCH_ROWS := [
	["Steer / spin in the air", "Left thumb, sideways"],
	["Tuck / front flip", "Left thumb up"],
	["Brake / back flip", "Left thumb down"],
	["Crouch, release to pop", "JUMP"],
	["Burn stoke for speed", "BOOST"],
	["Grabs", "GRAB, the left thumb picks which"],
	["Butter, rail switch-ups", "BUTTER"],
	["Ride lifts, start shots, skip", "Tap the prompt"],
	["Back on track / restart shot", "R"],
	["Pause, trail map, gear", "II"],
]


func _init() -> void:
	super()
	shade.anchor_right = 1.15


func build() -> void:
	heading("How to ride")
	var grid := GridContainer.new()
	var touch := Controls.touch != null
	grid.columns = 2 if touch else 3
	grid.add_theme_constant_override("h_separation", 34)
	grid.add_theme_constant_override("v_separation", 5)
	column.add_child(grid)
	if touch:
		for r: Array in TOUCH_ROWS:
			grid.add_child(UiKit.label(r[0], 19, 600))
			grid.add_child(UiKit.label(r[1], 19, 800, UiKit.PAPER))
	for h: String in ["", "Keyboard", "Gamepad"] if not touch else []:
		grid.add_child(UiKit.label(h, 15, 800, UiKit.AMBER, true))
	for r: Array in ROWS if not touch else []:
		grid.add_child(UiKit.label(r[0], 17, 600))
		grid.add_child(UiKit.label(r[1], 17, 800, UiKit.PAPER))
		grid.add_child(UiKit.label(r[2], 17, 600, UiKit.MIST))
	column.add_child(UiKit.spacer(8))
	note("Land with your skis pointing the way you are moving. Line up tricks without pausing and the multiplier climbs. Crash and the line is gone.", 16, UiKit.MIST, 640)
	column.add_child(UiKit.spacer(8))
	item("Got it", func() -> void: main.back(), 24)
