class_name TrailMap
extends Menu
## The painted trail map: where you are, runs, fast travel, shots, film cans.

const RUN_COLORS := {"green": Color("4fc98a"), "blue": Color("3f8df0"), "red": Color("f0504a"), "black": Color("1b2036"), "park": Color("ff9f38")}
var _view := MapView.new()
var _info := VBoxContainer.new()


func _init() -> void:
	super()
	shade.anchor_right = 1.0
	shade.modulate = Color(1, 1, 1, 1)
	_view.menu = self
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_view)
	move_child(_back, -1)           # the map covers the whole screen; keep the button on top of it


func build() -> void:
	hint = "Arrows pick a place    %s go there    %s close" % [Controls.label("accept"), Controls.label("back")]
	var info := main.session.world.map.info
	column.alignment = BoxContainer.ALIGNMENT_BEGIN
	column.add_child(UiKit.label(info.title, 44, 900, UiKit.PAPER, true))
	var missions: Array = info.missions
	var got := 0
	for m: Dictionary in missions:
		got += 1 if Save.medal(m.id) > 0 else 0
	column.add_child(UiKit.label("Shots %d / %d      Film cans %d / %d" % [got, missions.size(), Save.reels(info.id).size(), info.reels.size()], 17, 600, UiKit.MIST))
	column.add_child(UiKit.spacer(18))
	_info = VBoxContainer.new()
	_info.custom_minimum_size.x = 330
	column.add_child(_info)
	column.add_child(UiKit.spacer(18))
	for r: Dictionary in info.runs:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		var dot := Panel.new()
		var key := UiKit.box(RUN_COLORS.get(r.diff, UiKit.PAPER), 3, Vector4(0, 0, 0, 0))
		key.border_color = Color(UiKit.PAPER, 0.85)
		key.set_border_width_all(1)
		dot.add_theme_stylebox_override("panel", key)
		dot.custom_minimum_size = Vector2(24, 8)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(dot)
		h.add_child(UiKit.label(r.name, 16, 600))
		column.add_child(h)
	_view.setup(main.session)
	first = _view


func show_place(p: Dictionary) -> void:
	for c in _info.get_children():
		_info.remove_child(c)
		c.queue_free()
	if p.is_empty():
		return
	_info.add_child(UiKit.label({"spawn": "FAST TRAVEL", "mission": "SHOT", "marker": "YOUR MARKER"}[p.kind], 13, 800, UiKit.AMBER, true, 1))
	_info.add_child(UiKit.label(p.name, 28, 900, UiKit.PAPER, true))
	if p.kind == "mission":
		var l := UiKit.label(p.data.brief, 16, 500, UiKit.MIST)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = 320
		_info.add_child(l)
		var medal := Save.medal(p.data.id)
		_info.add_child(UiKit.label(UiKit.MEDAL_NAMES[medal] if medal > 0 else "Not filmed yet", 16, 700, UiKit.MEDALS[medal]))


func pick(p: Dictionary) -> void:
	if p.is_empty():
		return
	Sound.ui("ok")
	match p.kind:
		"spawn":
			main.travel(p.data)
		"mission":
			main.start_mission(main.session.map_id, p.data)
		"marker":
			main.travel({"x": p.data.x, "z": p.data.z, "yaw": PI})


