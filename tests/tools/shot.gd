extends Node3D
## Developer tool: renders still frames of a map from given camera poses.
## godot --path . res://tests/tools/shot.tscn -- map=kestrel cond=golden out=C:/dir "cams=x,height,z,yaw,pitch[,fov];..."
## yaw 180 looks downhill; height is above the snow.

func _ready() -> void:
	var a := {"map": "kestrel", "cond": "", "out": "user://", "cams": "0,8,140,180,-8", "name": "shot"}
	for s in OS.get_cmdline_user_args():
		var kv := s.split("=", true, 1)
		if kv.size() == 2:
			a[kv[0]] = kv[1]
	var world := World.new()
	add_child(world)
	var t0 := Time.get_ticks_msec()
	await world.build(a.map, a.cond)
	print("built in ", Time.get_ticks_msec() - t0, " ms")
	var cam := Camera3D.new()
	cam.far = 13000.0
	cam.near = 0.3
	add_child(cam)
	cam.make_current()
	var i := 0
	for spec in (a.cams as String).split(";", false):
		var v := spec.split_floats(",")
		cam.position = Vector3(v[0], world.height.height(v[0], v[2]) + v[1], v[2])
		cam.rotation_degrees = Vector3(v[4], v[3], 0)
		cam.fov = v[5] if v.size() > 5 else 68.0
		world.update_view(cam, 0.016)
		for k in 4:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var path := "%s/%s_%d.png" % [a.out, a.name, i]
		img.save_png(path)
		print(path, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				" tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		i += 1
	get_tree().quit()
