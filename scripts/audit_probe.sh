#!/bin/bash
# Save-safe device audit harness for Drift Isle (docs/QUALITY-AUDIT-BRIEF.md).
# Read-only with respect to the game: every launch is a fresh save in a disposable lane, so the
# player's own save is never a test lane. Writes only under docs/evidence/audit/ and build/audit/.
#
#   ./scripts/audit_probe.sh state          device state + save md5, no launch
#   ./scripts/audit_probe.sh session        the 15-minute continuous first-run session
#   ./scripts/audit_probe.sh regions        four regions: frame, 10 s clip, PERF, one discovery
#   ./scripts/audit_probe.sh controls       short clips per control, plus measured numbers
#   ./scripts/audit_probe.sh ui             HUD, journal, atlas, settings, dialogue, toast
#   ./scripts/audit_probe.sh store          cold start, install size, icon, listing frames
#
# Every phase asserts `SAVE lane=audit` in the engine log and aborts if the game is not in the
# disposable lane, and every phase re-checks the player save md5 at the end.
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
LANE=${LANE:-audit}
OUT=${OUT:-docs/evidence/audit}   # overridable: the polish goal runs it with OUT=docs/evidence/polish
SEGS=${SEGS:-3}                   # session: how many 2-minute recorded segments (shorter for an A/B pair)
SESSION_MIN=${SESSION_MIN:-15}    # session: total minutes of scripted play before the run ends
W=build/audit
SAVE_MD5_PRE=""
mkdir -p "$W"

die() { echo "AUDIT ABORT: $1"; exit 1; }