class MapView extends Control:
	var menu: TrailMap
	var session: Session
	var places: Array[Dictionary] = []
	var index := 0
	var _pic: Texture2D
	var _t := 0.0

	func _init() -> void:
		focus_mode = Control.FOCUS_ALL

	func setup(s: Session) -> void:
		session = s
		var id: String = s.map_id
		var path := MapList.DIR + id + "_map.png"
		_pic = load(path) if ResourceLoader.exists(path) else null
		places.clear()
		for q: Dictionary in s.world.map.info.spawns:
			places.append({"kind": "spawn", "name": q.name, "at": Vector2(q.x, q.z), "data": q})
		for m: Dictionary in s.world.map.info.missions:
			places.append({"kind": "mission", "name": m.name, "at": Vector2(m.start.x, m.start.z), "data": m})
		if s.waypoint != Vector3.INF:
			places.append({"kind": "marker", "name": "Marker", "at": Vector2(s.waypoint.x, s.waypoint.z), "data": s.waypoint})
		# start on the place closest to the rider
		var me := Vector2(s.player.pos_now.x, s.player.pos_now.z)
		index = 0
		for i in places.size():
			if places[i].kind == "spawn" and places[i].at.distance_to(me) < places[index].at.distance_to(me):
				index = i
		menu.show_place(places[index])

	func _frame() -> Rect2:
		var w: float = session.world.map.info.size[0]
		var l: float = session.world.map.info.size[1]
		var h := size.y - 96.0
		var r := Rect2(0, 48, h * w / l, h)
		r.position.x = maxf(size.x * 0.66 - r.size.x * 0.5, 470.0)
		return r

	func to_map(p: Vector2) -> Vector2:
		var r := _frame()
		var w: float = session.world.map.info.size[0]
		var l: float = session.world.map.info.size[1]
		return r.position + Vector2((p.x + w * 0.5) / w * r.size.x, p.y / l * r.size.y)

	func _process(dt: float) -> void:
		if is_visible_in_tree():
			_t += dt
			queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if e.is_action_pressed("ui_accept"):
			menu.pick(places[index])
			accept_event()
			return
		var dir := Vector2.ZERO
		for q: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
			if e.is_action_pressed(q[0], true):
				dir = q[1]
		if dir != Vector2.ZERO:
			_move(dir)
			accept_event()
		elif e is InputEventMouseMotion or (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT):
			var touch := Controls.touch != null
			var hit := -1
			var best := 34.0 if touch else 20.0
			for i in places.size():
				var d := to_map(places[i].at).distance_to(e.position)
				if d < best:
					best = d
					hit = i
			if hit >= 0:
				var chosen := hit == index
				if not chosen:
					_choose(hit)
				if e is InputEventMouseButton and (chosen or not touch):        # fingers: first tap looks, second goes
					menu.pick(places[hit])

	func _move(dir: Vector2) -> void:
		var here := to_map(places[index].at)
		var best := -1
		var cost := INF
		for i in places.size():
			var d := to_map(places[i].at) - here
			var f := d.dot(dir)
			if i == index or f < 2.0:
				continue
			var c := f + absf(d.dot(dir.orthogonal())) * 2.2
			if c < cost:
				cost = c
				best = i
		if best >= 0:
			_choose(best)

	func _choose(i: int) -> void:
		index = i
		Sound.ui("move")
		menu.show_place(places[i])

	func _draw() -> void:
		if session == null:
			return
		var r := _frame()
		draw_style_box(UiKit.box(UiKit.PAPER, 12), r.grow(7))
		if _pic:
			draw_texture_rect(_pic, r, false)
		for run: Dictionary in session.world.map.info.runs:
			var pts := PackedVector2Array()
			for i in range(0, run.pts.size(), 3):
				pts.append(to_map(Vector2(run.pts[i][0], run.pts[i][1])))
			if pts.size() > 1:
				draw_polyline(pts, Color(UiKit.PAPER, 0.75), 6.0, true)
				draw_polyline(pts, TrailMap.RUN_COLORS.get(run.diff, UiKit.INK), 3.0, true)
		for l in session.world.lifts:
			var a := to_map(Vector2(l.bottom.x, l.bottom.z))
			var b := to_map(Vector2(l.top.x, l.top.z))
			draw_dashed_line(a, b, UiKit.INK, 2.0, 7.0)
			draw_circle(a, 4.5, UiKit.INK)
			draw_circle(b, 4.5, UiKit.INK)
		var found := session.reels
		for i in found.count():
			if found.is_found(i):
				var q := found.positions()[i]
				draw_circle(to_map(Vector2(q.x, q.z)), 3.0, UiKit.AMBER)
		for i in places.size():
			var p := places[i]
			var at := to_map(p.at)
			var on := i == index
			var s := 9.0 + (3.0 + sin(_t * 6.0) * 1.2 if on else 0.0)
			match p.kind:
				"spawn":
					draw_circle(at, s + 2.5, UiKit.INK)
					draw_circle(at, s, UiKit.PAPER)
					draw_circle(at, s * 0.45, UiKit.INK)
				"mission":
					var medal := Save.medal(p.data.id)
					var d := PackedVector2Array([at + Vector2(0, -s - 3), at + Vector2(s + 3, 0), at + Vector2(0, s + 3), at + Vector2(-s - 3, 0)])
					var e := PackedVector2Array([at + Vector2(0, -s), at + Vector2(s, 0), at + Vector2(0, s), at + Vector2(-s, 0)])
					draw_colored_polygon(d, UiKit.INK)
					draw_colored_polygon(e, UiKit.MEDALS[medal] if medal > 0 else UiKit.CORAL)
				"marker":
					draw_circle(at, s, UiKit.CORAL)
		if index >= 0 and index < places.size():
			var tag := to_map(places[index].at)
			UiKit.text(self, tag + Vector2(0, -20 if tag.y > r.position.y + 34.0 else 36), places[index].name, 17, UiKit.PAPER, 800, true, 1, 8)
		# the rider
		var me := session.player.pos_now
		var h := session.player.sim.heading()
		var c := to_map(Vector2(me.x, me.z))
		var a := Vector2(h.x, h.z).angle()
		draw_colored_polygon(ObjectivePanel._chevron(c, a, 17.0), UiKit.INK)
		draw_colored_polygon(ObjectivePanel._chevron(c, a, 12.0), UiKit.CORAL.lerp(UiKit.AMBER, 0.5 + 0.5 * sin(_t * 5.0)))
