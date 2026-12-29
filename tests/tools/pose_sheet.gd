extends Node3D
## Developer tool: contact sheet of rider poses. args: board=0|1 set=ride|grab|getup out=file.png view=back|side|front [switch=1] [goofy=1]

func _ready() -> void:
	var a := {"board": "0", "set": "ride", "out": "user://poses.png", "view": "back", "outfit": "0", "switch": "0", "goofy": "0"}
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	var board: bool = a.board == "1"
	var light := WorldLighting.new()
	add_child(light)
	light.apply("bluebird")
	light.sun.shadow_enabled = true
	var floor_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_mesh.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.80, 0.86, 0.95)
	floor_mesh.material_override = fm
	add_child(floor_mesh)
	var names: Array = ["idle", "glide", "left", "right", "power", "tuck", "crouch", "brake", "skate", "air", "spin", "grind", "slide", "butter", "bail", "lift"]
	if a.set == "grab":
		names = ["g1", "g2", "g3", "g4", "g5", "g6", "g7", "g8"]
	if a.set == "getup":
		names = ["up0.05", "up0.2", "up0.35", "up0.5", "up0.62", "up0.74", "up0.86", "up0.98"]
	var cols := 8 if a.set == "ride" else 4
	for i in names.size():
		var rig := RiderRig.new()
		add_child(rig)
		rig.set_board(board)
		rig.side = -1.0 if a.goofy == "1" else 1.0
		rig.set_outfit(int(a.outfit) if a.set == "ride" else i, i % 6)
		var an := RiderAnimator.new()
		an.setup(rig)
		var s := RiderSim.new()
		s.set_discipline(board)
		s.rise_side = rig.side
		_state(s, names[i])
		if a.switch == "1":
			s.travel = -1.0
			s.rail_yaw += PI
		for k in 90:
			an.update(s, 1.0 / 60.0)
		var turn := {"back": 0.35, "side": 1.45, "front": PI - 0.5}[a.view] as float
		var up := 0.9 if a.set == "grab" or names[i] in ["air", "spin", "lift", "grind", "slide"] else 0.0
		rig.position = Vector3((i % cols - (cols - 1) * 0.5) * 2.3, up, (i / cols) * 3.4)
		rig.rotation.y = turn + (PI if a.switch == "1" else 0.0)
		var l := Label3D.new()
		l.text = names[i]
		l.pixel_size = 0.004
		l.position = rig.position + Vector3(0, 2.3 if a.set == "ride" else 1.75, 0)
		l.modulate = Color.BLACK
		l.outline_size = 0
		add_child(l)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 4.6, 14.5) if a.set == "ride" else Vector3(0, 3.0, 9.5)
	cam.look_at(Vector3(0, 0.7, 1.5))
	cam.fov = 40
	cam.make_current()
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(a.out)
	print("saved ", a.out)
	get_tree().quit()


func _state(s: RiderSim, id: String) -> void:
	s.vel = Vector3(0, 0, -18)
	s.mode = RiderSim.Mode.GROUND
	if id.begins_with("up"):
		s.mode = RiderSim.Mode.BAIL
		s.rise = float(id.substr(2))
	match id:
		"idle":
			s.vel = Vector3.ZERO
			s.still = true
		"left":
			s.edge = -1.0
		"right":
			s.edge = 1.0
		"power":
			s.edge = 1.0
			s.power = 1.3
		"tuck":
			s.tucking = 1.0
		"crouch":
			s.charge = 1.0
		"brake":
			s.braking = 1.0
		"skate":
			s.vel = Vector3(0, 0, -2)
			s.input.pitch = 1.0
		"air", "spin", "g1", "g2", "g3", "g4", "g5", "g6", "g7", "g8":
			s.mode = RiderSim.Mode.AIR
			s.air_time = 0.3 if id == "spin" else 0.7
			s.eta = 1.2
			if id == "spin":
				s.spin_vel = 8.4
			if id.begins_with("g"):
				s.grab = int(id.substr(1))
		"grind":
			s.mode = RiderSim.Mode.GRIND
		"slide":
			s.mode = RiderSim.Mode.GRIND
			s.rail_yaw = PI * 0.5
			s.balance = 0.5
		"butter":
			s.press = -1.0
		"bail":
			s.mode = RiderSim.Mode.BAIL
			s.tumble = Vector3(8, 0, 0)
		"lift":
			s.mode = RiderSim.Mode.LIFT
			s.lift_in = 1.0
