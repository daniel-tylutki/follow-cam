class_name GameMode
extends Node
## What the current ride is about. Main owns exactly one; it is told about input, time and the end.

var main: Main
var session: Session
var hud: Hud


func enter(m: Main) -> void:
	main = m
	session = m.session
	hud = m.hud
	session.interacted.connect(_on_interact)
	begin()


func leave() -> void:
	if session and session.interacted.is_connected(_on_interact):
		session.interacted.disconnect(_on_interact)
	finish()


## Hooks.
func begin() -> void:
	pass

func tick(_dt: float) -> void:
	pass

func finish() -> void:
	pass

func reset_pressed() -> void:
	pass

func title() -> String:
	return ""

func _on_interact(kind: String, _what: Variant) -> void:
	if kind == "out":
		rescue("Out of bounds")


## Back onto the last good line, with a short blink.
func rescue(why := "") -> void:
	main.blink(func() -> void:
		if not session.player.rescue():
			session.spawn_at(session.world.map.info.spawns[0].id)
		session.cam.cut())
	if why != "":
		hud.titles.call_out(why, false)
