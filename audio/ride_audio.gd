class_name RideAudio
extends RefCounted
## Turns the rider's motion into sound: wind that grows with speed, edges that bite, rails that ring.

var player: Player
var _spin_mark := 0
var _whoosh := 0.0


func setup(p: Player) -> void:
	player = p
	p.happened.connect(_on_event)


func tick(dt: float, storm := 0.0) -> void:
	var s := player.sim
	var v := s.speed() if s.mode != RiderSim.Mode.LIFT else 0.0
	var air := s.mode == RiderSim.Mode.AIR
	var fast := smoothstep(2.0, 34.0, v)
	# --- wind
	Sound.loop("wind_low", 0.10 + 0.20 * storm + 0.95 * pow(fast, 1.35), 0.72 + 0.62 * fast)
	Sound.loop("wind_high", 0.08 * storm + 0.72 * pow(smoothstep(12.0, 38.0, v), 1.5) * (1.25 if air else 1.0), 0.75 + 0.60 * fast)
	# --- snow
	var on := s.mode == RiderSim.Mode.GROUND and v > 0.4
	var powder := s.surface == Ground.Surface.POWDER
	var ice := s.surface == Ground.Surface.ICE
	var edge := absf(s.edge)
	var skid := clampf(absf(sin(s.slip)) * 2.0 + s.braking, 0.0, 1.0)
	var bite := clampf(edge * 0.65 + skid * 0.7 + clampf(s.power, 0.0, 0.8) * 0.9, 0.0, 1.5) * smoothstep(3.0, 17.0, v) if on else 0.0
	Sound.loop("glide", (0.12 + 0.42 * fast) * (0.35 if powder else 1.0) if on and not ice else 0.0, 0.8 + 0.5 * fast)
	Sound.loop("carve", bite * (0.45 if powder else 0.85) if not ice else 0.0, 0.78 + 0.34 * fast + 0.12 * skid)
	Sound.loop("powder", (0.25 + 0.75 * bite + 0.4 * fast) if on and powder else 0.0, 0.8 + 0.4 * fast)
	Sound.loop("ice", 0.25 + 0.6 * bite + 0.3 * fast if on and ice else 0.0, 0.8 + 0.5 * fast)
	# --- rails
	var metal := 0.0
	var wood := 0.0
	if s.mode == RiderSim.Mode.GRIND and s.rail != null:
		if s.rail.type.begins_with("rail") or s.rail.type in ["handrail", "container", "bridge", "ski_rack"]:
			metal = 0.85
		else:
			wood = 0.9
	Sound.loop("grind_metal", metal, 0.72 + v * 0.022 + absf(s.balance) * 0.10)
	Sound.loop("grind_wood", wood, 0.75 + v * 0.018)
	Sound.loop("lift_hum", 0.6 if s.mode == RiderSim.Mode.LIFT else 0.0, 1.0)
	# --- a swish for every half turn, a deeper one for flips
	_whoosh -= dt
	if air:
		var mark := int(absf(s.spin) / PI) + int(absf(s.flip) / PI) * 10
		if mark != _spin_mark and _whoosh <= 0.0:
			_spin_mark = mark
			_whoosh = 0.12
			Sound.any("swish", ["a", "b", "c"], 0.42, 0.9 + minf(mark % 10, 6) * 0.06)
	else:
		_spin_mark = 0
	var floaty := smoothstep(0.7, 1.5, s.air_time + s.eta) * smoothstep(0.15, 0.5, s.air_time) * smoothstep(0.05, 0.35, s.eta) if air else 0.0
	Sound.set_air(floaty, dt)


func _on_event(event: String, d: Dictionary) -> void:
	match event:
		"jump":
			Sound.play("pop_perfect" if d.perfect else "pop", 0.75 if d.perfect else 0.55)
		"land":
			if d.air < 0.18 and d.impact < 2.5:
				return
			var k := clampf(d.impact / 12.0, 0.12, 1.0)
			if d.grade == AirMode.Grade.PERFECT and d.air > 0.7:
				Sound.play("land_perfect", 0.55 + 0.4 * k)
			elif k > 0.62:
				Sound.play("land_hard", 0.55 + 0.45 * k, 1.05 - 0.2 * k)
			else:
				Sound.play("land_soft", 0.25 + 0.75 * k, 1.15 - 0.3 * k)
		"grab":
			Sound.play("grab", 0.7)
		"grind_start":
			Sound.play("rail_metal" if d.rail.type.begins_with("rail") or d.rail.type == "handrail" else "rail_wood", 0.8)
		"grind_end":
			Sound.play("rail_metal" if d.rail.type.begins_with("rail") else "rail_wood", 0.35, 1.25)
		"switch_up":
			Sound.play("switch_up", 0.7)
		"hit":
			Sound.play("hit_tree" if d.kind == 0 else "land_hard", 0.95)
		"tumble_hit":
			Sound.any("tumble", ["a", "b", "c"], clampf(d.speed / 10.0, 0.2, 0.9))
		"slam":
			Sound.play("land_hard", 0.9, 0.85)
		"scrape":
			Sound.play("grab", clampf(d.speed / 8.0, 0.3, 0.9), 0.7)
		"boost":
			Sound.play("boost", 0.7)
		"slingshot":
			Sound.play("slingshot", 0.55 + 0.2 * d.stage, 0.9 + 0.12 * d.stage)
		"carve_charge":
			Sound.play("charge", 0.6, 1.0 if d.stage == 1 else 1.34, 0.0)
		"near_miss":
			Sound.play("near_miss", 0.8)
		"stumble":
			Sound.play("land_soft", 0.5, 0.8)
