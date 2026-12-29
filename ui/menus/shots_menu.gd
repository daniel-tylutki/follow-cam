class_name ShotsMenu
extends Menu
## The shot list: every mission of every mountain with its medal and best result.

const ICONS := {"race": "Race", "score": "Score", "trick": "Stunt", "collect": "Collect", "grind": "Grind", "follow": "Film", "avalanche": "Escape", "descent": "Descent"}


func build() -> void:
	heading("Shot list", "Your friend has ideas. Bronze, silver, gold.")
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	first = null
	var here := main.session.map_id if main.session else ""
	for id: String in MapList.ids():
		var map := MapList.get_map(id)
		var got := 0
		for m: Dictionary in map.missions:
			got += Save.medal(m.id)
		column.add_child(UiKit.label("%s   %d / %d" % [map.title, got, map.missions.size() * 3], 19, 800, UiKit.AMBER, true))
		for m: Dictionary in map.missions:
			var row := ShotRow.new()
			row.setup(m)
			row.pressed.connect(func() -> void: main.start_mission(id, m))
			column.add_child(row)
			if first == null or id == here and (not first.has_meta("here") or Save.medal(m.id) == 0 and Save.medal((first as ShotRow).data.id) > 0):
				first = row                       # start at the first shot of this mountain that is still to be filmed
				if id == here:
					row.set_meta("here", true)
		column.add_child(UiKit.spacer(14))


class ShotRow extends Button:
	var data: Dictionary

	func setup(m: Dictionary) -> void:
		data = m
		custom_minimum_size = Vector2(690, 46)
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for k in ["normal", "hover", "pressed", "focus", "disabled"]:
			add_theme_stylebox_override(k, StyleBoxEmpty.new())
		mouse_entered.connect(grab_focus)
		focus_entered.connect(func() -> void: Sound.ui("move"))
		pressed.connect(func() -> void: Sound.ui("ok"))

	func _draw() -> void:
		var on := has_focus()
		if on:
			draw_style_box(UiKit.box(UiKit.AMBER, 8), Rect2(Vector2.ZERO, size))
		var ink := UiKit.INK if on else UiKit.PAPER
		var medal := Save.medal(data.id)
		draw_circle(Vector2(24, 23), 11.5, Color(UiKit.INK, 0.8))
		draw_circle(Vector2(24, 23), 9.0, UiKit.MEDALS[medal] if medal > 0 else Color(UiKit.MEDALS[0], 0.35))
		UiKit.text(self, Vector2(48, 21), data.name, 19, ink, 800, true, 0, 0)
		UiKit.text(self, Vector2(48, 38), data.brief, 13, Color(ink, 0.75), 500, false, 0, 0)
		UiKit.text(self, Vector2(size.x - 16, 21), ICONS.get(data.type, ""), 14, ink, 800, true, 2, 0)
		if Save.data.best.has(data.id):
			UiKit.text(self, Vector2(size.x - 16, 38), "Best " + ShotsMenu.show_best(data), 13, Color(ink, 0.8), 700, false, 2, 0)


static func show_best(m: Dictionary) -> String:
	var t := Mission.make(m.type)
	t.data = m
	var s := t.show_value(float(Save.data.best[m.id]))
	t.free()
	return s
