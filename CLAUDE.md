# FOLLOW CAM

Open-world ski and snowboard game. Godot 4.8 (GDScript, Compatibility renderer), all models made by Blender scripts,
exported as a single-threaded web game. The camera is a friend who skis behind you filming; missions are their "shot list",
the endless mode is "One Take", collectibles are film cans.

## Run, build, test

    # play the web build (any static server works, no special headers): http://localhost:8060
    python -m http.server 8060 --directory build/web

Everything else below is for Git Bash in the project folder, with these set:

    export GODOT="C:/Users/danie/Downloads/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe"
    BLENDER="C:/Program Files/Blender Foundation/Blender 5.3/blender.exe"
    BPY="C:/Program Files/Blender Foundation/Blender 5.3/5.3/python/bin/python.exe"      # Blender's own Python, it has numpy

    # release export (preset "Web", threads off, custom page ui/web/shell.html)
    "$GODOT" --headless --path . --export-release "Web" build/web/index.html

    # needed after adding or rebuilding a class_name script, .glb, image or sound, or you look at the old one
    "$GODOT" --headless --path . --import

    # every check (about 80 s), one line each, details in build/test/. JOBS=6 changes how many at once, a pattern picks some
    tools/build/test_all.sh
    tools/build/test_all.sh "rails|pipes"
    # one scene on its own; the options are at the top of each script
    "$GODOT" --headless --fixed-fps 60 --path . res://tests/mission_test.tscn -- map=fang only=f_needle,f_wreck style=1

    # drives the exported game in headless Chrome or Edge: keys, touch, a pretend gamepad, frame rates, pictures (Node 22+)
    node tools/build/web_drive.mjs "do=ready;tap Enter;wait 1;tap Enter;wait 1;ready;down KeyW;fps 5;shot ride"

    # what the scripts make: models, mountains (FC_FINAL=1 in front compresses harder, for releases), sounds, map card pictures
    "$BLENDER" --background --factory-startup --python tools/blender/build_assets.py -- [module or asset names]
    "$BPY" tools/mapgen/build_maps.py [kestrel starlight fang onetake]
    "$BPY" tools/audio/build_audio.py [names]
    tools/build/postcards.sh

Tests (`tests/`): `check_all` loads every resource, `trick_test` recognition and scoring, `ride_test` the autopilot down every
run, `mission_test` every mission through the real game flow, `one_take_test` the endless mode, `pipe_test` airs in the half pipes,
`rail_test` how much of every rail gets used at five speeds, `lift_test` getting on and staying on every chairlift. `tools/blender/validate.py` checks the .glb files and names used by maps.
To look at things: `tests/tools/shot.tscn` (stills), `play.tscn` (drives the real game from a command list), `film.tscn`,
`pose_sheet.tscn`. Add `?perf` to the web address for frame times.

Always judge the RELEASE export: debug web builds run at half speed, and release strips `assert()` with everything inside it.
Models, maps and sounds are in the repository although scripts make them; `build/` is not.

## Controls (core/controls.gd registers them in code; also gamepad and touch)

A/D steer, spin in the air. W tuck / front flip. S brake / back flip. S+A/D power carve. Space crouch, release to pop.
Shift burn stoke. J K L I (or Z X C V) grabs, with Shift the hard ones. Q/E butter and rail switch-ups. F lift, start shot.
R back on track / restart. M map. T/G set / go to marker. B view. H photo. Esc pause.
Gamepad: left stick, A pop, RT stoke, X Y B LB grabs, LB/RB butter, d-pad up interact, down reset, left/right marker, Back map,
Start pause. In menus A select, B back, Y again. On-screen texts name buttons with `Controls.label()` / `fill_in("{jump} to pop")`.

## Layout

