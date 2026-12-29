class_name NpcRider
extends Node3D
## Another skier: the same simulation and rig as the player, driven by the autopilot.

var player := Player.new()        ## reused as the body; its input comes from the bot
var bot := Bot.new()
var detailed := false             ## leaves trails and spray (the pro does, passers-by do not)


func setup(ground: Ground, board: bool, outfit: int, hat: int, spray: SnowSpray = null, trail: Material = null) -> void:
	add_child(player)
	detailed = spray != null
	player.setup(ground, spray, trail, board)
	player.rig.set_outfit(outfit, hat)
	player.sim.assist = true


func ride(points: Array, speed: float, style: float, start_index := 0, rng_seed := 1) -> void:
	bot.setup(player.sim, points, rng_seed)
	bot.style = style
	bot.target_speed = speed
	bot.index = start_index
	player.bot = bot
	var a: Array = points[start_index]
	var b: Array = points[mini(start_index + 1, points.size() - 1)]
	player.spawn(a[0], a[1], atan2(a[0] - b[0], a[1] - b[1]), speed * 0.7)


func sim() -> RiderSim:
	return player.sim


func tick(dt: float) -> void:
	player.tick(dt)
