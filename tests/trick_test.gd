extends Node
## Headless checks of trick naming, combo maths and the landing/score pipeline.

var bad := 0


func _ready() -> void:
	_names()
	_combo()
	await _pipeline()
	print("TRICKS OK" if bad == 0 else "TRICKS FAILED (%d)" % bad)
	get_tree().quit(1 if bad else 0)


func same(what: String, got: Variant, want: Variant) -> void:
	if got != want:
		bad += 1
		print("  %s: got %s, wanted %s" % [what, got, want])


func _names() -> void:
	same("360", TrickNames.aerial(TAU, 0, "", false, false), "360")
	same("almost 360", TrickNames.aerial(TAU - 0.4, 0, "", false, false), "360")
	same("switch 540 mute", TrickNames.aerial(-3 * PI, 0, "Mute", true, false), "Switch 540 Mute")
	same("backflip", TrickNames.aerial(0.1, TAU, "", false, true), "Backflip")
	same("double front", TrickNames.aerial(0, -2 * TAU, "", false, true), "Double Frontflip")
	same("cork 720", TrickNames.aerial(TAU, TAU, "", false, false), "Cork 720")
	same("misty 540", TrickNames.aerial(PI, -TAU, "Japan", false, false), "Misty 540 Japan")
	same("double cork", TrickNames.aerial(TAU, 2 * TAU, "", false, false), "Double Cork 1080")
	same("nothing", TrickNames.aerial(0.3, 0.2, "", false, false), "")
	same("boardslide", TrickNames.slide(-PI / 2, 0, true), "Boardslide")
	same("switch slide", TrickNames.slide(PI, 0, false), "Switch Slide")


func _combo() -> void:
	var c := Combo.new()
	same("first", c.add("360", 300), 300)
	same("second", c.add("Mute", 200), 200)
	same("total", c.total(), 1000)
	same("stale", c.add("360", 300), 240)
	same("bank", c.bank(), 740 * 3)
	same("empty", c.active(), false)


## Launches the real player off a real kicker, spins, and expects a named trick with points.
func _pipeline() -> void:
	var map: MapData = await MapData.load_map("kestrel")
	var field := Heightfield.new()
	field.setup(map)
	var g := Ground.new()
	g.setup(map, field)
	for board in [false, true]:
		var p := Player.new()
		add_child(p)
		p.setup(g, SnowSpray.new(40), ShaderMaterial.new(), board)
		var tr := TrickTracker.new()
		tr.setup(p, map.info.gaps)
		var got: Array = []
		tr.trick.connect(func(i: Dictionary) -> void: got.append(i))
		var k: Dictionary = map.info.features[3]
		p.spawn(k.x - k.dx * 60.0, k.z - k.dz * 60.0, atan2(-k.dx, -k.dz), 21.0)
		var spun := false
		for i in 900:
			var s := p.sim
			s.input.clear()
			if s.mode == RiderSim.Mode.GROUND and not spun:
				s.input.pitch = 1.0
				var along: float = (s.pos.x - k.x) * k.dx + (s.pos.z - k.z) * k.dz
				s.input.jump = along > -14.0 and along < MapData.defs().shapes[k.t].L - 1.2
			elif s.mode == RiderSim.Mode.AIR:
				spun = true
				s.input.steer = 1.0 if s.spin < TAU - 1.5 else 0.0
				s.input.grab = 2 if s.eta > 0.4 else 0
			p.tick(1.0 / 60.0)
			tr.tick(1.0 / 60.0)
		same("a trick was scored (board=%s)" % board, got.size() > 0, true)
		if got.size() > 0:
			print("  ", k.t, " board=", board, ": ", got[0], " score ", tr.score, " air ", snappedf(tr.best.air, 0.01))
			same("name", (got[0].name as String).contains("360") and (got[0].name as String).contains("Mute"), true)
			same("banked", tr.score > 0, true)
		p.queue_free()
