class_name OneTakeMode
extends MissionMode
## Endless descent. Runs like a shot from the list, but starts at once and ends only when the slide catches up.

const DATA := {"id": "one_take", "type": "endless", "name": "One Take", "brief": "Don't stop. It won't.", "medals": [5000, 2500, 1000]}


func begin() -> void:
	data = DATA.duplicate()
	data.start = session.world.map.info.spawns[0]
	_count = 0
	if attempt > 1:
		session.set_conditions(EndlessMission.LIGHTS[0])
	super()
	hud.combo.show_score = true
	session.ambient.clear()


func title() -> String:
	return "One Take"


func _on_ended(r: Dictionary) -> void:
	super(r)
	var t := session.tracker
	var run := mission as EndlessMission
	var top: bool = t.score > int(Save.data.one_take.score)
	if top:
		Save.data.one_take.score = t.score
	Save.data.one_take.distance = maxi(int(Save.data.one_take.distance), int(run.distance))
	Save.touch()
	r.lines = ["Score  %s%s" % [UiKit.number(t.score), "   (best)" if top and t.score > 0 else ""], "Film cans  %d" % run.valley.cans]
	if t.best.trick > 0:
		r.lines.append("Best trick  %s  %s" % [t.best.trick_name, UiKit.number(t.best.trick)])
	r.leave = ""
	r.word = "That's a wrap" if r.medal > 0 else "Cut!"
	if r.medal == 0:
		session.friend.say("take_over")
