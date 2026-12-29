#!/usr/bin/env bash
# Takes the pictures on the map cards from the game itself and writes ui/cards/<map>.webp.
# usage: GODOT=/path/to/godot tools/build/postcards.sh
cd "$(dirname "$0")/../.." || exit 1
snap() { "${GODOT:-godot}" --path . --rendering-driver opengl3 --fixed-fps 60 --audio-driver Dummy --resolution 1920x1080 res://tests/tools/play.tscn -- "do=ready;tips off;$1" > /dev/null 2>&1; }
snap "free kestrel golden;hud 0;wait 0.3;bot woods 20;wait 15;card kestrel 0.52 0.56 0.62" &
snap "free starlight night;hud 0;wait 0.3;place 134 770 180 22;bot prime 62 1;wait 2.1;card starlight 0.5 0.58 0.52" &
snap "free fang alpenglow;hud 0;wait 0.3;place 484 600 180 24;bot needle 60 1;wait 3.0;card fang 0.52 0.52 0.62" &
wait
