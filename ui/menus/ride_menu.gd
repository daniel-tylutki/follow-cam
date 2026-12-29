class_name RideMenu
extends Menu
## Free ride: pick a mountain and the weather.

var _map := 0
var _cond := 0
var _cards: Array[MapCard] = []


func build() -> void:
	heading("Drop in", "Pick a mountain. Go anywhere.")
	var ids := MapList.ids()
	_map = maxi(ids.find(str(Save.data.last_map)), 0)
	_cards.clear()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	for i in ids.size():
		var c := MapCard.new()
		c.setup(MapList.get_map(ids[i]))
		c.pressed.connect(func() -> void: _start(i))
		c.focus_entered.connect(func() -> void: _pick(i))
		row.add_child(c)
		_cards.append(c)
	column.add_child(UiKit.spacer(14))
	var names := Conditions.ORDER.map(func(id: String) -> String: return Conditions.PRESETS[id].name)
	var step := stepper("Conditions", names, _default_condition(), func(i: int) -> void: _cond = i)
	step.custom_minimum_size.x = 520
	_cond = step.index
	_stepper = step
	first = _cards[_map]


var _stepper: Stepper


func _default_condition() -> int:
	var ids := MapList.ids()
	return maxi(Conditions.ORDER.find(str(MapList.get_map(ids[_map]).conditions)), 0)


func _pick(i: int) -> void:
	if i == _map:
		return
	_map = i
	_cond = _default_condition()
	_stepper.index = _cond
	_stepper.queue_redraw()


func _start(i: int) -> void:
	_pick(i)
	main.start_free_ride(MapList.ids()[i], Conditions.ORDER[_cond])
