class_name Perf
extends RefCounted
## Tiny frame profiler. While off a mark costs one branch. Switch it on with "Show performance" in the options,
## or add ?perf to the web address; the web build then also publishes window.followCamPerf once a second.

const HITCH := 0.07                ## seconds; longer frames are kept with their breakdown

static var on := false
static var asked := false          ## ?perf in the address
static var frames := 0
static var sums := {}              ## name -> microseconds since the last report
static var now := {}               ## the same for the current frame
static var hitches: Array = []     ## the last few slow frames: {ms, at, parts}
static var report := {}
static var _start := {}
static var _since := 0.0
static var _clock := 0.0


## Prints how long loading took up to here (only with ?perf, or "Show performance" on desktop).
static func stage(text: String) -> void:
	if asked:
		print("load %6d ms  %s" % [Time.get_ticks_msec(), text])


static func begin(id: String) -> void:
	if on:
		_start[id] = Time.get_ticks_usec()


static func end(id: String) -> void:
	if on:
		now[id] = int(now.get(id, 0)) + Time.get_ticks_usec() - int(_start[id])


## Call once per frame with the real frame time. Returns true when a new report is ready.
static func frame(dt: float) -> bool:
	if not on:
		return false
	_clock += dt
	if dt > HITCH:
		hitches.append({"ms": int(dt * 1000.0), "at": snappedf(_clock, 0.1), "parts": now.duplicate()})
		if hitches.size() > 12:
			hitches.pop_front()
	for id: String in now:
		sums[id] = int(sums.get(id, 0)) + now[id]
	now.clear()
	frames += 1
	_since += dt
	if _since < 1.0:
		return false
	report = {
		"fps": snappedf(frames / _since, 0.1),
		"scale": snappedf(Quality.scale, 0.01),
		"process_ms": snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, 0.01),
		"draws": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		"tris": int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		"parts": {},
	}
	for id: String in sums:
		report.parts[id] = snappedf(sums[id] / 1000.0 / frames, 0.01)
	sums.clear()
	frames = 0
	_since = 0.0
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.followCamPerf = %s" % JSON.stringify({"report": report, "hitches": hitches}), true)
	return true
