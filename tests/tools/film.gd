extends Node3D
## Developer tool: the autopilot rides a run while the real follow camera films it; frames are saved as PNG.
## args: map= run= board= style= start=<path index> secs= every=<seconds between frames> out= name= cond= warp=<seconds to skip>

var player: Player
var cam: FollowCam
var world: World
var spray: SnowSpray
var wind: WindLines
var marker: LandingMarker


func _ready() -> void:
	var a := {"map": "kestrel", "run": "main", "board": "0", "style": "1.0", "start": "0", "secs": "8", "every": "1.0", "out": "user://", "name": "film", "cond": "", "warp": "0", "view": "0", "outfit": "0"}
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	world = World.new()
	add_child(world)
	await world.build(a.map, a.cond)
	spray = SnowSpray.new()
	add_child(spray)
	wind = WindLines.new()
	add_child(wind)
	marker = LandingMarker.new()
	add_child(marker)
	player = Player.new()
	add_child(player)
	player.setup(world.ground, spray, world.trail_material, a.board == "1")
	player.rig.set_outfit(int(a.outfit), int(a.outfit) % 6)
	cam = FollowCam.new()
	add_child(cam)
	cam.setup(player)
	cam.view = int(a.view) as FollowCam.View
	cam.make_current()
	world.light_effects(spray, marker)
	var pts: Array = []
	for r in world.map.info.runs:
		if r.id == a.run:
			pts = r.pts.slice(int(a.start))
	var bot := Bot.new()
	bot.setup(player.sim, pts)
	bot.style = float(a.style)
	bot.target_speed = 27.0
	player.bot = bot
	var sp := bot.start_pose()
	player.spawn(sp.x, sp.z, sp.yaw, 8.0)
	var dt := 1.0 / 60.0
	var t := 0.0
	while t < float(a.warp):
		player.tick(dt)
		cam.tick(dt)
		t += dt
	var next := 0.0
	var shot := 0
	var end := t + float(a.secs)
	var worst := 0.0
	while t < end:
		var u0 := Time.get_ticks_usec()
		player.tick(dt)
		cam.tick(dt)
		world.update_view(cam, dt)
		spray.tick(dt)
		wind.tick(player.sim.vel, player.sim.boosting, dt)
		marker.tick(player.sim, world.ground, dt)
		worst = maxf(worst, (Time.get_ticks_usec() - u0) / 1000.0)
		t += dt
		next -= dt
		if next <= 0.0:
			next = float(a.every)
			await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var path := "%s/%s_%02d.png" % [a.out, a.name, shot]
			get_viewport().get_texture().get_image().save_png(path)
			shot += 1
	print("film: ", shot, " frames, worst tick ", snappedf(worst, 0.01), " ms, pos ", player.sim.pos)
	get_tree().quit()