player_md5() { adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" 2>/dev/null | md5 | tr -d ' '; }

# ---------- device hygiene -------------------------------------------------------------
state_dump() {
	mkdir -p "$OUT"
	{
		echo "captured $(date '+%Y-%m-%d %H:%M:%S %z')  device $S"
		echo "commit $(git rev-parse --short HEAD)$(git diff --quiet || echo '-dirty')"
		echo "low_power=$(adb -s "$S" shell settings get global low_power | tr -d '\r')"
		adb -s "$S" shell dumpsys battery | grep -E "level:|AC powered|USB powered|Max charge current" | sed 's/^ *//'
		echo "stayon_ac=$(adb -s "$S" shell settings get global stay_on_while_plugged_in | tr -d '\r')"
		adb -s "$S" shell wm size | tr -d '\r'
		adb -s "$S" shell wm density | tr -d '\r'
		adb -s "$S" shell dumpsys package "$PKG" | grep -E "versionName|versionCode" | head -2 | sed 's/^ *//'
		echo "apk bytes=$(stat -f %z build/game-debug.apk 2>/dev/null)"
		echo "save_player.json md5=$(player_md5)"
	} | tee "$OUT/device-state.txt"
}

wake() {
	adb -s "$S" shell settings put system screen_off_timeout 2147473647 >/dev/null 2>&1
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; sleep 1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1; sleep 1
}

# The tablet dims its panel on battery and screencap keeps returning the last composited frame.
# A stale frame silently launders a bad look past every pixel check, so prove the panel repaints.
display_live() {
	# Same pass condition the gate uses (a camera drag must move the frame), sampled up to three
	# times: right after a wake the activity is still resuming, so one still sample is a flaky
	# failure rather than a dead panel. Note this DRAGS THE VIEW, so call it before the frame you
	# care about is composed, never between the composition and the capture.
	local tries=0 n
	while [ $tries -lt 3 ]; do
		tries=$((tries+1))
		adb -s "$S" exec-out screencap -p > "$W/live_a.png" 2>/dev/null
		adb -s "$S" shell input swipe 2250 950 1850 950 300 >/dev/null 2>&1; sleep 1
		adb -s "$S" exec-out screencap -p > "$W/live_b.png" 2>/dev/null
		n=$(magick compare -metric AE -fuzz 5% "$W/live_a.png" "$W/live_b.png" null: 2>&1 | awk '{printf "%d\n", $1+0}')
		[ "${n:-0}" -gt 5000 ] && return 0
		echo "  panel sample $tries did not move (${n:-0} px); waking again"
		adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; sleep 1
		adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1; sleep 3
	done
	return 1
}

# ---------- launch / capture -----------------------------------------------------------
# Dev args travel through files/dev_args.txt: Android 16 refuses `am start` on the non-exported
# Godot activity, so intent extras are not an option (same channel verify_adhoc.sh uses).
devargs() {
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1; sleep 1
	# M7: the app boots into the title now; probe launches are world-side, so the skip
	# switch rides along (dev_args.txt is overwritten by this same line each launch).
	# TITLE=0 keeps the title screen (M13 onboarding timing); every probe default still skips it.
	local skip=" --skip-title"
	[ "${TITLE:-1}" = "0" ] && skip=""
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$1$skip --devprint\" > files/dev_args.txt'" >/dev/null 2>&1
	adb -s "$S" logcat -c >/dev/null 2>&1
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
	sleep "${LAUNCH_WAIT:-20}"
}

# Every probe must be in the disposable lane. A typo in a lane argument would otherwise run the
# whole scripted walk on the player's own save.
assert_lane() {
	local tag=$1 dump
	dump="$W/lane-$tag.log"; adb -s "$S" logcat -d -s godot:V > "$dump" 2>/dev/null
	grep -q "SAVE lane=$LANE" "$dump" || { sed 's/^/    /' "$dump" | tail -8; die "$tag: engine is not in lane '$LANE'"; }
}

shot() { # shot <tag> <name>
	assert_lane "$1"
	mkdir -p "$OUT/$(dirname "$2")" "$W/$(dirname "$2")" 2>/dev/null
	adb -s "$S" exec-out screencap -p > "$W/$2.png" 2>/dev/null
	magick "$W/$2.png" -quality 88 "$OUT/$2.jpg" 2>/dev/null || cp "$W/$2.png" "$OUT/$2.jpg"
	echo "  frame $OUT/$2.jpg"
}

rec() { # rec <tag> <name> <seconds>  -- 720p/4 Mbps, the size a clip channel would actually take
	local t=$3
	assert_lane "$1"
	mkdir -p "$OUT/$(dirname "$2")"
	local tag; tag=$(basename "$2")
	adb -s "$S" shell screenrecord --size 1280x720 --bit-rate 4000000 --time-limit "$t" "/sdcard/${tag}.mp4" >/dev/null 2>&1
	adb -s "$S" pull "/sdcard/${tag}.mp4" "$OUT/$2.mp4" >/dev/null 2>&1
	adb -s "$S" shell rm "/sdcard/${tag}.mp4" >/dev/null 2>&1
	echo "  clip $OUT/$2.mp4 $(stat -f %z "$OUT/$2.mp4" 2>/dev/null) B / ${t}s"
}

grab_log() { adb -s "$S" logcat -d -s godot:V > "$1" 2>/dev/null; }

# PERF fps=.. draw=.. prim=.. vram=.. -> fps.csv (the engine emits one every 2 s)
perf_csv() { # perf_csv <logcat file> <csv out>
	python3 - "$1" "$2" <<'PYEOF'
import re, sys
rows = ["t_s,fps,draw_calls,primitives,vram_mb,found,stamina,climb,glide,x,y,z"]
t = 0
for line in open(sys.argv[1], errors="replace"):
    if "PERF fps=" not in line:
        continue
    g = lambda k, d=0: (re.search(k + r"=(-?[0-9.]+)", line) or [None, d])[1]
    pos = re.search(r"pos=(-?[0-9.]+),(-?[0-9.]+),(-?[0-9.]+)", line)
    p = [pos.group(1), pos.group(2), pos.group(3)] if pos else ["", "", ""]
    t += 2
    rows.append(",".join([str(t), g("fps"), g("draw"), g("prim"), g("vram"), g("found"),
                          g("stam"), g("climb"), g("glide")] + p))
open(sys.argv[2], "w").write("\n".join(rows) + "\n")
print("  perf %d samples -> %s" % (len(rows) - 1, sys.argv[2]))
PYEOF
}

# knowledge-free forward creep: a player who has no idea where anything is
creep() { # creep <seconds>
	local end=$(( $(date +%s) + $1 ))
	while [ "$(date +%s)" -lt $end ]; do
		adb -s "$S" shell input swipe 345 1450 780 1520 6000 >/dev/null 2>&1
		adb -s "$S" shell input swipe 2000 900 1750 940 700 >/dev/null 2>&1
	done
}

# M12: the same forward creep, but a player who hears somebody walks up and talks.
# The engine prints one "NPC near <id>" line per fresh approach; on each new one,
# stop, face the voice and walk the conversation to its end the way a thumb would.
creep_talky() { # creep_talky <seconds>
	local end=$(( $(date +%s) + $1 ))
	local last="" tick=0
	while [ "$(date +%s)" -lt $end ]; do
		tick=$(( (tick + 1) % 8 ))
		[ $tick -eq 0 ] && adb -s "$S" shell settings put system screen_off_timeout 2147473647 >/dev/null 2>&1
		adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
		adb -s "$S" shell input swipe 345 1450 780 1520 2500 >/dev/null 2>&1
		adb -s "$S" shell input swipe 2000 900 1750 940 700 >/dev/null 2>&1
		# the stick swipe is released HERE: a tap injected while it is held is swallowed
		# as multi-touch (cost the first session probe every meeting it had a shot at)
		local cur
		cur=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -o 'NPC near res_[a-z]*' | tail -1 | awk '{print $3}')
		if [ -n "${cur:-}" ] && [ "$cur" != "$last" ]; then
			# react the way a player does: stop, turn to the voice, talk now - the
			# walk left earshot twice while an earlier version slept for 12 s
			echo "  creep_talky: reacting to $cur at $(date '+%H:%M:%S')"
			adb -s "$S" shell input swipe 345 1450 470 1470 400 >/dev/null 2>&1
			# Prove the screen really accepts input BEFORE tapping: probe v5 showed the
			# panel swallowing taps until `dismiss-keyguard` ran (the one meeting it did
			# land followed a re-wake; every later reaction logged zero engine presses).
			adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
			adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1
			adb -s "$S" shell svc power stayon true >/dev/null 2>&1
			sleep 1
			local i met=0 tries=0
			for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
				local L; L=$(adb -s "$S" logcat -d -v time -s godot:V 2>/dev/null)
				# "dialogue currently open for this resident" = an open with no met yet
				local opn; opn=$(( $(printf '%s' "$L" | grep -c "NPC open $cur") - $(printf '%s' "$L" | grep -c "NPC met $cur") ))
				local TP EPOCH NOW AGE
				TP=$(printf '%s' "$L" | grep 'TALKPOINT' | tail -1)
				[ -z "${TP:-}" ] && break
				# logcat -v time line begins "MM-DD HH:MM:SS.mmm"
				EPOCH=$(date -j -f '%m-%d %H:%M:%S' "${TP:0:14}" +%s 2>/dev/null) || break
				NOW=$(date +%s); AGE=$(( NOW - EPOCH ))
				# The engine reprints TALKPOINT only while the button is on screen (during
				# a conversation it reads NEXT at the same point). A stale report with
				# nothing open means the pill hid: do NOT tap blind (v5 tapped an empty
				# HUD and even opened the atlas). Step toward the voice once, which makes
				# the engine re-announce the approach and reprint the pill; give up on the
				# third miss and keep walking (probe v5's bug).
				if [ $AGE -gt 4 ] && [ "${opn:-0}" -le 0 ]; then
					tries=$((tries + 1))
					[ $tries -ge 3 ] && { echo "  creep_talky: $cur pill gone ${tries}x, keep walking"; break; }
					echo "  creep_talky: $cur pill stale ${AGE}s, stepping toward the voice"
					adb -s "$S" shell input swipe 345 1450 620 1495 900 >/dev/null 2>&1
					sleep 2
					continue
				fi
				local before after
				before=$(printf '%s' "$L" | grep -c 'TALK press')
				adb -s "$S" shell input tap $(printf '%s' "$L" | grep -o 'TALKPOINT [0-9]* [0-9]*' | tail -1 | awk '{print $2" "$3}') >/dev/null 2>&1
				sleep 1.1
				after=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -c 'TALK press')
				# the engine logs every press it actually took; no delta = the tap never
				# landed, so re-arm the panel rather than walking a dead conversation
				[ "${after:-0}" -le "${before:-0}" ] && { echo "  creep_talky: tap unacknowledged, re-waking panel"
					adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
					adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1; sleep 1; }
				met=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -c "NPC met $cur")
				[ "${met:-0}" -gt 0 ] && break
			done
			# remember the resident only once the meeting landed, so a walk-by gets a
			# second chance on the next approach (their arc is done after success;
			# re-tapping just reads the journal note again)
			[ "${met:-0}" -gt 0 ] && { echo "  creep_talky met $cur"; last=$cur; }
		fi
	done
}

