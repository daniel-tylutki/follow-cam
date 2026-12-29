class_name ObjectivePanel
extends HudPart
## What the current shot is about: headline number, detail, progress and medal times. Also points at the target.

var mission: Mission = null
var mode_line := ""                     ## used by free ride and One Take instead of a mission
var mode_big := ""
var _bar := 0.0


func tick(dt: float) -> void:
	if mission != null:
		_bar = lerpf(_bar, maxf(mission.status().fraction, 0.0), 1.0 - exp(-10.0 * dt))
	queue_redraw()


func _draw() -> void:
	if mission == null:
		if mode_big != "" or mode_line != "":
			UiKit.text(self, Vector2(48, 108), mode_big, 34, UiKit.PAPER, 900, true, 0, 9)
			UiKit.text(self, Vector2(49, 132 if mode_big != "" else 92), mode_line, 16, Color(UiKit.PAPER, 0.92), 700, false, 0, 6)
		_marker(hud.session.waypoint, UiKit.CORAL, "marker")
		return
	var s := mission.status()
	var warn: bool = s.get("warn", false)
	UiKit.text(self, Vector2(48, 88), str(mission.data.name).to_upper(), 14, Color(UiKit.PAPER, 0.9), 800, true, 0, 6, 1)
	UiKit.text(self, Vector2(46, 126), s.big, 42, UiKit.CORAL if warn else UiKit.PAPER, 900, true, 0, 10)
	var y := 150.0
	for line: String in str(s.line).split("\n"):
		UiKit.text(self, Vector2(49, y), line, 16, Color(UiKit.PAPER, 0.95), 700, false, 0, 6)
		y += 22.0
	if s.fraction >= 0.0:
		UiKit.slab(self, Rect2(49, y - 9, 190, 6), Color(UiKit.INK, 0.5))
		UiKit.slab(self, Rect2(49, y - 9, 190 * _bar, 6), UiKit.CORAL if warn else UiKit.AMBER)
		y += 18.0
	for i in 3:
		var c: Color = UiKit.MEDALS[3 - i]
		draw_circle(Vector2(56 + i * 74.0, y + 1), 6.5, Color(UiKit.INK, 0.6))
		draw_circle(Vector2(56 + i * 74.0, y + 1), 5.0, c)
		UiKit.text(self, Vector2(66 + i * 74.0, y + 6), _short(data_value(i)), 13, Color(UiKit.PAPER, 0.9), 700, false, 0, 5)
	if s.get("frame", false):
		_subject(mission.target(), not warn)
	else:
		_marker(mission.target(), UiKit.AMBER, "")


func data_value(i: int) -> float:
	return mission.data.medals[i]


func _short(v: float) -> String:
	if mission is TrickMission:
		return "take 1" if int(v) == 1 else "≤ %d" % int(v)
	if mission is ScoreMission:
		return "%dk" % int(v / 1000.0)
	if mission is EndlessMission:
		return "%.1f km" % (v / 1000.0)
	if mission is GrindMission or mission is AvalancheMission:
		return "%dm" % int(v)
	if mission is FollowMission:
		return "%d%%" % int(v)
	return "%d:%02d" % [int(v) / 60, int(v) % 60]


## Chevron over a world position; slides along the screen edge when it is out of view.
func _marker(world_pos: Vector3, color: Color, _kind: String) -> void:
	if world_pos == Vector3.INF:
		return
	var cam := hud.session.cam
	var d := cam.global_position.distance_to(world_pos)
	if d < 9.0:
		return
	var behind := cam.is_position_behind(world_pos)
	var box := Rect2(Vector2(90, 190), size - Vector2(180, 370))
	var p := Vector2.ZERO
	if behind:
		# over your shoulder: point sideways, lower the further behind it is
		var to := (world_pos - cam.global_position).normalized()
		var side := to.dot(cam.global_basis.x)
		p = Vector2(size.x * 2.0 * (1.0 if side >= 0.0 else -1.0), size.y * (0.5 + 0.5 * to.dot(cam.global_basis.z)))
	else:
		p = cam.unproject_position(world_pos + Vector3.UP * 1.6)
	var q := p
	if not box.has_point(p):
		var dir := (p - box.get_center())
		var k := minf(box.size.x * 0.5 / maxf(absf(dir.x), 0.01), box.size.y * 0.5 / maxf(absf(dir.y), 0.01))
		q = box.get_center() + dir * minf(k, 1.0)
		var a := dir.angle()
		draw_colored_polygon(_chevron(q, a, 17.0), Color(UiKit.INK, 0.6))
		draw_colored_polygon(_chevron(q, a, 13.0), color)
	else:
		var a := PI * 0.5
		draw_colored_polygon(_chevron(q, a, 13.0), Color(UiKit.INK, 0.6))
		draw_colored_polygon(_chevron(q, a, 9.5), color)
	UiKit.text(self, q + Vector2(0, -20), "%d m" % int(d), 14, Color(UiKit.PAPER, 0.95), 700, false, 1, 6)


static func _chevron(p: Vector2, a: float, r: float) -> PackedVector2Array:
	var f := Vector2.from_angle(a)
	var s := f.orthogonal()
	return PackedVector2Array([p + f * r, p - f * r * 0.7 + s * r * 0.85, p - f * r * 0.25, p - f * r * 0.7 - s * r * 0.85])


## Focus brackets around the skier you are filming.
func _subject(world_pos: Vector3, ok: bool) -> void:
	var cam := hud.session.cam
	if cam.is_position_behind(world_pos):
		_marker(world_pos, UiKit.CORAL, "")
		return
	var p := cam.unproject_position(world_pos)
	if not Rect2(Vector2(40, 40), size - Vector2(80, 80)).has_point(p):
		_marker(world_pos, UiKit.CORAL, "")
		return
	var d := cam.global_position.distance_to(world_pos)
	var h := clampf(size.y * 1.35 / maxf(d, 2.0), 26.0, 190.0)
	var c := UiKit.MINT if ok else UiKit.CORAL
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var q := p + Vector2(sx * h * 0.62, sy * h * 0.75)
			var line := PackedVector2Array([q - Vector2(sx * h * 0.25, 0), q, q - Vector2(0, sy * h * 0.25)])
			draw_polyline(line, Color(UiKit.INK, 0.5), 6.0)
			draw_polyline(line, c, 3.0)
	UiKit.text(self, p + Vector2(0, -h * 0.75 - 10), "JUNO", 14, c, 800, true, 1, 6, 1)
