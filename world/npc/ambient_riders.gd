class_name AmbientRiders
extends Node3D
## A few other people on the mountain, always somewhere ahead of the player, recycled when left behind.

const FAR := 330.0
var count := 4
var _ground: Ground
var _runs: Array = []
var _riders: Array[NpcRider] = []
var _wait := 0.0
var _rng := RandomNumberGenerator.new()


func setup(ground: Ground, runs: Array) -> void:
	name = "AmbientRiders"
	_ground = ground
	_runs = runs.duplicate()
	for f: Dictionary in ground.map.info.features:
		if str(f.t).contains("pipe"):
			_runs.append({"pts": Bot.pipe_path(SurfacePatch.from_json(f)), "width": 0.0, "style": 0.8})
	_rng.randomize()


func clear() -> void:
	for r in _riders:
		r.queue_free()
	_riders.clear()


func tick(rider: Vector3, cam: Vector3, dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0:
		_wait = 0.7
		_recycle(rider)
	for r in _riders:
		if r.visible:
			r.tick(dt if r.player.pos_now.distance_squared_to(cam) < 26000.0 else minf(dt, 0.034))


func _recycle(rider: Vector3) -> void:
	for r: NpcRider in _riders.duplicate():
		var d := r.player.pos_now - rider
		if d.length() > FAR or d.z < -70.0 or r.bot.done:
			_riders.erase(r)
			r.queue_free()
	if _riders.size() >= count:
		return
	# pick a point of some run 130-280 m ahead
	var options: Array = []
	for run: Dictionary in _runs:
		var pts: Array = run.pts
		for i in range(0, pts.size() - 6, 4):
			var dx: float = pts[i][0] - rider.x
			var dz: float = pts[i][1] - rider.z
			var d := sqrt(dx * dx + dz * dz)
			if d > 130.0 and d < 280.0 and dz > 60.0:
				options.append([run, i])
	if options.is_empty():
		return
	var pick: Array = options[_rng.randi() % options.size()]
	var n := NpcRider.new()
	add_child(n)
	n.setup(_ground, _rng.randf() < 0.45, _rng.randi() % Outfits.LIST.size(), _rng.randi() % 3)
	n.bot.side_offset = _rng.randf_range(-0.32, 0.32) * float(pick[0].width)
	n.bot.pipes = true
	n.ride(pick[0].pts, _rng.randf_range(9.0, 16.0), pick[0].get("style", _rng.randf_range(0.0, 0.5)), pick[1], _rng.randi())
	_riders.append(n)
