#!/usr/bin/env bash
# Runs every check of the game, a few at a time, and prints one line for each.
# usage: GODOT=/path/to/godot tools/build/test_all.sh [regex]     only checks whose name matches, e.g. "rides|pipes"
# Full output of each check: build/test/<name>.txt. JOBS=n changes how many run at once (default 5).
cd "$(dirname "$0")/../.." || exit 1
export GODOT="${GODOT:-godot}" LOGS="build/test"
mkdir -p "$LOGS"

checks() {
	echo "resources    check_all"
	echo "tricks       trick_test"
	echo "one_take     one_take_test"
	for m in kestrel starlight fang; do echo "lifts_$m  lift_test map=$m"; done
	for m in kestrel starlight; do echo "pipes_$m  pipe_test map=$m"; done
	for m in kestrel starlight fang; do echo "rails_$m  rail_test map=$m"; done
	for i in 1 2 3 4 5; do echo "missions_kestrel_$i  mission_test map=kestrel part=$i/5"; done
	for m in starlight fang; do for i in 1 2 3; do echo "missions_${m}_$i  mission_test map=$m part=$i/3"; done; done
	for m in kestrel starlight fang; do for b in 0 1; do echo "rides_${m}_$b  ride_test map=$m style=1 board=$b"; done; done
}

# One check: fine when the scene says so (exit code 0) and nothing printed an error on the way.
run_check() {
	local name=$1 scene=$2 t=$SECONDS; shift 2
	"$GODOT" --headless --fixed-fps 60 --path . "res://tests/$scene.tscn" -- "$@" > "$LOGS/$name.txt" 2>&1
	local code=$? errors
	errors=$(grep -E "SCRIPT ERROR|^ERROR" "$LOGS/$name.txt" | grep -vc "at exit")
	[ $code = 0 ] && [ "$errors" = 0 ] && echo "ok      $(printf %-20s "$name") $((SECONDS - t)) s" && return
	echo "FAILED  $name  (exit code $code, $errors errors, see $LOGS/$name.txt)"
}
export -f run_check

"$GODOT" --headless --path . --import > "$LOGS/import.txt" 2>&1
{
	checks | grep -E "${1:-.}" | xargs -P "${JOBS:-5}" -I{} bash -c 'run_check {}'
	[[ models =~ ${1:-.} ]] && { python tools/blender/validate.py > "$LOGS/models.txt" 2>&1 && echo "ok      models" || echo "FAILED  models  (see $LOGS/models.txt)"; }
} | tee "$LOGS/summary.txt"
grep -q FAILED "$LOGS/summary.txt" && echo "SOME CHECKS FAILED" && exit 1
echo "ALL CHECKS OK"
