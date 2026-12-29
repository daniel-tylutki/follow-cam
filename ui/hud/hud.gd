class_name Hud
extends CanvasLayer
## Everything drawn over the ride. Parts read the session themselves; modes only switch parts on and off.

var session: Session
var viewfinder := Viewfinder.new()
var dial := SpeedDial.new()
var combo := ComboPanel.new()
var captions := Captions.new()
var titles := Titles.new()
var objective := ObjectivePanel.new()
var coach := Coach.new()
var pad: TouchPad = null
var stats := StatsPanel.new()
var zone_titles := true             ## missions use the title space for themselves
var _parts: Array[HudPart] = []


func _init() -> void:
	name = "Hud"
	layer = 5


func setup(s: Session) -> void:
	session = s
	_parts = [viewfinder, dial, objective, combo, captions, coach, titles, stats]
	for p in _parts:
		p.hud = self
		add_child(p)
	combo.bind(s.tracker)
	s.friend.says.connect(captions.say)
	s.tracker.called.connect(func(t: String) -> void: titles.call_out(t))
	s.tracker.gap_cleared.connect(_on_gap)
	s.zones.entered.connect(func(z: Dictionary) -> void:
		if not zone_titles:
			return
		titles.title(z.name, z.sub)
		Sound.play("zone", 0.55, 1.0, 0.0)
		s.friend.say("zone_" + z.id, 0.7))
	s.prompt.connect(func(t: String) -> void: titles.prompt = t)
	if TouchPad.wanted():
		pad = TouchPad.new()
		add_child(pad)
		Controls.touch = pad
		Controls.device = Controls.Device.TOUCH


func _on_gap(g: Dictionary) -> void:
	var first := Save.find_gap(g.name)
	titles.splash(g.name, UiKit.AMBER)
	Sound.play("medal" if first else "gate", 0.6)
	session.friend.say("gap")


## Riding HUD on or off (menus hide everything but the viewfinder).
func show_ride(on: bool) -> void:
	for p: HudPart in [dial, combo, captions, titles, objective, coach]:
		p.visible = on
	viewfinder.recording = on
	if pad:
		pad.visible = on


func tick(dt: float) -> void:
	for p in _parts:
		if p.visible:
			p.tick(dt)


func _exit_tree() -> void:
	if Controls.touch == pad:
		Controls.touch = null