# tap the TALK button wherever the engine says it actually landed (the HUD is stretched, so
# arithmetic on `wm size` misses; the game prints its own coordinates)
tap_talk() {
	local pt; pt=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -o 'TALKPOINT [0-9]* [0-9]*' | tail -1)
	[ -z "$pt" ] && return 1
	set -- $pt
	adb -s "$S" shell input tap "$2" "$3" >/dev/null 2>&1
	echo "  tapped TALK at $2,$3"
}

save_untouched() {
	local now; now=$(player_md5)
	[ -z "$SAVE_MD5_PRE" ] && { echo "  (no pre md5 recorded)"; return 0; }
	if [ "$now" = "$SAVE_MD5_PRE" ]; then echo "  player save md5 unchanged ($now)"
	else echo "  AUDIT WARN: player save md5 CHANGED ($SAVE_MD5_PRE -> $now)"; fi
}

begin() {
	state_dump >/dev/null
	SAVE_MD5_PRE=$(player_md5)
	wake
	adb -s "$S" shell svc power stayon true >/dev/null 2>&1
	echo "phase $1: lane=$LANE save md5 $SAVE_MD5_PRE"
}

# ---------- phases ---------------------------------------------------------------------
phase_regions() {
	begin regions
	mkdir -p "$OUT/regions"
	# Teleported onto a real find per region, taken from DISCOVERABLES (x,z) and only entries with
	# no `needs` gate, so a genuine proximity discovery has to land on its own radius r. Coordinates
	# are the data's, not guessed: a probe aimed at scenery proves nothing about discovery.
	for R in "isle:hut:88,80" "moor:moor_peat:86,-70" "hollow:post_hollow:-36,84" \
	         "lake:lake_drinking_flats:-26,96" "peak:peak_wind_grass:-116,-117"; do
		ID=${R%%:*}; REST=${R#*:}; NAME=${REST%%:*}; AT=${REST##*:}
		D="$OUT/regions/$ID"; mkdir -p "$D"
		echo "-- region $ID ($NAME at $AT)"
		devargs "--fresh --lane $LANE --hour 10 --at $AT"
		display_live || die "$ID: panel is not repainting, refusing to judge stale pixels"
		shot "$ID" "regions/$ID/frame"
		rec "$ID" "regions/$ID/clip" 10
		# one real interaction: walk a little so a proximity find or a resident can land
		creep 25
		local L="$W/log-region-$ID.log"; grab_log "$L"; cp "$L" "$D/engine.log"
		perf_csv "$L" "$D/fps.csv"
		grep -E "REGION|FOUND|NPC|ABILITY|DEMO" "$L" | tail -6 | sed 's/^/    /'
	done
	save_untouched
}

phase_controls() {
	begin controls
	mkdir -p "$OUT/controls"
	# walk / run / stop in one take, with the PERF position stream as the measurement
	devargs "--fresh --lane $LANE --hour 10"
	display_live || die "controls: panel not repainting"
	rec controls "controls/walk-run-stop" 24
	adb -s "$S" shell input swipe 345 1450 700 1500 5000 >/dev/null 2>&1; sleep 1      # walk
	adb -s "$S" shell input swipe 345 1450 900 1530 6000 >/dev/null 2>&1; sleep 1      # run
	adb -s "$S" shell input swipe 345 1450 470 1470 2500 >/dev/null 2>&1; sleep 2      # stop
	grab_log "$W/log-controls-walk.log"; cp "$W/log-controls-walk.log" "$OUT/controls/walk-run-stop.log"
	# camera drag, then a jump, each as its own short clip
	rec controls "controls/camera-drag" 10
	adb -s "$S" shell input swipe 2000 900 1200 900 1500 >/dev/null 2>&1
	adb -s "$S" shell input swipe 1200 900 2000 950 1500 >/dev/null 2>&1
	grab_log "$W/log-controls-cam.log"
	rec controls "controls/jump" 8
	PT=$(adb -s "$S" logcat -d -s godot:V | grep -o 'UPOINT[^"]*jump=[0-9,]*' | tail -1 | sed 's/.*jump=//')
	[ -n "$PT" ] && adb -s "$S" shell input tap ${PT/,/ } >/dev/null 2>&1 && echo "  tapped JUMP at $PT"
	# climb + glide: the ladder runs unattended and prints its own numbers
	devargs "--fresh --lane $LANE --demo --abilities --hour 10"
	rec controls "controls/climb-glide" 40
	grab_log "$W/log-controls-demo.log"; cp "$W/log-controls-demo.log" "$OUT/controls/climb-glide.log"
	grep -E "DEMO|TRAVERSE|ABILITY|PERF fps" "$W/log-controls-demo.log" | tail -8 | sed 's/^/    /'
	# swim: the deep-water rule first (no snorkel -> push-back), then with the gear granted.
	# `--deep` is the engine's own "stand in open water at depth no shore snap allows" switch, so it
	# needs no coordinates of its own; the snorkel is normally bram's gift after 4 lake finds.
	devargs "--fresh --lane $LANE --deep --hour 10"
	rec controls "controls/swim-blocked" 20
	grab_log "$W/log-controls-deep.log"; cp "$W/log-controls-deep.log" "$OUT/controls/swim-blocked.log"
	devargs "--fresh --lane $LANE --gear snorkel --deep --hour 10"
	rec controls "controls/swim-on" 20
	grab_log "$W/log-controls-swim.log"; cp "$W/log-controls-swim.log" "$OUT/controls/swim-on.log"
	grep -E "DEVDEEP|SWIM|BLOCK" "$W/log-controls-swim.log" | tail -6 | sed 's/^/    /'
	# talk: range, tap target, advance, journal, relaunch restore
	devargs "--fresh --lane $LANE --npc 0 --hour 12"
	rec controls "controls/talk" 20
	tap_talk; sleep 2; shot controls "controls/dialogue-open"
	tap_talk; sleep 1; tap_talk; sleep 1; tap_talk; sleep 2
	grab_log "$W/log-controls-talk.log"; cp "$W/log-controls-talk.log" "$OUT/controls/talk.log"
	grep -E "NPC|TALK" "$W/log-controls-talk.log" | tail -8 | sed 's/^/    /'
	save_untouched
}

phase_session() {
	begin session
	mkdir -p "$OUT/session"
	# EXTRA appends engine dev switches (EXTRA="--wateroff") so a full scripted session can be replayed with
	# one system hidden. `${EXTRA:+ $EXTRA}` rather than `${EXTRA:-}` so that an unset EXTRA leaves the
	# argument file byte-identical to every session run recorded in this repository, trailing space included
	# in what is not written.
	devargs "--fresh --lane $LANE --hour 10${EXTRA:+ $EXTRA}"
	display_live || die "session: panel not repainting"
	# the engine log is the continuous record of the whole run
	( adb -s "$S" logcat -v time -s godot:V > "$OUT/session/engine.log" 2>/dev/null ) &
	LOGPID=$!
	sleep 3
	local t0; t0=$(date +%s)
	for seg in $(seq 1 "$SEGS"); do
		echo "-- session segment $seg (2 min, 720p/4 Mbps)"
		rec session "session/seg$seg" 120 &
		RECPID=$!
		creep_talky 118
		wait $RECPID
	done
	# keep walking to reach the brief's 15 minutes of play after spawn
	local left=$(( SESSION_MIN*60 - ($(date +%s) - t0) ))
	[ $left -gt 0 ] && { echo "-- session: ${left}s more play, no recording"; creep_talky $left; }
	kill $LOGPID 2>/dev/null
	sleep 1
	{ echo "session start epoch $t0"
	  echo "first FOUND   : $(grep -m1 'FOUND ' "$OUT/session/engine.log" || echo none)"
	  echo "first NPC open: $(grep -m1 'NPC open' "$OUT/session/engine.log" || echo none)"
	  echo "first NPC met : $(grep -m1 'NPC met'  "$OUT/session/engine.log" || echo none)"
	  echo "distinct met  : $(grep -o 'NPC met res_[a-z]*' "$OUT/session/engine.log" | sort -u | wc -l | tr -d ' ') $(grep -o 'NPC met res_[a-z]*' "$OUT/session/engine.log" | sort -u | sed 's/NPC met //' | tr '\n' ' ')"
	  echo "found total   : $(grep -o 'found=[0-9]*' "$OUT/session/engine.log" | tail -1)"
	  echo "wall minutes  : $(( ($(date +%s) - t0) / 60 ))"
	} | tee "$OUT/session/milestones.txt"
	grep -E "WORLD READY|UPOINT" "$OUT/session/engine.log" | head -3 | sed 's/^/  /'
	save_untouched
}

phase_ui() {
	begin ui
	mkdir -p "$OUT/ui"
	devargs "--fresh --lane $LANE --hour 10"
	display_live || die "ui: panel not repainting"
	shot ui "ui/hud-day"
	# discovery toast: teleport onto a find and grab the frame while the toast is up (2.2 s + fade)
	devargs "--fresh --lane $LANE --hour 10 --at 122,96"
	sleep 4; shot ui "ui/discovery-toast"
	devargs "--fresh --lane $LANE --journal"
	shot ui "ui/journal"
	devargs "--fresh --lane $LANE --atlas"
	shot ui "ui/atlas"
	devargs "--fresh --lane $LANE --npc 0 --talk --hour 12"
	shot ui "ui/dialogue"
	# settings by touch, from the panel the player has to find on their own
	devargs "--fresh --lane $LANE --hour 10"
	PT=$(adb -s "$S" logcat -d -s godot:V | grep -o 'UPOINT[^"]*settings=[0-9,]*' | tail -1 | sed 's/.*settings=//')
	[ -n "$PT" ] && adb -s "$S" shell input tap ${PT/,/ } >/dev/null 2>&1 && sleep 2 && shot ui "ui/settings"
	devargs "--fresh --lane $LANE --hour 21"
	shot ui "ui/hud-night"
	# phone aspect, only if it can be restored and verified in a trap
	if adb -s "$S" shell wm size 2400x1080 >/dev/null 2>&1; then
		trap 'adb -s "$S" shell wm size reset >/dev/null 2>&1' EXIT INT TERM
		devargs "--fresh --lane $LANE --hour 10"; sleep 6
		shot ui "ui/phone-2400x1080"
		adb -s "$S" shell wm size reset >/dev/null 2>&1
		trap - EXIT INT TERM
		echo "  phone aspect: set, captured, reset -> $(adb -s "$S" shell wm size | tr -d '\r')"
	else
		echo "  phone aspect: UNTESTED (wm size refused)" | tee "$OUT/ui/phone-aspect-untested.txt"
	fi
	save_untouched
}

phase_store() {
	begin store
	mkdir -p "$OUT/store"
	# This phase used to `rm -f files/dev_args.txt` to get a true cold start, which the lane guard
	# aborted - correctly. With no dev_args the game opens files/save_player.json, the player's own
	# island, and starts autosaving into it. A cold-start measurement is not worth a real save, so
	# both cold starts below stay inside the audit lane: one empty, one restored. A genuine
	# first-install boot is measured by the gate's own check [5], which does hold a `pm clear`.
	cold_start() { # $1 = devargs, $2 = label
		# Three bugs lived here. (1) It called devargs(), which writes the args AND launches, then
		# cleared logcat afterwards - erasing the very boot lines the lane guard needs, so the guard
		# aborted blaming the lane. (2) The timed launch was a second `monkey`, which does not restart
		# a live app, so the "cold start" number was the time to resume an already-running game.
		# (3) Both failures looked like engine problems. Now: write args, clear the log, then
		# `am start -S`, which stops the package as part of starting it, and time that boot.
		adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1; sleep 1
		adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$1 --devprint\" > files/dev_args.txt'" >/dev/null 2>&1
		adb -s "$S" shell logcat -c >/dev/null 2>&1
		local t0; t0=$(python3 -c "import time;print(int(time.time()*1000))")
		adb -s "$S" shell am start -S -n "$PKG/com.godot.game.GodotAppLauncher" >/dev/null 2>&1
		local waited=0
		while [ $waited -lt 40 ]; do
			sleep 1; waited=$((waited+1))
			if adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q "WORLD READY"; then break; fi
			done
		local t1; t1=$(python3 -c "import time;print(int(time.time()*1000))")
		adb -s "$S" logcat -d -s godot:V > "$OUT/store/cold-start-$2.log" 2>/dev/null
		grep -q "SAVE lane=$LANE" "$OUT/store/cold-start-$2.log" \
			|| { tail -6 "$OUT/store/cold-start-$2.log"; die "cold start $2: engine is not in lane '$LANE'"; }
		echo "cold start [$2] launch -> WORLD READY: $((t1-t0)) ms (${waited}s of polling)"
	}
	{ cold_start "--fresh --lane $LANE" fresh
	  cold_start "--lane $LANE" restored
	  grep -E "VERSION|WORLD READY|SCALING|SAVE|PERF" "$OUT/store/cold-start-fresh.log" | head -8 | sed 's/^/  /'
	  echo "installed APK on device: $(adb -s "$S" shell dumpsys package $PKG | grep -m1 -oE 'codePath=[^ ]*' | tr -d '\r')"
	  echo "build/game-debug.apk: $(du -h build/game-debug.apk | cut -f1)  ($(stat -f %z build/game-debug.apk) B)"
	  echo "release AAB (debug-signed, see docs/PLAY-LISTING.md): $(du -h build/*.aab 2>/dev/null | head -1)"
	} | tee "$OUT/store/cold-start.txt"
	# app icon as the store sees it, pulled out of the APK rather than screenshotted
	# (2026-11-26 fix: the Godot 4.7 template ships res/mipmap-*/icon.webp, not
	# ic_launcher*.png, so both old patterns missed and launcher-icon.png was never
	# written; the mipmap icon.webp is now the last-resort pattern, and magick
	# converts webp to png so the evidence stays a png either way)
	magick "$OUT/store/launcher-icon.png" 2>/dev/null || true
	unzip -o -j -q build/game-debug.apk 'res/mipmap-*/ic_launcher.png' -d "$W/icon" 2>/dev/null || \
	unzip -o -j -q build/game-debug.apk '*ic_launcher*.png' -d "$W/icon" 2>/dev/null || \
	unzip -o -j -q build/game-debug.apk '*mipmap*/icon.webp' -d "$W/icon" 2>/dev/null
	ls -1 "$W/icon" 2>/dev/null | tail -1 | while read -r f; do magick "$W/icon/$f" "$OUT/store/launcher-icon.png" 2>/dev/null || cp "$W/icon/$f" "$OUT/store/launcher-icon.png"; echo "  icon $OUT/store/launcher-icon.png from $f"; done
	shot store "store/first-frame"
	save_untouched
}

# One phase per invocation used to be the contract, which meant `audit_probe.sh regions controls
# ui store` ran only `regions` and still exited 0 - a silent, successful-looking gap in the audit.
# Every argument is now dispatched, and an unknown name fails the run instead of being ignored.
[ $# -ge 1 ] || { echo "usage: $0 state|session|regions|controls|ui|store [more phases...]"; exit 2; }
for P in "$@"; do
	case "$P" in
		state) state_dump ;;
		session) phase_session ;;
		regions) phase_regions ;;
		controls) phase_controls ;;
		ui) phase_ui ;;
		store) phase_store ;;
		*) echo "unknown phase: $P"; exit 2 ;;
	esac
	echo "phase $P done"
done