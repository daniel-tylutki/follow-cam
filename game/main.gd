class_name Main
extends Node
## Root of the game: owns the current session, the running mode, the menus and the way between them.

enum State { LOADING, TITLE, RIDE, PAUSED, RESULT }

var state := State.LOADING:
	set(v):
		state = v
		_tell_page()
var session: Session
var hud: Hud
var mode: GameMode
var _menus := {}
var _stack: Array[String] = []
var _ui := CanvasLayer.new()
var _loading := LoadingScreen.new()
var _blink := ColorRect.new()
var _photo := false
var focus_pause := true            ## tools switch this off


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_window().title = "Follow Cam"
	Controls.register()
	if OS.has_feature("web"):
		Perf.asked = str(JavaScriptBridge.eval("location.search", true)).contains("perf")
	_ui.layer = 20
	add_child(_ui)
	for q: Array in [["title", TitleMenu], ["ride", RideMenu], ["shots", ShotsMenu], ["gear", GearMenu], ["options", OptionsMenu], ["controls", ControlsMenu],
			["pause", PauseMenu], ["result", ResultMenu], ["map", TrailMap]]:
		var m: Menu = q[1].new()
		m.main = self
		_menus[q[0]] = m
		_ui.add_child(m)
	_blink.color = Color(UiKit.PAPER, 0.0)
	_blink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_blink)
	_ui.add_child(_loading)
	Input.joy_connection_changed.connect(func(_id: int, connected: bool) -> void:
		if not connected and Controls.device == Controls.Device.PAD and state == State.RIDE:
			pause())
	get_viewport().size_changed.connect(func() -> void:
		if session:
			Quality.resize.call_deferred(get_viewport()))      # once the new size has arrived everywhere
	_boot.call_deferred()


func _boot() -> void:
	var id: String = Save.data.last_map
	if not id in MapList.ids():
		id = "kestrel"
	await _load(id, "")
	_enter_title()


# --- loading ------------------------------------------------------------------------------------------------------
func _load(id: String, conditions: String) -> void:
	if session and session.map_id == id:
		if conditions != "" and session.world.lighting.preset_id != conditions:
			state = State.LOADING
			_close_menus()
			_loading.start(MapList.get_map(id).title)
			session.set_conditions(conditions)
			await _warm_up(0.0)
			_loading.finish()
		return
	state = State.LOADING
	_set_mode(null)
	_close_menus()
	_loading.start(MapList.get_map(id).title if id != "onetake" else "One Take")
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.followCamReady && window.followCamReady()", true)
	if session:
		hud.queue_free()
		session.queue_free()
		session = null
		Sound.silence()
		await get_tree().process_frame
	var s := Session.new()
	add_child(s)
	await s.load_map(id, conditions, _progress)
	Perf.stage("map loaded")
	session = s
	hud = Hud.new()
	add_child(hud)
	hud.setup(s)
	Engine.time_scale = 1.0
	Perf.stage("session ready")
	Sound.prepare()
	Sound.prepare_music(_track_for(id))
	Perf.stage("sounds ready")
	await _warm_up(0.6)
	Perf.stage("done")
	_loading.finish()
	if id != "onetake":
		Save.data.last_map = id
		Save.touch()


func _progress(p: float, text: String) -> void:
	Perf.stage(text)
	_loading.update_to(p * 0.6, text)
	await get_tree().process_frame


## Shows everything once behind the loading screen; `from` is where the progress bar stands.
func _warm_up(from: float) -> void:
	var at: Dictionary = session.world.map.info.spawns[0]
	session.place(at.x, at.z, at.yaw)
	session.tick(1.0 / 60.0)
	await Warmup.run(session, func(p: float) -> void:
		_loading.update_to(lerpf(from, 1.0, p), "Waxing skis")
		await get_tree().process_frame)


# --- modes ----------------------------------------------------------------------------------------------------------
## Tells the page around the game where we are (used by browser tests).
func _tell_page() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.followCamState = '%s'" % State.keys()[state].to_lower(), true)


func _set_mode(m: GameMode) -> void:
	if session:
		session.cam.menu_frame = false
		session.juice.clear()
	if mode:
		mode.leave()
		mode.queue_free()
	mode = m
	if m:
		add_child(m)
		m.enter(self)


func _enter_title() -> void:
	Engine.time_scale = 1.0
	session.player.control = false
	_set_mode(AttractMode.new())
	state = State.TITLE
	_music()
	_close_menus()
	go("title")


func to_title() -> void:
	if session.map_id == "onetake":
		await _load("kestrel", "")
	_enter_title()


func start_free_ride(map_id: String, conditions: String, start := {}) -> void:
	await _load(map_id, conditions)
	_close_menus()
	var m := FreeRideMode.new()
	m.start = start
	_set_mode(m)
	state = State.RIDE
	_music()


func start_mission(map_id: String, data: Dictionary, attempt := 1) -> void:
	await _load(map_id, "" if session and session.map_id == map_id else "")
	_close_menus()
	var m := MissionMode.new()
	m.data = data
	m.attempt = attempt
	_set_mode(m)
	state = State.RIDE


func start_one_take() -> void:
	await _load("onetake", "")
	_one_take(1)


func _one_take(attempt: int) -> void:
	_close_menus()
	var m := OneTakeMode.new()
	m.attempt = attempt
	_set_mode(m)
	state = State.RIDE


