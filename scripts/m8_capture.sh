#!/bin/bash
# M8 desktop evidence captures. One game run per frame, disposable DRIFT_SAVE
# lanes (never the player lane), unique shot names, and a per-frame provenance
# line: the run's own log must contain the marker the frame claims to show, or
# the frame is reported MISSING/WRONG and the harness exits non-zero.
# Usage: scripts/m8_capture.sh [only...]   (no args = all)
set -u
cd "$(git rev-parse --show-toplevel)"
G=${GODOT_BIN:-/opt/homebrew/bin/godot}
OUT=${OUT:-build/m8cap}
UD="$OUT/user"
LOGS="$OUT/logs"
mkdir -p "$UD" "$LOGS"
GFX="--path game --font-support=disabled --user-dir $UD"
LOGS_ONLY=""
if [ $# -gt 0 ]; then   # positional name list == ONLY filter (documented usage)
	LOGS_ONLY="$*"
fi
FAIL=0

wipe_shots() {
	local p
	for p in shot credits title; do
		rm -f "$UD/$p.png" "$UD/Drift Isle/$p.png" \
			"$HOME/Library/Application Support/Godot/app_userdata/Drift Isle/$p.png"
	done
}

runone() { # runone TIMEOUT LOG EXTRA... ; returns when the run prints SHOTSAVED (fast) or TIMEOUT hits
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

cap() { # cap NAME EXTRA_ARGS...  (world screen; marker grep string last after --)
	local name="$1"; shift
	local marker=""
	local args=()
	local eng=()
	while [ $# -gt 0 ]; do
		if [ "$1" = "--eng" ]; then shift; eng+=("$1" "$2"); shift 2; continue; fi
		if [ "$1" = "--" ]; then shift; marker="$1"; shift; break; fi
		args+=("$1"); shift
	done
	[ -n "${ONLY:-}" ] && [ "$ONLY" != "$name" ] && return 0
	[ -n "$LOGS_ONLY" ] && ! echo " $LOGS_ONLY " | grep -q " $name " && return 0
	RUNLANE="$name"; wipe_shots
	local log="$LOGS/$name.log"
	runone 90 "$log" "${eng[@]+"${eng[@]}"}" -- "${args[@]}"
	local src
	src=$(grep -o 'SHOTSAVED .*' "$log" | tail -1 | sed 's/^SHOTSAVED //; s/ err=.*$//')
	[ -z "$src" ] && src="$UD/shot.png"
	if [ ! -f "$src" ]; then echo "MISSING $name (no shot file)"; FAIL=1; return 0; fi
	if [ -n "$marker" ] && ! grep -q "$marker" "$log"; then
		echo "WRONG $name (log lacks '$marker' -> frame is not what it claims)"; FAIL=1; return 0
	fi
	cp "$src" "$OUT/$name.png"
	local sum; sum=$(md5 -q "$OUT/$name.png")
	echo "CAP $name $sum $(grep -o 'SHOTSAVED.*' "$log" | tail -1 | cut -d'/' -f9-)"
}

# Title-screen shots (title.gd writes title.png/credits.png)
capt() { # capt NAME EXTRA... -- MARKER
	local name="$1"; shift
	local marker=""
	local args=()
	while [ $# -gt 0 ]; do
		if [ "$1" = "--" ]; then shift; marker="$1"; shift; break; fi
		args+=("$1"); shift
	done
	[ -n "${ONLY:-}" ] && [ "$ONLY" != "$name" ] && return 0
	[ -n "$LOGS_ONLY" ] && ! echo " $LOGS_ONLY " | grep -q " $name " && return 0
	RUNLANE="$name"; wipe_shots
	local log="$LOGS/$name.log"
	runone 60 "$log" -- "${args[@]}"
	local src
	src=$(grep -o 'SHOTSAVED .*' "$log" | tail -1 | sed 's/^SHOTSAVED //; s/ err=.*$//')
	[ -z "$src" ] && src="$UD/title.png"
	if [ ! -f "$src" ]; then echo "MISSING $name (no shot file)"; FAIL=1; return 0; fi
	if [ -n "$marker" ] && ! grep -q "$marker" "$log"; then
		echo "WRONG $name (log lacks '$marker')"; FAIL=1; return 0
	fi
	cp "$src" "$OUT/$name.png"
	echo "CAP $name $(md5 -q "$OUT/$name.png") $(grep -o 'TITLE boot.*\|TITLE continue=.*' "$log" | tail -1)"
}

# Seed the ES save lanes once (readable by the title screen peek).
DRIFT_SAVE=esen timeout 45 "$G" $GFX -- --fresh --skip-title --lang es --savenow >"$LOGS/seed_esen.log" 2>&1
DRIFT_SAVE=esel timeout 45 "$G" $GFX -- --fresh --skip-title --lang es --textscale 1.18 --savenow >"$LOGS/seed_esel.log" 2>&1
DRIFT_SAVE=enel timeout 45 "$G" $GFX -- --fresh --skip-title --textscale 1.18 --savenow >"$LOGS/seed_enel.log" 2>&1

W="--skip-title --fresh --fullres"
cap hud_day        $W --lane capday --shot -- "WORLD READY"
cap hud_night      $W --lane capnight --hour 23.5 --shot -- "CLOCK pinned hour=23"
cap journal        $W --lane capjr --meetall --journal --shot -- "JOURNAL residents listed="
cap journal_night  $W --lane capjrn --hour 23.5 --meetall --journal --shot -- "JOURNAL residents listed="
cap journal_es     $W --lane capjres --lang es --meetall --journal --shot -- "active=es"
cap journal_large  $W --lane capjrl --textscale 1.18 --meetall --journal --shot -- "DEBUG textscale=1.18"
cap atlas          $W --lane capat --revealall --mapopen --shot -- "DEBUG mapopen=1"
cap atlas_night    $W --lane capatn --hour 23.5 --revealall --mapopen --shot -- "DEBUG mapopen=1"
cap atlas_shapes   $W --lane capats --markershapes --revealall --mapopen --shot -- "MARKERS shapes=1"
cap dialog         $W --lane capdlg --npc 0 --talk --shot -- "TALK press"
cap dialog_night   $W --lane capdlgn --hour 23.5 --npc 0 --talk --shot -- "TALK press"
cap settings       $W --lane capst --settings --shot -- "SPOT text0="
cap settings_es    $W --lane capstes --lang es --settings --shot -- "active=es"
cap settings_large $W --lane capstl --textscale 1.18 --settings --shot -- "DEBUG textscale=1.18"
cap caption        $W --lane capcap --captions --shot --shotdelay 2.0 -- "CAPTION ambience=1"
cap toast_caption  $W --lane capcapt --captions --at 90,82 --shot --shotdelay 2.0 -- "CAPTION chime=1"
cap motion         $W --lane capmot --motionreduced --settings --shot -- "MOTION reduced=true"
cap pause          $W --lane cappz --pauseopen --shot -- "PAUSE open=1"
cap pause_es       $W --lane cappzes --lang es --pauseopen --shot -- "active=es"
cap pause_es_large $W --lane cappzesl --lang es --textscale 1.18 --pauseopen --shot -- "DEBUG textscale=1.18"
cap run_toggle     $W --lane caprt --runtoggle --settings --shot -- "SETTINGS set run_mode"
capt title_en      --fresh --ttshot title -- "TITLE fresh=1"
capt title_es      --lane esen --ttshot title -- "locale=es"
capt title_es_large --lane esel --ttshot title -- "TITLE textscale=1.18"
capt credits_en    --fresh --ttshot credits -- "CREDITS"
capt credits_es    --lane esen --ttshot credits -- "CREDITS"
capt credits_es_large --lane esel --ttshot credits -- "TITLE textscale=1.18"
# Maximum text scale in the other locale on the parchment panels:
cap journal_es_large $W --lane capjresl --lang es --textscale 1.18 --meetall --journal --shot -- "DEBUG textscale=1.18"
cap settings_es_large $W --lane capstesl --lang es --textscale 1.18 --settings --shot -- "DEBUG textscale=1.18"
cap atlas_es       $W --lane capates --lang es --revealall --mapopen --shot -- "active=es"
cap atlas_es_large $W --lane capatesl --lang es --textscale 1.18 --revealall --mapopen --shot -- "DEBUG textscale=1.18"
# Aspect proxies on desktop (real three-aspect proof is the tablet wm size batch):
cap aspect_21x9    $W --lane capw21 --eng --resolution 1200x540 --settings --shot -- "SPOT text0="
cap aspect_ph2     $W --lane capw20 --eng --resolution 1280x576 --settings --shot -- "SPOT text0="
exit $FAIL