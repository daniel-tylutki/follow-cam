class_name AttractMode
extends GameMode
## Title screen: the autopilot rides, the friend films, the menu floats on top.

const RUNS := ["main", "gulch", "yard", "woods", "lakeside", "neon", "ridge", "park"]
var _t := 0.0
var _bot := Bot.new()
var _held := false


func begin() -> void:
	session.allow_interact = false
	hud.show_ride(false)
	hud.viewfinder.visible = false
	hud.titles.prompt = ""
	session.friend.enabled = false
	session.cam.menu_frame = true
	_cut()


func _cut() -> void:
	_t = 0.0
	var runs: Array = session.world.map.info.runs.filter(func(r: Dictionary) -> bool: return r.id in RUNS)
	if runs.is_empty():
		runs = session.world.map.info.runs
	var run: Dictionary = runs[randi() % runs.size()]
	var i := randi_range(4, maxi(int(run.pts.size() * 0.55), 5))
	_bot = Bot.new()
	_bot.setup(session.player.sim, run.pts, randi())
	_bot.index = i
	_bot.style = 0.9
	_bot.target_speed = 22.0
	_bot.rails = 0.8
	session.player.bot = _bot
	var a: Array = run.pts[i]
	var b: Array = run.pts[i + 1]
	session.place(a[0], a[1], atan2(a[0] - b[0], a[1] - b[1]), 13.0)
	session.tracker.reset()


func tick(dt: float) -> void:
	if _held:
		return
	_t += dt
	if _t > 24.0 or _bot.done or (session.player.sim.speed() < 1.5 and session.player.sim.mode != RiderSim.Mode.BAIL and _t > 5.0):
		main.blink(_cut)
		_t = 0.0


## The gear screen wants a rider who stands still.
func hold(on: bool) -> void:
	_held = on
	if on:
		session.player.bot = null
		session.player.control = false
		session.spawn_at(session.world.map.info.spawns[0].id)
	else:
		_cut()


func finish() -> void:
	hud.viewfinder.visible = true
	session.player.bot = null
	session.cam.menu_frame = false
	session.allow_interact = true
	session.friend.enabled = Save.setting("captions")