func restart() -> void:
	if mode is OneTakeMode:
		blink(_one_take.bind((mode as OneTakeMode).attempt + 1))
	elif mode is MissionMode:
		var old := mode as MissionMode
		blink(func() -> void: start_mission(session.map_id, old.data, old.attempt + 1))


func leave_mission() -> void:
	if session.map_id == "onetake":
		to_title()
		return
	var p := session.player
	var h := p.sim.heading()
	start_free_ride(session.map_id, "", {"x": p.pos_now.x, "z": p.pos_now.z, "yaw": atan2(-h.x, -h.z), "speed": minf(p.sim.speed(), 8.0)})


func travel(to: Dictionary) -> void:
	_close_menus()
	blink(func() -> void:
		if not mode is FreeRideMode:
			start_free_ride(session.map_id, "", to)
		else:
			session.place(to.x, to.z, to.yaw)
		if to.has("name"):
			session.zones.arrive(Vector3(to.x, 0, to.z))
			hud.titles.title(str(to.name).to_upper(), "", 2.0)
		state = State.RIDE)


func show_result(r: Dictionary) -> void:
	state = State.RESULT
	hud.show_ride(false)
	session.cam.menu_frame = true
	_menus.result.result = r
	_close_menus()
	go("result")


func _music() -> void:
	Sound.music(_track_for(session.map_id))


func _track_for(map_id: String) -> String:
	return MapList.get_map(map_id).music if map_id != "onetake" else "send_it"


# --- questions the pause menu asks -----------------------------------------------------------------------------------------
func in_mission() -> bool:
	return mode is MissionMode

func can_restart() -> bool:
	return mode is MissionMode

func can_open_map() -> bool:
	return mode is FreeRideMode

func mode_title() -> String:
	return mode.title() if mode else ""


# --- menus -------------------------------------------------------------------------------------------------------------------
func go(menu: String) -> void:
	if not _stack.is_empty():
		_menus[_stack[-1]].close()
	_stack.append(menu)
	_menus[menu].open()


func back() -> void:
	if _stack.is_empty():
		return
	_menus[_stack.pop_back()].close()
	if not _stack.is_empty():
		_menus[_stack[-1]].open()
	elif state == State.PAUSED:
		_resume()


func _close_menus() -> void:
	for id in _stack:
		_menus[id].close()
	_stack.clear()
	get_viewport().gui_release_focus()
	if state == State.PAUSED:
		_resume()


func pause(menu := "pause") -> void:
	if state != State.RIDE:
		return
	state = State.PAUSED
	session.juice.clear()
	Sound.muted_world = true
	hud.show_ride(false)
	go(menu)


func _resume() -> void:
	state = State.RIDE
	Sound.muted_world = false
	hud.show_ride(true)
	if mode is MissionMode:
		hud.coach.visible = false


## Turns the camera to the rider's face for the gear screen.
func showcase(on: bool) -> void:
	session.cam.showcase = on
	if mode is AttractMode:
		(mode as AttractMode).hold(on)


## Quick white blink that hides a teleport.
func blink(action: Callable) -> void:
	var t := create_tween().set_ignore_time_scale()
	t.tween_property(_blink, "color:a", 1.0, 0.07)
	t.tween_callback(action)
	t.tween_property(_blink, "color:a", 0.0, 0.22)


# --- every frame ---------------------------------------------------------------------------------------------------------------
func _process(dt: float) -> void:
	var real := dt / maxf(Engine.time_scale, 0.01)
	Perf.frame(real)
	if state != State.LOADING:
		Quality.govern(get_viewport(), real)
	match state:
		State.TITLE, State.RIDE, State.RESULT:
			var step := minf(dt, 0.10)
			session.tick(step)
			Perf.begin("mode")
			if mode:
				mode.tick(step)
			Perf.end("mode")
			if session:
				Perf.begin("hud")
				hud.tick(minf(real, 0.1))
				Perf.end("hud")
				Save.data.totals.time += real
		State.PAUSED:
			session.cam.idle(real, _stack.size() > 0 and _stack[-1] == "gear")


func _unhandled_input(e: InputEvent) -> void:
	if state == State.RIDE:
		session.look_input(e)
		if e.is_action_pressed("pause"):
			pause()
		elif e.is_action_pressed("map") and can_open_map():
			pause("map")
		elif e.is_action_pressed("reset"):
			mode.reset_pressed()
		elif e.is_action_pressed("view"):
			session.cam.next_view()
			hud.titles.call_out(FollowCam.VIEW_NAMES[session.cam.view])
		elif e.is_action_pressed("photo"):
			_take_photo()
	elif state == State.PAUSED and not _stack.is_empty() and _stack[-1] == "map" and e.is_action_pressed("map"):
		back()


func _input(e: InputEvent) -> void:
	var before := Controls.device
	Controls.watch(e)
	if Controls.device != before and not _stack.is_empty():
		_menus[_stack[-1]].show_hint()


## Saves the current frame without the HUD: a download in the browser, a file on desktop.
func _take_photo() -> void:
	if _photo:
		return
	_photo = true
	hud.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	hud.visible = true
	Sound.play("shutter", 0.9, 1.0, 0.0)
	_blink.color.a = 0.8
	create_tween().tween_property(_blink, "color:a", 0.0, 0.3)
	var file := "follow_cam_%d.png" % int(Time.get_unix_time_from_system())
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), file, "image/png")
	else:
		img.save_png("user://" + file)
		hud.titles.call_out("Saved to user://" + file)
	_photo = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == State.RIDE and focus_pause:
		pause()
