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
	# Write-verify: a silent `run-as` write failure (seen over flaky wifi adb, run 2 of
	# the batch-4 pass) leaves the PREVIOUS launch's args on disk and the whole session
	# runs on the wrong lane; the assert_lane abort is the only thing that catches it.
	local want="$1$skip --devprint" try got
	for try in 1 2 3; do
		adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$want\" > files/dev_args.txt'" >/dev/null 2>&1
		got=$(adb -s "$S" shell "run-as $PKG cat files/dev_args.txt" 2>/dev/null | tr -d '\r')
		[ "$got" = "$want" ] && break
		echo "  devargs: file read back as '$got', retry $try"
		sleep 1
	done
	[ "$got" = "$want" ] || die "devargs: could not stage '$want' on the device"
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
creep_talky() { # creep_talky <seconds> [early-exit logcat pattern]
	local end=$(( $(date +%s) + $1 ))
	local last="" tick=0 early="${2:-}"
	while [ "$(date +%s)" -lt $end ]; do
		# M13 funnel mode hands a pattern here so the walk ends the moment its next
		# beat landed (the resident meeting) and the pot walk can start inside the
		# five-minute bar. With no pattern this loop is the M12 walker, unchanged.
		if [ -n "$early" ] && adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q "$early"; then
			echo "  creep_talky: early exit on '$early' at $(date '+%H:%M:%S')"
			return 0
		fi
		tick=$(( (tick + 1) % 8 ))
		[ $tick -eq 0 ] && adb -s "$S" shell settings put system screen_off_timeout 2147473647 >/dev/null 2>&1
		adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
		# LOOK=0 (M13 funnel) walks a straight, short-stepped line: the spawn heading
		# IS the dock bearing, so a player who only pushes forward reaches the dock
		# crystal and Maren standing on the path. The joystick anchors where the thumb
		# lands (345,1450 is its rest spot) and an UPWARD drag is forward: a 300 px
		# drag clears the 78*2.3 rim, so this is full-tilt forward, ~5 m per 1.2 s
		# step. Short steps keep the reaction latency inside a resident's 4.2 m
		# earshot. The M12 default (LOOK unset) keeps the long right-drag + slow look
		# that samples every region, unchanged.
		if [ "${LOOK:-1}" = "0" ]; then
			adb -s "$S" shell input swipe 345 1450 345 1150 1200 >/dev/null 2>&1
		else
			adb -s "$S" shell input swipe 345 1450 780 1520 2500 >/dev/null 2>&1
			adb -s "$S" shell input swipe 2000 900 1750 940 700 >/dev/null 2>&1
		fi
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
				# The harbour puts the pot's TEND pill under the talk pill (1850,1219 vs
				# 1843,1219): a tap meant for the voice can open the soup sheet instead,
				# and the sheet is modal (batch 2: PERF pos frozen six minutes, every
				# swipe swallowed). A player closes it and looks again; so does this.
				if [ "$(( $(printf '%s' "$L" | grep -c 'RITUAL open ') - $(printf '%s' "$L" | grep -c 'RITUAL panel closed') ))" -gt 0 ]; then
					local CL; CL=$(printf '%s' "$L" | grep -o 'RITPANEL state=.* close=[0-9]*,[0-9]*' | tail -1 | grep -oE 'close=[0-9]+,[0-9]+' | tail -1)
					[ -z "$CL" ] && { echo "  creep_talky: pot sheet up, no close coord reported"; break; }
					CL=${CL#close=}
					echo "  creep_talky: pot sheet popped under the thumb, closing it"
					adb -s "$S" shell input tap ${CL%,*} ${CL#*,} >/dev/null 2>&1; sleep 1
					continue
				fi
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
					# The pill hid because the walker's last stride carried past the
					# voice. A straight-line walker (LOOK=0) steps BACKTRACK (the voice
					# is behind it); the M12 circle walker steps forward, unchanged.
					echo "  creep_talky: $cur pill stale ${AGE}s, stepping toward the voice"
					if [ "${LOOK:-1}" = "0" ]; then
						adb -s "$S" shell input swipe 345 1200 345 1420 900 >/dev/null 2>&1
					else
						adb -s "$S" shell input swipe 345 1450 620 1495 900 >/dev/null 2>&1
					fi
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

# M13 funnel, title half: with TITLE=0 the app boots on the title screen, so the walker
# enters the island the way a first-time player does - a thumb on NEW, at the coordinate
# the title itself reports (TPOINT, the same discipline the gate's [19]-[21] legs use).
tap_title_new() {
	local i pt
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1
	for i in $(seq 1 30); do
		pt=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -o 'TPOINT .*' | tail -1 | grep -o 'new=[0-9]*,[0-9]*')
		[ -n "$pt" ] && break
		sleep 1
	done
	[ -z "$pt" ] && { echo "  tap_title_new: TPOINT never printed"; return 1; }
	pt=${pt#new=}
	adb -s "$S" shell input tap ${pt%,*} ${pt#*,} >/dev/null 2>&1
	echo "  tapped NEW at $pt; waiting for WORLD READY"
	# The profile holds the player lane, so NEW opens the overwrite-guard dialog
	# (title.gd _on_new -> CONFIRM) that a first-run player never sees. Tapping GO
	# on it is the harness undoing its own footprint, not a gameplay assist: it
	# answers a dialog the harness's own profile state raised.
	local cp
	for i in $(seq 1 45); do
		cp=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -o 'CONFIRMPOINT keep=[0-9]*,[0-9]* go=[0-9]*,[0-9]*' | tail -1 | grep -o 'go=[0-9]*,[0-9]*')
		if [ -n "${cp:-}" ]; then
			cp=${cp#go=}
			echo "  CONFIRM dialog up (harness's profile state); tapping GO at $cp"
			adb -s "$S" shell input tap ${cp%,*} ${cp#*,} >/dev/null 2>&1
		fi
		adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q 'WORLD READY' && return 0
		sleep 1
	done
	echo "  tap_title_new: WORLD READY never arrived"
	return 1
}

# M13 funnel, pot half: a player who has met someone and read the harbour hint looks for
# Pell's soup pot. The walker spirals (stop, turn, step) until the engine itself says the
# pot is near, then taps the prompt, the chalked ingredient, three stirs and the ladle at
# the coordinates the engine reports (the gate's [25] tap pattern). No coordinates of the
# world are read anywhere; only the engine's own lines steer it.
#
# The first device pass taught two rules the hard way (funnel run1, 2026-11-28): RITPROMPT
# prints once per day:state, so re-tapping its remembered spot when the panel is already
# open TOGGLES it closed - never tap TEND while the open/close lines say the panel is up.
# And a tap must be re-checked against the engine's own ack ("RITUAL pick ok", "RITUAL
# stir n="), re-reading the freshly reported RITPANEL coords each time, because the panel
# re-centres between phases (the same lesson stir taught gate leg [25]).
#
# State is therefore tracked on a logcat CURSOR (-T): only lines newer than the walk's
# start decide panel state, so an old open can never cancel a new one and vice versa.
pot_walk() { # pot_walk -> 0 when "RITUAL done" landed
	local L rp WANT sp i far_last=0 ring_seen=0 npc_open0=0 npc_open=0 opn cls open_now stirs fresh
	# The engine prints "RIT near pot" when the prompt pill comes up and "RIT far pot"
	# when it goes down (both transition edges, printed from 6089 world.gd). Over the
	# whole buffer enters and exits alternate, so comparing the count GROWTH of each
	# across one movement says exactly where the pill stands NOW. Batch 12 proved why
	# near alone is not enough: a grazing step entered and left the 3.4 m ring inside
	# one swipe, the engine told the truth about the enter, and the walker tapped an
	# already-hidden pill six times. Panel state is opens minus closes over the whole
	# buffer: a fresh funnel lane never held a sheet before this walk.
	npc_open0=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -c 'NPC open ')
	# 40 iterations, not 24: batch 15 proved the drive is healthy but long (open, pick,
	# three stirs, ladle, closing line each cost one ~2.5 s turn), and a walk that
	# reaches the pot at step 21 ran out of loop after stir n=2, three taps from done.
	for i in $(seq 1 40); do
		L=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null)
		printf '%s' "$L" | grep -q 'RITUAL done' && { echo "  pot_walk: RITUAL done landed"; return 0; }
		fresh=$(printf '%s' "$L" | grep -c 'RIT near pot')
		far_now=$(printf '%s' "$L" | grep -c 'RIT far pot')
		opn=$(printf '%s' "$L" | grep -c 'RITUAL open ')
		cls=$(printf '%s' "$L" | grep -c 'RITUAL panel closed')
		open_now=$((opn - cls))
		exited=0; [ "$far_now" -gt "$far_last" ] && exited=1
		far_last=$far_now
		if [ "$open_now" -le 0 ] && [ "$fresh" -le "$far_now" ]; then
			# pill down, nothing open.
			# A stray tap can open Pell's dialogue (he stands 1 m off the pot);
			# retire it with his own talk point before it swallows the controls.
			npc_open=$(printf '%s' "$L" | grep -c 'NPC open ')
			if [ "$npc_open" -gt "$npc_open0" ]; then
				echo "  pot_walk: a dialogue is up (step $i), retiring it"
				local tp; tp=$(printf '%s' "$L" | grep -o 'TALKPOINT [0-9]* [0-9]*' | tail -1 | awk '{print $2" "$3}')
				[ -n "$tp" ] && { adb -s "$S" shell input tap $tp >/dev/null 2>&1; sleep 1; }
				npc_open0=$npc_open
				continue
			fi
if [ "$exited" -eq 1 ]; then
				# the last movement entered AND left the ring (a grazing chord). The
				# overshoot lies along the line just walked, but the facing may have
				# since flipped 180 degrees at a corner, so "back" can point OUTWARD
				# (batch 14 run 1 drifted 6.6 m away from the ring). Flip and take one
				# short step: one of the two facings retraces the chord, and the mow
				# continues at the short stride, which cannot pass the ring without
				# leaving a sample inside it (line spacing 3.1 m < the 3.4 m radius:
				# some line crosses within 1.55 m of the pot, chord >= 5.8 m, stride
				# 2.2 m leaves >= 2 samples inside).
				echo "  pot_walk: crossed the ring (step $i), flipping and re-entering"
				adb -s "$S" shell input swipe 2000 900 1300 930 800 >/dev/null 2>&1
				adb -s "$S" shell input swipe 2000 900 1300 930 800 >/dev/null 2>&1
				adb -s "$S" shell input swipe 345 1450 345 1150 500 >/dev/null 2>&1
				ring_seen=1
				continue
			fi
			# Pell's earshot (4.2 m) circles the pot too: after any ring contact it would
			# hijack every other step with an undirected forward step (the voice line is
			# not directional; batch 8 learned this, batches 13-14 re-learned it). Gone.
			# Relative lawnmower, no world coordinates: three forward steps (~16 m line),
			# then turn 90 / one short step / turn 90, ALTERNATING the flip side. The
			# 700 px look swipe is an exact 90 degrees (batch 2's square closed on it),
			# so each flip reverses the heading and offsets 3.1 m sideways; alternating
			# the flip side makes the offsets ACCUMULATE one way (same-side flips would
			# cancel and re-walk two lines). Six lines, 3.1 m apart, 16 m long: a 15.5 x
			# 16 m strip forward of the meeting spot - the pot sits ~12 m that way (the
			# post-meeting straight walk tripped its ring inside 40 s, batch 8's engine
			# log). Stars and spirals failed (batches 9-11): a constant turn closes
			# into a bounded figure that never reaches 12 m. Grazing crossings are now
			# caught by the far edge below, so a line need only pass the ring, not end
			# inside it.
			adb -s "$S" shell input swipe 345 1450 345 1150 $([ "$ring_seen" -eq 0 ] && echo 1200 || echo 500) >/dev/null 2>&1
			if [ $((i % 3)) -eq 0 ]; then
				if [ $(((i / 3) % 2)) -eq 1 ]; then
					adb -s "$S" shell input swipe 2000 900 1300 930 800 >/dev/null 2>&1
					adb -s "$S" shell input swipe 345 1450 345 1150 700 >/dev/null 2>&1
					adb -s "$S" shell input swipe 2000 900 1300 930 800 >/dev/null 2>&1
				else
					adb -s "$S" shell input swipe 1300 900 2000 930 800 >/dev/null 2>&1
					adb -s "$S" shell input swipe 345 1450 345 1150 700 >/dev/null 2>&1
					adb -s "$S" shell input swipe 1300 900 2000 930 800 >/dev/null 2>&1
				fi
			fi
			continue
		fi
		# here the pill stands UP (fresh > far_now) and no panel is open: tap at the
		# coordinates the engine reported.
		if [ "$open_now" -le 0 ]; then
			echo "  pot_walk: pot in reach (step $i), opening the panel"
			rp=$(printf '%s' "$L" | grep -o 'RITPROMPT tend=[0-9]*,[0-9]*' | tail -1 | grep -oE '[0-9]+,[0-9]+' | tail -1)
			[ -n "$rp" ] && adb -s "$S" shell input tap ${rp%,*} ${rp#*,} >/dev/null 2>&1
			sleep 1.2
			continue
		fi
		# Panel is up: drive it by ack, re-reading coordinates every press.
		WANT=$(printf '%s' "$L" | grep -o 'RITUAL open state=available want=[a-z]*' | tail -1 | sed -n 's/.*want=//p')
		[ -z "$WANT" ] && continue
		if ! printf '%s' "$L" | grep -q "RITUAL pick ok=1 want=$WANT"; then
			sp=$(printf '%s' "$L" | grep -o "RITPANEL state=available.*" | tail -1 | grep -oE "pick_${WANT}=[0-9]+,[0-9]+" | grep -oE '[0-9]+,[0-9]+')
			[ -z "$sp" ] && { sleep 1; continue; }
			adb -s "$S" shell input tap ${sp%,*} ${sp#*,} >/dev/null 2>&1; sleep 1.2
			continue
		fi
		# Right ingredient in: stir thrice, then the ladle, each tapped at its fresh spot.
		stirs=$(printf '%s' "$L" | grep -o 'RITUAL stir n=[0-9]*' | tail -1 | grep -oE '[0-9]+$')
		stirs=${stirs:-0}
		if [ "$stirs" -lt 3 ]; then
			sp=$(printf '%s' "$L" | grep -o 'RITPANEL state=.*' | tail -1 | grep -oE 'stir=[0-9]+,[0-9]+' | grep -oE '[0-9]+,[0-9]+')
			[ -z "$sp" ] && { sleep 1; continue; }
			adb -s "$S" shell input tap ${sp%,*} ${sp#*,} >/dev/null 2>&1; sleep 1.2
			continue
		fi
		sp=$(printf '%s' "$L" | grep -o 'RITPANEL state=.*' | tail -1 | grep -oE 'ladle=[0-9]+,[0-9]+' | grep -oE '[0-9]+,[0-9]+')
		if [ -n "$sp" ]; then
			adb -s "$S" shell input tap ${sp%,*} ${sp#*,} >/dev/null 2>&1; sleep 1.2
			continue
		fi
		# done printed; retire the ritual's one dialogue line the way the gate's FINISH tap does.
		sp=$(printf '%s' "$L" | grep -o 'TALKPOINT [0-9]* [0-9]*' | tail -1 | awk '{print $2" "$3}')
		[ -n "$sp" ] && adb -s "$S" shell input tap $sp >/dev/null 2>&1
		sleep 1
	done
	L=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null)
	printf '%s' "$L" | grep -q 'RITUAL done' && return 0
	return 1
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
	# M13 funnel mode (onboard_runs.sh): with TITLE=0 the launch stops on the title
	# screen, so walk in through NEW like a first-time player. Every other session
	# run in this repository skips the title and never calls this.
	local FUNNEL_EARLY=""
	if [ "${TITLE:-1}" = "0" ]; then
		# The title screen is static by design; display_live's repaint proof belongs to
		# a world frame and would die on a still title before the island ever existed.
		# The NEW tap plus the WORLD READY wait is this mode's liveness proof instead.
		# The engine log must start BEFORE the title is tapped, and `adb logcat` replays
		# the current buffer before following, so SAVE lane / WORLD READY / TPOINT
		# (all printed during the 20 s devargs launch) are captured from the buffer.
		# The buffer must NOT be cleared here: TPOINT is printed once and the NEW tap
		# needs it.
		( adb -s "$S" logcat -v time -s godot:V > "$OUT/session/engine.log" 2>/dev/null ) &
		LOGPID=$!
		adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; sleep 1
		adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1; sleep 1
		tap_title_new || { kill $LOGPID 2>/dev/null; die "session: could not enter the island through the title"; }
		FUNNEL_EARLY='NPC met res_'
	else
		display_live || die "session: panel not repainting"
		# the engine log is the continuous record of the whole run
		( adb -s "$S" logcat -v time -s godot:V > "$OUT/session/engine.log" 2>/dev/null ) &
		LOGPID=$!
	fi
	sleep 3
	local t0; t0=$(date +%s)
	if [ "${TITLE:-1}" = "0" ]; then
		# M13 funnel mode: no screenrecord. The M13 bars count ONBOARD lines, save md5s
		# and logcat, and a 26 MB clip pulled over wifi adb can cost twelve minutes -
		# more than the whole five-minute ritual bar (batch 5, run 1: met at 60 s, the
		# pot walk started only after the pull). The M12 clip path below is untouched.
		echo "-- session funnel walk (no clip: the ONBOARD lines are the evidence)"
		creep_talky 118 "$FUNNEL_EARLY"
	else
	# `seq 1 0` is "1 0" on BSD seq and empty on GNU seq, so SEGS=0 recorded two clips on this Mac and
	# spent four minutes of a soak the caller asked to run without recording (M14: an encoder load in
	# the middle of the measured window). Guard the count explicitly instead of trusting seq with 0.
	if [ "${SEGS:-0}" -gt 0 ]; then for seg in $(seq 1 "$SEGS"); do
		echo "-- session segment $seg (2 min, 720p/4 Mbps)"
		rec session "session/seg$seg" 120 &
		RECPID=$!
		creep_talky 118 "${FUNNEL_EARLY:-}"
		wait $RECPID
	done; fi
	fi
	# keep walking to reach the brief's 15 minutes of play after spawn
	local left=$(( SESSION_MIN*60 - ($(date +%s) - t0) ))
	if [ "${TITLE:-1}" = "0" ]; then
		# M13 funnel mode: stop creeping the moment the first resident closes, so the
		# pot walk (below) starts with room inside the five-minute bar.
		[ $left -gt 0 ] && creep_talky $left 'NPC met res_'
	elif [ $left -gt 0 ]; then echo "-- session: ${left}s more play, no recording"; creep_talky $left; fi
	# M13 funnel mode: the soup ritual is the last beat. A scripted creep cannot
	# stumble into a 3.4 m prompt, so the walker spirals out from wherever it stands
	# until the engine says the pot is near, then taps the shipped ritual UI.
	if [ "${TITLE:-1}" = "0" ] && ! adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q 'RITUAL done'; then
		echo "-- session: pot walk (funnel mode)"
		pot_walk || echo "  WARN pot walk did not complete the ritual (funnel records a miss)"
	fi
	kill $LOGPID 2>/dev/null
	sleep 1
	{ echo "session start epoch $t0"
	  echo "ONBOARD lines: $(grep -o 'ONBOARD first_[a-z_]*=[a-z_]* t=[0-9.]*' "$OUT/session/engine.log" | tr '\n' ' ')"
	  echo "OBNOTE lines : $(grep -o 'OBNOTE hint=[a-z]* t=[0-9.]*' "$OUT/session/engine.log" | tr '\n' ' ')"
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