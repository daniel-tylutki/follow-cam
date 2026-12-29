extends Node
## Headless: the autopilot rides One Take, then stops and lets the slide win. Checks that the valley keeps coming, that the
## take ends with a result screen, and that going again starts from zero.
## godot --headless --fixed-fps 60 --path . res://tests/one_take_test.tscn [-- seconds=110] [speed=27]

var main: Main
var a := {"seconds": "110", "speed": "27"}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	Save.enabled = false
	Save.data = Save.FRESH.duplicate(true)
	main = load("res://game/main.tscn").instantiate()
	main.focus_pause = false
	add_child(main)
	await _until(func() -> bool: return main.state != Main.State.LOADING, 60.0)
	main.start_one_take()
	await _until(func() -> bool: return main.state == Main.State.RIDE, 60.0)
	var bad := 0
	var run := _run()
	var sim := main.session.player.sim
	var bot := Bot.new()
	var pts: Array = []
	for i in 1200:
		var z := sim.pos.z + i * 10.0
		pts.append([run.valley.line(z), z])
	bot.setup(sim, pts)
	bot.target_speed = float(a.speed)
	main.session.player.bot = bot
	var lowest := INF
	for i in int(float(a.seconds) * 60.0):
		await get_tree().process_frame
		lowest = minf(lowest, run.slide.lead())
		if main.state != Main.State.RIDE:
			break
		if sim.pos.y < main.session.world.height.height(sim.pos.x, sim.pos.z) - 2.0:
			print("fell through the snow at ", sim.pos)
			bad += 1
			break
	print("rode %d m, the slide came within %d m, light: %s" % [run.distance, lowest, main.session.world.lighting.preset_id])
	bad += _expect(main.state == Main.State.RIDE, "the take ended while the bot was still riding")
	bad += _expect(run.distance > float(a.seconds) * 18.0, "the bot got stuck")
	main.session.player.bot = null
	main.session.player.control = false
	await _until(func() -> bool: return main.state == Main.State.RESULT, 60.0)
	bad += _expect(main.state == Main.State.RESULT, "no result screen after the slide should have won")
	main.restart()
	await _until(func() -> bool: return main.state == Main.State.RIDE, 20.0)
	await _until(func() -> bool: return false, 1.0)
	bad += _expect(main.state == Main.State.RIDE and _run().distance < 60.0, "going again does not start from zero")
	print("ONE TAKE ", "OK" if bad == 0 else "FAILED (%d problems)" % bad)
	get_tree().quit(1 if bad else 0)


func _run() -> EndlessMission:
	return (main.mode as OneTakeMode).mission as EndlessMission


func _expect(ok: bool, problem: String) -> int:
	if not ok:
		print("  ", problem)
	return 0 if ok else 1


## Waits for a condition, but never longer than `seconds` of game time.
func _until(test: Callable, seconds: float) -> void:
	for i in int(seconds * 60.0):
		if test.call():
			return
		await get_tree().process_frame
