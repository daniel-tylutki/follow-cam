class_name StatsPanel
extends HudPart
## Frame rate and where the time goes. Off by default ("Show performance" in the options).


func tick(_dt: float) -> void:
	if Perf.on:
		queue_redraw()


func _draw() -> void:
	if not Perf.on or Perf.report.is_empty():
		return
	var r := Perf.report
	var lines: Array[String] = ["%.0f fps   3D %d%%   %d draws   %dk tris" % [r.fps, roundi(r.scale * 100.0), r.draws, r.tris / 1000], "script %.1f ms" % r.process_ms]
	for id: String in r.parts:
		lines.append("%s  %.2f" % [id, r.parts[id]])
	for i in lines.size():
		UiKit.text(self, Vector2(48, 150 + i * 17), lines[i], 13, UiKit.PAPER, 600, false, 0, 5)
