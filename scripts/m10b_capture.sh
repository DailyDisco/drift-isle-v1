#!/bin/bash
# M10b desktop evidence captures: the rebuilt HUD in the journal's own language.
# Same discipline as m8_capture.sh: one game run per frame, disposable DRIFT_SAVE
# lanes (never the player lane), and every frame must carry the marker it claims
# (or it is reported MISSING/WRONG and the harness exits non-zero).
# Usage: scripts/m10b_capture.sh [only...]   (no args = all)
set -u
cd "$(git rev-parse --show-toplevel)"
G=${GODOT_BIN:-/opt/homebrew/bin/godot}
OUT=${OUT:-build/m10bcap}
UD="$OUT/user"
LOGS="$OUT/logs"
mkdir -p "$UD" "$LOGS"
GFX="--path game --font-support=disabled --user-dir $UD"
ONLY_LIST=""
if [ $# -gt 0 ]; then ONLY_LIST="$*"; fi
FAIL=0

wipe_shots() {
	local p
	for p in shot; do
		rm -f "$UD/$p.png" "$UD/Drift Isle/$p.png" \
			"$HOME/Library/Application Support/Godot/app_userdata/Drift Isle/$p.png"
	done
}

runone() { # runone TIMEOUT LOG EXTRA... ; returns when the run prints SHOTSAVED or TIMEOUT hits
	local t="$1" log="$2"; shift 2
	: > "$log"
	DRIFT_SAVE="$RUNLANE" "$G" $GFX "$@" >>"$log" 2>&1 &
	local pid=$! i=0
	while [ "$i" -lt "$t" ]; do
		grep -q "SHOTSAVED\|SHOTFAIL" "$log" 2>/dev/null && break
		kill -0 "$pid" 2>/dev/null || break
		sleep 1; i=$((i+1))
	done
	sleep 1
	kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null
	return 0
}

cap() { # cap NAME EXTRA_ARGS...  (marker grep string last after --)
	local name="$1"; shift
	local marker=""
	local args=()
	while [ $# -gt 0 ]; do
		if [ "$1" = "--" ]; then shift; marker="$1"; shift; break; fi
		args+=("$1"); shift
	done
	[ -n "$ONLY_LIST" ] && ! echo " $ONLY_LIST " | grep -q " $name " && return 0
	RUNLANE="$name"; wipe_shots
	local log="$LOGS/$name.log"
	runone 90 "$log" -- "${args[@]}"
	local src
	src=$(grep -o 'SHOTSAVED .*' "$log" | tail -1 | sed 's/^SHOTSAVED //; s/ err=.*$//')
	[ -z "$src" ] && src="$UD/shot.png"
	if [ ! -f "$src" ]; then echo "MISSING $name (no shot file)"; FAIL=1; return 0; fi
	if [ -n "$marker" ] && ! grep -q "$marker" "$log"; then
		echo "WRONG $name (log lacks '$marker' -> frame is not what it claims)"; FAIL=1; return 0
	fi
	cp "$src" "$OUT/m10b_$name.png"
	echo "CAP $name $(md5 -q "$OUT/m10b_$name.png") $(grep -o 'SHOTSAVED.*' "$log" | tail -1 | cut -d'/' -f9-)"
}

W="--skip-title --fresh"
# Shipped HUD, day and night: parchment plates, four discs with first-use labels,
# corner map with arrow/north tick. A fresh lane has never pressed a disc, so the
# label row is exactly as a new player sees it.
cap hud_day        $W --lane m10bday   --hour 12.0 --shot -- "WORLD READY"
cap hud_night      $W --lane m10bnite  --hour 23.5 --shot -- "CLOCK pinned hour=23"
# The pre-M10b HUD behind --hudclassic, captured beside the new one so the A/B
# claim ("the old HUD, untouched") has frames, not just an AB line.
cap hud_classic    $W --lane m10bclas  --hour 12.0 --hudclassic --shot -- "AB hudclassic=1"
# The atlas folded into journal navigation: row 0 of the book.
cap journal        $W --lane m10bjr    --meetall --journal --shot -- "JOURNAL regions"
# Toast + caption on parchment plates (day, one lane each). --at 90,82 lands on a shore
# find the same way m8_capture's toast_caption did: the auto-collect prints FOUND and the
# toast rides the same 2.2 s window the shot delay lands inside.
cap toast          $W --lane m10btoast --at 90,82 --shot --shotdelay 1.0 -- "FOUND "
cap caption        $W --lane m10bcap   --captions --shot --shotdelay 2.0 -- "CAPTION ambience=1"
exit $FAIL