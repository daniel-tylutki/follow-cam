class_name ResultMenu
extends Menu
## After a shot or a One Take run: medal, value, what is next.

var result: Dictionary = {}
var _t := 0.0


func _init() -> void:
	super()
	closable = false


func build() -> void:
	_t = 0.0
	var ok: bool = result.get("ok", false)
	var medal: int = result.get("medal", 0)
	var word: String = result.word if result.has("word") else "That's a wrap" if ok and medal > 0 else ("Close!" if ok else str(result.get("headline", "Cut!")))
	column.add_child(UiKit.label(str(result.get("name", "")).to_upper(), 16, 800, UiKit.MIST, true, 1))
	column.add_child(UiKit.label(word, 58, 900, UiKit.PAPER, true))
	if medal > 0:
		var row := MedalRow.new()
		row.medal = medal
		column.add_child(row)
	var shown: String = result.get("shown", "")
	if shown != "":
		column.add_child(UiKit.label(shown, 44, 900, UiKit.AMBER, true))
	column.add_child(UiKit.label(result.get("text", ""), 19, 600, UiKit.MIST))
	if result.get("record", false):
		column.add_child(UiKit.label("New personal best", 19, 800, UiKit.MINT, true))
	elif result.get("best", "") != "":
		column.add_child(UiKit.label("Best  " + result.best, 17, 600, UiKit.MIST))
	for line: String in result.get("lines", []):
		column.add_child(UiKit.label(line, 17, 600, UiKit.PAPER))
	column.add_child(UiKit.spacer(16))
	var again := item("Go again" if ok else "Try again", func() -> void: main.restart(), 32)
	if result.get("next", null) != null:
		var n := item("Next shot: %s" % result.next[1].name, func() -> void: main.start_mission(result.next[0], result.next[1]))
		if medal > 0:
			first = n
	if result.get("leave", "Keep riding here") != "":
		item("Keep riding here", func() -> void: main.leave_mission())
	item("Back to title", func() -> void: main.to_title())
	if medal == 0:
		first = again
	hint = "%s select    %s again" % [Controls.label("accept"), Controls.label("reset")] if Controls.touch == null else " "


func _unhandled_input(e: InputEvent) -> void:
	if is_visible_in_tree() and e.is_action_pressed("reset"):
		get_viewport().set_input_as_handled()
		main.restart()


class MedalRow extends Control:
	var medal := 0
	var _t := 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(320, 74)

	func _process(dt: float) -> void:
		_t += dt
		queue_redraw()

	func _draw() -> void:
		for i in 3:
			var on := medal > i
			var pop := clampf((_t - 0.25 - i * 0.22) * 5.0, 0.0, 1.0) if on else 0.0
			var c: Color = UiKit.MEDALS[i + 1]
			var p := Vector2(34 + i * 74, 36)
			draw_circle(p, 27, Color(UiKit.PAPER, 0.12))
			if on:
				var r := 27.0 * ease(pop, 0.4) * (1.0 + 0.25 * sin(pop * PI))
				draw_circle(p, r, c)
				draw_circle(p, r * 0.74, c.darkened(0.12))
				UiKit.text(self, p + Vector2(0, 11), "★", 30, Color(UiKit.PAPER, pop), 900, false, 1, 0)
