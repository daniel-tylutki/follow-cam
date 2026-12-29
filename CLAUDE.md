# FOLLOW CAM

Open-world ski and snowboard game. Godot 4.8 (GDScript, Compatibility renderer), all models made by Blender scripts,
exported as a single-threaded web game. The camera is a friend who skis behind you filming; missions are their "shot list",
the endless mode is "One Take", collectibles are film cans.

## Run, build, test

    # play the web build (any static server works, no special headers): http://localhost:8060
    python -m http.server 8060 --directory build/web

    # release export (preset "Web", threads off, custom page ui/web/shell.html)
    "C:/Users/danie/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe" --headless --path . --export-release "Web" build/web/index.html

    # checks; run --import first after adding a class_name script, .glb, image or sound
    "C:/Users/danie/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe" --headless --path . --import
    "C:/Users/danie/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe" --headless --path . res://tests/check_all.tscn                       # loads every resource
    "C:/Users/danie/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe" --headless --fixed-fps 60 --path . res://tests/trick_test.tscn       # trick recognition and scoring
    "C:/Users/danie/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe" --headless --fixed-fps 60 --path . res://tests/ride_test.tscn -- map=kestrel style=1 board=0
    "C:/Users/danie/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe" --headless --fixed-fps 60 --path . res://tests/mission_test.tscn -- map=fang only=f_needle,f_wreck style=1
    python tools/blender/validate.py                                              # every .glb, and names used by maps

    # models (all, or by module/asset name), maps (numpy, so use Blender's Python), menu postcards
    "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup --python tools/blender/build_assets.py -- [names]
    "C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe" tools/mapgen/build_maps.py [kestrel starlight fang onetake]
    GODOT="C:/Users/danie/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe" tools/build/postcards.sh

`FC_FINAL=1` before build_maps.py compresses harder (use it for releases). Sounds are synthesised by `tools/audio/build_audio.py tools/audio/dsp.py tools/audio/music.py tools/audio/sfx.py`.
Always judge the RELEASE export: debug web builds run at half speed, and release strips `assert()` with everything inside it.
Tools for looking at things: `tests/tools/shot.tscn` (stills), `play.tscn` (drives the real game from a command list),
`film.tscn`, `pose_sheet.tscn`. Add `?perf` to the web address for frame times.

## Controls (core/controls.gd registers them in code; also gamepad and touch)

A/D steer, spin in the air. W tuck / front flip. S brake / back flip. S+A/D power carve. Space crouch, release to pop.
Shift burn stoke. J K L I (or Z X C V) grabs, with Shift the hard ones. Q/E butter and rail switch-ups. F lift, start shot.
R back on track / restart. M map. T/G set / go to marker. B view. H photo. Esc pause.

## Layout

- `core/` assets and shared materials, controls, saves, quality governor, perf, warm-up of effects
- `game/` main (states, menus), session (one loaded map + player), friend's lines, juice, `modes/` free ride, mission, One Take, title
- `physics/` rider simulation at 120 Hz without nodes: ground (heightfield + ramp patches + platforms), rails, `modes/` ground, air, grind...
- `player/` input to simulation, bot (tests, title screen, NPCs), `visual/` procedural pose
- `tricks/` tracker (what was done), combo (score, multiplier, landing grades)
- `camera/follow_cam.gd` springs, framing, FOV kick, hand sway, impulses
- `world/` map loading, terrain (CDLOD in the vertex shader), scatter, features, lifts, NPCs, light presets, `endless/`
- `missions/` one script per type; the missions themselves are data in `tools/mapgen/maps/*.py`
- `fx/`, `audio/`, `ui/` (hud, menus, theme, web page), `shaders/`, `tests/`
- `tools/blender/` model scripts, `tools/mapgen/` mountains, `tools/audio/` synthesis. Not exported.

Maps are generated: edit `tools/mapgen/maps/<id>.py`, rebuild, never edit `world/maps/data/`. If a map's border changes, rebuild
`backdrop` too. A new map also goes into `world/maps/map_list.gd`.

## Conventions

- Metres. x across the slope, z grows downhill, y up. Yaw 180 degrees faces downhill.
- Blender: +Y forward (Godot -Z), +Z up, origin on the ground, scale applied, vertex colours only, no textures. Materials called
  `glow` / `glow_far` become emissive.
- Kicker ramps bring their own base plane, so terrain work cannot bend a ramp. Trick assist turns the skis with the flight path.

## Things that cost time to find out

- Lit shaders: Godot 4.8's area light code takes 0.6 s per shader to compile under Direct3D. `shell.html` switches it off.
- `adjustment_enabled` in world_lighting.gd looks useless but keeps one shader path at every resolution; without it the first
  resolution change freezes the browser for 0.8 s.
- The sky is drawn on the far plane; keep the camera's near plane at 0.3 or distant ridges break up.
- There is no limiter in the browser: mix levels are `LOOP_GAIN` / `SHOT_GAIN` in audio/sound.gd. No bus effects or generators on web.
- Colours in shaders are sRGB, but `ALBEDO` read inside `light()` is linear. A light with shadows is a second, additive pass.
- Touch buttons must send real InputEvents (`Input.parse_input_event`), menus do not see `Input.action_press`.