- `core/` assets and shared materials, controls, saves, quality governor, perf, warm-up of effects
- `game/` main (states, menus), session (one loaded map + player), friend's lines, juice, `modes/` free ride, mission, One Take, title
- `physics/` rider simulation at 120 Hz without nodes: ground (heightfield + ramp patches + platforms), rails, `modes/` ground, air, grind...
- `player/` input to simulation, bot (tests, title screen, NPCs), `visual/` procedural pose
- `tricks/` tracker (what was done), combo (score, multiplier, landing grades)
- `camera/follow_cam.gd` springs, framing, FOV kick, hand sway, impulses
- `world/` map loading, terrain (CDLOD in the vertex shader), scatter, features, lifts, skiers and birds, light presets, `endless/`
- `missions/` one script per type; the missions themselves are data in `tools/mapgen/maps/*.py`
- `fx/`, `audio/`, `ui/` (hud, menus, theme, web page), `shaders/`, `tests/`
- `tools/blender/` model scripts, `tools/mapgen/` mountains, `tools/audio/` synthesis, `tools/build/` test runner, browser driver.
  `tools/` and `tests/` are not exported.

Maps are generated: edit `tools/mapgen/maps/<id>.py`, rebuild, never edit `world/maps/data/`. If a map's border changes, rebuild
`backdrop` too. A new map also goes into `world/maps/map_list.gd`.

## Conventions

- Metres. x across the slope, z grows downhill, y up. Yaw 180 degrees faces downhill.
- Blender: +Y forward (Godot -Z), +Z up, origin on the ground, scale applied, vertex colours only, no textures. Materials called
  `glow` / `glow_far` become emissive.
- Kicker ramps bring their own base plane, so terrain work cannot bend a ramp. Trick assist turns the skis with the flight path.
- A crash (`BailMode`) is a tumble, then `s.rise` 0..1: getting up across the slope (`player/visual/get_up_poses.gd`), turning downhill last.
  Look at it with `pose_sheet` set=getup, or the `crash` command of `play.tscn`. Holding jump makes it twice as fast.
- Rail assist: a pop right before a rail becomes a hop onto it (`_fit_to_rail`), in the air the rider is pulled over it and pressed
  down a little (`_rail_assist`). Never pull along the rail, that brakes. `rail_test` is the judge.
- `Ground` is one shared object: `sample()` leaves its answer in fields that the next skier overwrites. Read them at once; what a
  rider stands on is kept in `RiderSim.on_patch`, `on_platform`, `surface` (`stand()`).

## Things that cost time to find out

- Lit shaders: Godot 4.8's area light code takes 0.6 s per shader to compile under Direct3D. `shell.html` switches it off.
- `adjustment_enabled` in world_lighting.gd looks useless but keeps one shader path at every resolution; without it the first
  resolution change freezes the browser for 0.8 s.
- The sky is drawn on the far plane; keep the camera's near plane at 0.3 or distant ridges break up.
- There is no limiter in the browser: mix levels are `LOOP_GAIN` / `SHOT_GAIN` in audio/sound.gd. No bus effects or generators on web.
- Colours in shaders are sRGB, but `ALBEDO` read inside `light()` is linear. A light with shadows is a second, additive pass.
- Anti-aliasing: a pixel's centre can lie outside its triangle, varyings are extrapolated there (dotted facet edges). The terrain
  shader steps back inside with `corner`.
- In the Compatibility renderer a MultiMesh that has custom data but no colours mixes the two up: no `COLOR` in such shaders, or give it white colours (chairs).
- MultiMesh custom data and colours are half floats on the web: whole numbers above 2048 and metres on a long lift get rounded.
- Moving things need the session's `tick()`, not `_process` or `TIME`: only the former stops when the game is paused.
- Godot's `ui_accept` / `ui_cancel` have no gamepad buttons of their own; controls.gd adds A and B.
- "Resources still in use at exit" from headless runs is harmless, test_all.sh ignores it.
- Touch buttons must send real InputEvents (`Input.parse_input_event`), menus do not see `Input.action_press`.
