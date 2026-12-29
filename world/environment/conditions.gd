class_name Conditions
extends RefCounted
## Weather and time-of-day presets. Colours are sRGB; sun azimuth 0 looks straight downhill (+Z).
## "lit" and "shade" are the colours sunlit and shaded snow should end up with; the lights are derived from them.

const PRESETS := {
	"bluebird": {
		"name": "Bluebird", "elev": 36.0, "azim": -58.0, "lit": "fffdf6", "shade": "93b7ee", "bounce": 0.42, "sun": "fff4e0",
		"zenith": "2a6fd6", "mid": "8fc0f2", "horizon": "c3e2fb", "fog": "b9d8f5", "fog_begin": 160.0, "fog_end": 6400.0, "fog_max": 0.86,
		"clouds": 0.42, "cloud": "ffffff", "sun_size": 0.030, "stars": 0.0, "aurora": 0.0, "snow": 0.10, "pool": 0.0, "glow": 1.0, "neon": 0.0, "fill": 0.0, "wind": 0.35,
	},
	"golden": {
		"name": "Golden hour", "elev": 21.0, "azim": -52.0, "lit": "fff0d8", "shade": "98a4e2", "bounce": 0.40, "sun": "ffc887",
		"zenith": "4a80d2", "mid": "e2cfdc", "horizon": "ffd9ae", "fog": "f3c6ae", "fog_begin": 110.0, "fog_end": 5800.0, "fog_max": 0.88,
		"clouds": 0.46, "cloud": "fff0e0", "sun_size": 0.040, "stars": 0.0, "aurora": 0.0, "snow": 0.12, "pool": 0.0, "glow": 1.1, "neon": 0.0, "fill": 0.0, "wind": 0.3,
	},
	"alpenglow": {
		"name": "Alpenglow", "elev": 13.0, "azim": -44.0, "lit": "ffc6b0", "shade": "7f84cf", "bounce": 0.34, "sun": "ff8f78",
		"zenith": "3a3f94", "mid": "b88cc4", "horizon": "ff9f8a", "fog": "d98a9c", "fog_begin": 100.0, "fog_end": 4900.0, "fog_max": 0.88,
		"clouds": 0.55, "cloud": "ffc0b0", "sun_size": 0.046, "stars": 0.25, "aurora": 0.0, "snow": 0.10, "pool": 0.25, "glow": 1.4, "neon": 0.25, "fill": 0.02, "wind": 0.4,
	},
	"storm": {
		"name": "Storm day", "elev": 48.0, "azim": -60.0, "lit": "eef3f9", "shade": "b3c3d9", "bounce": 0.5, "sun": "dfe8f5",
		"zenith": "8ea3bd", "mid": "b4c3d6", "horizon": "c9d5e3", "fog": "c4d1e0", "fog_begin": 12.0, "fog_end": 520.0, "fog_max": 1.0,
		"clouds": 1.0, "cloud": "d8e0ea", "sun_size": 0.0, "stars": 0.0, "aurora": 0.0, "snow": 1.0, "pool": 0.1, "glow": 1.2, "neon": 0.0, "fill": 0.0, "wind": 1.0,
	},
	"night": {
		"name": "Night", "elev": 42.0, "azim": -58.0, "lit": "7889d2", "shade": "35448e", "bounce": 0.45, "sun": "9db8ff",
		"zenith": "080f2c", "mid": "16215a", "horizon": "26356e", "fog": "1c2857", "fog_begin": 60.0, "fog_end": 2600.0, "fog_max": 0.92,
		"clouds": 0.12, "cloud": "3a4678", "sun_size": 0.022, "stars": 1.0, "aurora": 1.0, "snow": 0.22, "pool": 0.72, "glow": 1.7, "neon": 0.8, "fill": 0.06, "wind": 0.3,
	},
}
const ORDER := ["bluebird", "golden", "alpenglow", "storm", "night"]


static func sun_dir(p: Dictionary) -> Vector3:
	var e := deg_to_rad(p.elev)
	var a := deg_to_rad(p.azim)
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))
