class_name GearMenu
extends Menu
## Skis or board, stance, outfit and hat, shown on the live rider.


func build() -> void:
	main.showcase(true)
	var g: Dictionary = Save.data.gear
	heading("Gear", "★ %d collected. Medals and film cans unlock outfits." % Save.stars())
	stepper("Ride", ["Skis", "Snowboard"], 1 if g.board else 0, func(i: int) -> void: _change("board", i == 1))
	stepper("Stance", ["Regular", "Goofy"], 1 if g.goofy else 0, func(i: int) -> void: _change("goofy", i == 1))
	var looks := Outfits.LIST.map(func(o: Dictionary) -> String: return o.name if Save.stars() >= o.need else "%s  ★%d" % [o.name, o.need])
	stepper("Outfit", looks, int(g.outfit), func(i: int) -> void: _outfit(i))
	stepper("Headwear", Outfits.HAT_NAMES, int(g.hat), func(i: int) -> void: _change("hat", i))
	column.add_child(UiKit.spacer(12))
	item("Done", func() -> void: main.back(), 24)


func _change(key: String, v: Variant) -> void:
	Save.data.gear[key] = v
	Save.touch()
	main.session.apply_gear()


func _outfit(i: int) -> void:
	# locked outfits can be tried on here, but only owned ones are kept
	if Save.stars() >= Outfits.LIST[i].need:
		_change("outfit", i)
	else:
		main.session.player.rig.set_outfit(i, int(Save.data.gear.hat))


func close() -> void:
	super()
	if main.session:
		main.session.apply_gear()
	main.showcase(false)
