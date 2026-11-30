#!/bin/bash
# Ad-hoc end-to-end verification for Drift Isle (not a test suite).
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}; PKG=com.craftdigital.driftisle; D=$(dirname "$0")
# The test lane on the tablet. The real isolation here is not an Android profile: on this
# device a secondary user cannot be brought to the foreground from adb (measured), and the
# launch channel would run the game as the player anyway. The isolation is the save rescue
# below - the profile's save leaves the device before pm clear can touch it, and goes back
# at the end, whatever the run did. TEST_USER exists to make a non-zero lane fail loudly
# rather than silently degrade into a run on the player's profile.
U=${TEST_USER:-0}
if [ "$U" != "0" ]; then
	# Secondary Android users cannot be driven from adb on this tablet: measured, this
	# device - `am start-user --force` is "unknown option", `cmd package exec` does not
	# exist, run-as has no --user, and launching a non-exported activity as another user
	# is refused. monkey launches as the FOREGROUND user, so a secondary-user script
	# would clear the test profile while the game actually runs - and saves - as the
	# player. Refuse that accident instead of performing it.
	echo "ABORT: this tablet cannot bring a secondary user to the foreground from adb; the isolated lane would run as user 0 anyway. Use the user-0 lane: the script backs the save up out of the profile first and restores it at the end."
	exit 2
fi
adb -s "$S" shell am force-stop "$PKG"
# Wireless adb idles out: the [3] clean APK build talks to no device for minutes, the
# tablet drops the tcp transport, and [5] then fails `install` on a dead link (observed
# twice, 11:12 and 11:47 - both runs corrupted downstream of that one line). A host:port
# serial is wireless by shape, so keep the pipe warm with a 5 s heartbeat and reconnect
# it if it still dies; USB serials are untouched.
case "$S" in
*:*) ( while :; do
			adb -s "$S" shell echo . >/dev/null 2>&1 || adb connect "$S" >/dev/null 2>&1
			sleep 5
		done ) & KEEPALIVE=$!
		trap 'kill $KEEPALIVE 2>/dev/null' EXIT
		echo "  wireless keepalive armed for $S (pid $KEEPALIVE)" ;;
esac
# pm clear below deletes the whole app-private files/ dir, so EVERY save the game can write has
# to leave the device first and come back at the end, whatever the run did. The live lane on this
# build is save_player.json (SaveService.LANE_DEFAULT); the legacy profile save is save.json, and
# since M1 (docs/SAVE-FORMAT.md) each lane can also have a `.bak` (previous known-good save) and
# `.corrupt.<epoch>` files (quarantined payloads). The rescue therefore discovers every file whose
# name starts with "save" from the device instead of assuming a fixed list, and recorded absence
# is itself state that gets restored. Rescuing only save.json once meant a verification run
# deleted the player's real island and left its own test progress in place, with this script
# reporting "save restored" the whole time; a file that exists but cannot be copied is a stop, not
# a skip, because a rescue that quietly drops unreadable bytes is that same accident in a new hat.
mkdir -p build/save-vault
adb -s "$S" shell "run-as $PKG sh -c 'cd files 2>/dev/null && ls'" 2>/dev/null | tr -d '\r' \
	| grep -E '^save' > build/save-vault/pre-gate-list.txt || true
: > build/save-vault/pre-gate-index.txt
while IFS= read -r SV; do
	[ -n "$SV" ] || continue
	SB="build/save-vault/pre-gate-$SV"
	if adb -s "$S" exec-out "run-as $PKG cat files/$SV" > "$SB" 2>/dev/null </dev/null; then
		# Poison check: exec-out can carry the remote stderr into the capture, and a rescue
		# file holding "No such file or directory" would restore as a save and destroy the
		# lane it replaced. A rescued save (or its backup) must parse; quarantined payloads
		# and temp files are corrupt or partial BY DEFINITION and are copied verbatim.
		case "$SV" in
			*.corrupt.*|*.tmp) : ;;
			*) python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$SB" 2>/dev/null </dev/null || {
				echo "  save rescue: $SV copied but the bytes are not JSON (contaminated read?) - stopping before the gate"
				rm -f build/save-vault/pre-gate-*
				exit 2
			} ;;
		esac
		echo "  save rescue: $SV $(wc -c < "$SB") bytes -> $SB (md5 $(md5 -q "$SB"))"
		echo "$SV" >> build/save-vault/pre-gate-index.txt
		# Keep the two human-facing copies docs/STATUS.md names, byte-identical.
		case "$SV" in
			save.json|save_player.json) cp "$SB" "$D/tablet-save-backup-$SV";;
		esac
	else
		echo "  save rescue: $SV exists on the device but could not be copied - stopping before the gate (roadmap section 2.1)"
		rm -f build/save-vault/pre-gate-*
		exit 2
	fi
done < build/save-vault/pre-gate-list.txt
L=$D/hermes-verify-driftisle.log; fail=0; note(){ echo "  $1"; }
# One script error per frame fills the default logcat ring in seconds and the evidence from
# the checks below scrolls out of it, so give the buffer room to keep the whole run.
adb -s "$S" logcat -G 16M >/dev/null 2>&1
echo "[1] content + script parse validation"
./scripts/validate.sh >/dev/null 2>&1 && note "PASS validate.sh" || { note "FAIL validate.sh"; fail=1; }
echo "[2] traversal: climb a cliff, then glide (desktop demo)"
SNAPSHOT=1 WAIT=24 EXTRA="--skip-title --demo --abilities --hour 10" ./scripts/run_desktop.sh >/dev/null 2>&1
CL=$(grep -o 'DEMO climb y0=[0-9.]* y1=[0-9.]*' build/run.log | tail -1)
GR=$(grep -o 'DEMO glide y0=[0-9.]* y1=[0-9.]* rate=[0-9.]*' build/run.log | tail -1)
gain=$(echo "$CL" | awk -F'[= ]' '{printf "%.1f", $6-$4}')
rate=$(echo "$GR" | awk -F'rate=' '{print $2}')
awk -v g="${gain:-0}" 'BEGIN{exit !(g>3.0)}' && note "PASS climb gained ${gain} m ($CL)" || { note "FAIL climb ($CL)"; fail=1; }
awk -v r="${rate:-99}" 'BEGIN{exit !(r<6.0)}' && note "PASS glide fall rate ${rate} m/s (free fall would be ~45)" || { note "FAIL glide rate ($GR)"; fail=1; }
grep -q 'DEMO DONE' build/run.log && note "PASS demo completed" || { note "FAIL demo hung/aborted"; fail=1; }
echo "[3] clean APK build"
./scripts/build_android.sh >/dev/null 2>&1 && note "PASS build $(du -h build/game-debug.apk | cut -f1)" || { note "FAIL build"; fail=1; }
# M1 acceptance: Android Auto Backup has to be true in the BUILT artifact, not just in
# export_presets.cfg - the preset is intent, the manifest is the promise the OS keeps when a
# reinstall brings the island back (docs/SAVE-FORMAT.md).
ABK=$("$HOME/Library/Android/sdk/build-tools/36.1.0/aapt2" dump xmltree build/game-debug.apk --file AndroidManifest.xml 2>/dev/null | grep -m1 'android:allowBackup')
# aapt2 renders this boolean either as "=true" or as the raw flag "0xffffffff" depending on
# version; anything else - including the empty string from a manifest without the attribute -
# is a fail.
echo "$ABK" | grep -qE '=true|0xffffffff' && note "PASS Android Auto Backup enabled in the built manifest" || { note "FAIL allowBackup not true in the built manifest ($ABK)"; fail=1; }
echo "[4] 16 KB page alignment"
"$HOME/Library/Android/sdk/build-tools/36.1.0/zipalign" -c -P 16 4 build/game-debug.apk >/dev/null 2>&1 && note "PASS zipalign -P 16" || { note "FAIL zipalign"; fail=1; }
echo "[5] install + cold launch + perf"
# Over wireless the link can be absent exactly when the install starts (the tablet sleeps, or
# the app restarts its adb daemon). Reconnect and retry once before calling it a failure; a
# stale build passing the rest of the gate is worse than a slow install.
install_apk() {
	adb -s "$S" install -r --user "$U" build/game-debug.apk 2>&1 | grep -q Success
}
install_apk && note "PASS install (user $U)" || {
	case "$S" in *:*) adb connect "$S" >/dev/null 2>&1; sleep 2;; esac
	if install_apk; then
		note "PASS install (user $U, after reconnect)"
	else
		note "FAIL install"; fail=1
	fi
}
adb -s "$S" shell am force-stop --user "$U" "$PKG"; adb -s "$S" shell pm clear --user "$U" "$PKG" >/dev/null; adb -s "$S" logcat -c
# M7: pm clear wiped files/, so seed the dev-arg channel before the cold launch. These
# checks ([5]-[9]) are world probes - joystick, stamina, counter, save-survival - and the
# cold boot now lands on the title, which the dedicated [19] checks in its own right.
adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"--skip-title --devprint\" > files/dev_args.txt'" >/dev/null 2>&1
adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
# Poll for the first PERF tick, up to 30 s past the old 14 s nap. A cold boot right after
# pm clear rebuilds the Vulkan pipeline cache, so PERF can land late; sleeping a fixed 14
# s then reading once reported fps=none on boots that had assembled the world just fine.
for t in $(seq 1 22); do sleep 2; adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q 'PERF fps=' && break; done
adb -s "$S" logcat -d -s godot:V > "$L" 2>/dev/null
grep -q 'WORLD READY' "$L" && note "PASS world assembled" || { note "FAIL no WORLD READY"; fail=1; }
grep -q 'SCALING' "$L" && note "PASS mobile 3D scaling active" || note "note: scaling line absent"
# Not the performance gate: this sample is taken while the world is still streaming in, so it only
# proves the engine is actually running. The harbour number the contract cares about is checked in
# [12] against 55. Saying so here, because "PASS fps=57" above a 30 threshold reads as a weaker test
# than it is if the two numbers are not labelled.
FPS=$(grep -o 'fps=[0-9]*' "$L" | tail -1 | cut -d= -f2); [ "${FPS:-0}" -ge 30 ] && note "PASS fps=$FPS" || { note "FAIL fps=${FPS:-none}"; fail=1; }
echo "[6] touch joystick moves the player"
B=$(grep -o 'pos=[-0-9,]*' "$L" | tail -1 | cut -d= -f2)
adb -s "$S" shell input swipe 345 1450 800 1520 4000; sleep 3; adb -s "$S" logcat -d -s godot:V > "$L.2"
A=$(grep -o 'pos=[-0-9,]*' "$L.2" | tail -1 | cut -d= -f2)
[ -n "$B" ] && [ "$B" != "$A" ] && note "PASS moved $B -> $A" || { note "FAIL no movement"; fail=1; }
echo "[7] stamina drains while running and refills at rest"
S1=$(grep -o 'stam=[0-9]*' "$L.2" | cut -d= -f2 | sort -n | head -1)
sleep 5; adb -s "$S" logcat -d -s godot:V > "$L.3"
S2=$(grep -o 'stam=[0-9]*' "$L.3" | tail -1 | cut -d= -f2)
[ "${S1:-100}" -lt 100 ] && [ "${S2:-0}" -gt "${S1:-0}" ] && note "PASS stamina drained to $S1 while running, recovered to $S2" || { note "FAIL stamina $S1 -> $S2"; fail=1; }
echo "[8] discovery counter advances"
FN=$(grep -o 'found=[0-9]*' "$L.3" | tail -1 | cut -d= -f2)
[ "${FN:-0}" -ge 1 ] && note "PASS found=$FN" || { note "FAIL counter=${FN:-none}"; fail=1; }
echo "[9] save survives force-stop (position + discovery)"
adb -s "$S" shell am force-stop "$PKG"; sleep 1; adb -s "$S" logcat -c
adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 12
adb -s "$S" logcat -d -s godot:V > "$L.4" 2>/dev/null
RD=$(grep 'WORLD READY' "$L.4" | tail -1); note "$RD"
echo "$RD" | grep -q 'loaded=true' && echo "$RD" | grep -q "found=$FN" && note "PASS save restored" || { note "FAIL save lost"; fail=1; }
echo "[10] frame capture on device"
adb -s "$S" exec-out screencap -p > "$D/hermes-verify-driftisle.png"
SZ=$(stat -f %z "$D/hermes-verify-driftisle.png" 2>/dev/null || echo 0); [ "$SZ" -gt 100000 ] && note "PASS screenshot ${SZ}B" || { note "FAIL screenshot"; fail=1; }
echo "[11] night sky on device: pinned clock, 100+ stars, moon in a cleared lane"
# Dev args go through user://dev_args.txt (see World._dev_args): Android 16 refuses
# `am start` on the non-exported Godot activity, so intent extras are not an option.
# Evidence images go into docs/ as JPEG: a raw tablet PNG is ~4 MB, and three of them per
# feature would bury the repo. Quality 88 keeps HUD text crisp in review.
wake() {
	# A tablet that has dropped its panel (it is on battery, so `svc power stayon` does not
	# apply) keeps answering adb and keeps compositing the LAST frame to screencap. Every
	# night-screenshot check below would then pass or fail on a stale frame from an earlier
	# session, which is worse than no check at all. So: wake, dismiss the keyguard, and
	# prove the panel is live by dragging the view and confirming the frame actually moves.
	adb -s "$S" shell settings put system screen_off_timeout 2147483647 >/dev/null
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null; sleep 1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null; sleep 1
}
display_live() {
	# Same pass condition every time (a drag must move the frame), but sampled up to three
	# times: right after a wake the activity is still resuming, and one still sample is a
	# flaky failure rather than evidence of a dead panel.
	local tries=0 n
	while [ $tries -lt 3 ]; do
		tries=$((tries+1))
		adb -s "$S" exec-out screencap -p > /tmp/live_a.png
		adb -s "$S" shell input swipe 2250 950 1850 950 300 >/dev/null; sleep 1
		adb -s "$S" exec-out screencap -p > /tmp/live_b.png
		n=$(magick compare -metric AE -fuzz 5% /tmp/live_a.png /tmp/live_b.png null: 2>&1 | awk '{printf "%d\n", $1+0} END{if (NR==0) printf "0\n"}')
		[ "${n:-0}" -gt 5000 ] && return 0
		note "  panel sample $tries did not move (${n:-0} px); waking again"
		adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null; sleep 1
		adb -s "$S" shell wm dismiss-keyguard >/dev/null; sleep 3
	done
	return 1
}
# pm clear deletes files/, and the game only creates it on its first run, so make sure the
# directory exists before writing the dev-arg channel into it.
# M7: devargs runs are world-side probes, and the app now boots into the title, so every
# legacy call site gets --skip-title without each line repeating it. devargs_t() is the
# title-bound variant (raw args, no injection) used by the M7 title checks themselves.
devargs() { adb -s "$S" shell am force-stop "$PKG"; adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$1 --skip-title --devprint\" > files/dev_args.txt'"; adb -s "$S" logcat -c; adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 20; }
devargs_t() { adb -s "$S" shell am force-stop "$PKG"; adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$1 --devprint\" > files/dev_args.txt'"; adb -s "$S" logcat -c; adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 20; }
wake
devargs "--lookmoon --hour 24.0"
# (The liveness guard lives at the head of check [12], where the game is in normal play mode.
# Here the camera is pinned at the moon, so a drag is not a reliable way to prove the panel is
# painting; that is a property of the pinned-clock mode, not of the tablet.)
devargs "--lookmoon --hour 24.0"
adb -s "$S" logcat -d -s godot:V > "$L.5" 2>/dev/null
grep -q 'DEVARGS' "$L.5" && note "PASS dev args reached the debug build" || { note "FAIL dev args channel dead (run-as or non-debug build?)"; fail=1; }
# strings.csv is not an imported resource, so an export-filter slip ships an APK whose tr()
# silently returns raw keys. The boot line is the only place that proves the catalog is in the PCK.
grep -q 'I18N en rows=' "$L.5" && note "PASS translation catalog packaged on device ($(grep -o 'I18N en rows=[0-9]*' "$L.5" | tail -1))" || { note "FAIL I18N catalog not in APK (content/i18n/strings.csv missing from export)"; fail=1; }
PIN=$(grep -o 'CLOCK pinned hour=[0-9.]*' "$L.5" | tail -1)
echo "$PIN" | grep -q 'hour=24' && note "PASS clock pinned on device ($PIN)" || { note "FAIL clock not pinned ($PIN)"; fail=1; }
SI=$(grep -o 'STARS inview=[0-9]*' "$L.5" | tail -1 | cut -d= -f2)
[ "${SI:-0}" -ge 100 ] && note "PASS stars in view ${SI} of 2200 (engine count)" || { note "FAIL stars=${SI:-none}"; fail=1; }
adb -s "$S" exec-out screencap -p > build/tab_night_check.png
./scripts/check_frame.sh night build/tab_night_check.png | sed 's/^/  /' | sed 's/$/ (night ramp + star blobs)/'
./scripts/check_frame.sh night build/tab_night_check.png >/dev/null || { note "FAIL night frame"; fail=1; }
./scripts/check_frame.sh moon build/tab_night_check.png | sed 's/^/  /' | sed 's/$/ (moon blob)/'
./scripts/check_frame.sh moon build/tab_night_check.png >/dev/null || { note "FAIL moon not in frame"; fail=1; }
echo "[12] daytime no-regression: no star leakage, sky still brightens to the horizon"
# Every pixel judgement in the rest of this script is worthless if the tablet is showing a frame
# the compositor stopped refreshing, which this device does when it dims on battery. A stale panel
# returns the SAME bytes however hard you drag, so a 400 px camera drag that moves nothing fails
# the run. It is measured here, in a bright, unpinned, free-camera frame, because the same drag on
# the pinned dark night frame moved only 1.4-3.6 k px out of 5.4 M: the panel was painting, the
# scene simply had nothing high-contrast to move. Same 5000 px bar as always, honest backdrop.
wake
# The pixel judgement below is about the sky, not about anyone's save, so it must not render from
# the player's own lane. The profile was `pm clear`ed and a rescue is held, so this was never raw
# data at risk - but one broken restore in that chain and a screenshot check is writing into the
# player's island (audit finding 7). A disposable lane costs nothing and removes the dependency.
devargs "--fresh --lane gate --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.6" 2>/dev/null
adb -s "$S" exec-out screencap -p > build/tab_day_check.png
DFPS=$(grep -o 'fps=[0-9]*' "$L.6" | tail -1 | cut -d= -f2)
# The contract says the harbour holds at least 55 fps, so the gate enforces 55 and not a number
# chosen to be comfortably passed. Observed on this build, daytime harbour, five green runs in a
# row: 58, 56, 57, 58, 56. That is a 1 fps margin, so a future FAIL here is a real regression to
# fix, not a threshold to lower - the same trap the night-sky star count was nearly walked into.
[ "${DFPS:-0}" -ge 55 ] && note "PASS day fps=$DFPS with the new sky" || { note "FAIL day fps=${DFPS:-none}"; fail=1; }
./scripts/check_frame.sh day build/tab_day_check.png | sed 's/^/  /' | sed 's/$/ (ramp + stars off)/'
./scripts/check_frame.sh day build/tab_day_check.png >/dev/null || { note "FAIL day frame regressed"; fail=1; }
# Liveness of the panel, measured after the frames above were captured so the test drag cannot
# perturb a frame that is being judged.
if display_live; then note "PASS tablet panel is live (a drag moved the frame)"; else note "FAIL tablet panel is not updating: refusing to judge stale pixels"; fail=1; fi
echo "[13] harbor residents: talk by touch, lines advance, journal lists them, save keeps them"
wake
devargs "--npc 0 --hour 12.0"
adb -s "$S" exec-out screencap -p > build/tab_npc_base.png
adb -s "$S" logcat -d -s godot:V > "$L.7" 2>/dev/null
grep -qE "NPCS built=(5|10|14)" "$L.7" && note "PASS residents placed ($(grep -o 'NPCS built=[0-9]*' "$L.7" | tail -1))" || { note "FAIL residents not placed"; fail=1; }
grep -q 'NPC near res_' "$L.7" && note "PASS resident detected in earshot ($(grep -o 'NPC near res_[a-z]* dist=[0-9.]*' "$L.7" | tail -1))" || { note "FAIL no resident nearby to talk to"; fail=1; }
# The engine reports where the button actually landed after the HUD stretch, in window
# pixels. Deriving it from `wm size` was tried first and missed: the base HUD space is
# 1280x720 stretched with aspect=expand, and wm size reports the portrait panel.
SZ=$(adb -s "$S" shell wm size | tail -1 | grep -oE '[0-9]+x[0-9]+' | tail -1)
SW=${SZ%x*}; SH=${SZ#*x}
if [ "$SH" -gt "$SW" ]; then T=$SW; SW=$SH; SH=$T; fi
TP=$(grep -o 'TALKPOINT [0-9]* [0-9]*' "$L.7" | tail -1)
TX=$(echo "$TP" | awk '{print $2}'); TY=$(echo "$TP" | awk '{print $3}')
if [ -z "${TX:-}" ]; then note "FAIL engine never reported the TALK button position"; fail=1; TX=0; TY=0; fi
[ "$TX" -gt 0 ] && [ "$TX" -lt "$SW" ] && [ "$TY" -gt 0 ] && [ "$TY" -lt "$SH" ] && note "PASS talk point inside the panel ($TX,$TY of $SW x $SH)" || { note "FAIL talk point outside the panel ($TX,$TY of $SW x $SH)"; fail=1; }
adb -s "$S" shell input tap $TX $TY; sleep 2
adb -s "$S" logcat -d -s godot:V > "$L.8" 2>/dev/null
grep -q 'NPC open res_' "$L.8" && note "PASS tap opened a conversation" || { note "FAIL tap at $TX,$TY did not open dialogue"; fail=1; }
adb -s "$S" exec-out screencap -p > build/tab_npc_open.png
# Sample the band the dialogue panel occupies (upper middle) and require a large change, so
# a tap that only woke a button cannot count as the panel having drawn.
PANEL=$(magick build/tab_npc_base.png -crop "$((SW*60/100))x$((SH*35/100))+$((SW*18/100))+$((SH*5/100))" +repage /tmp/panel_a.png; magick build/tab_npc_open.png -crop "$((SW*60/100))x$((SH*35/100))+$((SW*18/100))+$((SH*5/100))" +repage /tmp/panel_b.png; magick compare -metric AE -fuzz 8% /tmp/panel_a.png /tmp/panel_b.png null: 2>&1 | awk '{printf "%d\n", $1+0} END{if (NR==0) printf "0\n"}')
[ "${PANEL:-0}" -gt 40000 ] && note "PASS dialogue panel drew over the world (${PANEL} px changed)" || { note "FAIL dialogue panel not visible (${PANEL:-0} px changed)"; fail=1; }
magick build/tab_npc_open.png -quality 88 docs/tablet-npc-dialogue.jpg
NPCN=$(grep -o 'NPCS built=[0-9]*' "$L.7" | tail -1 | cut -d= -f2); NPCN=${NPCN:-5}
# One tap opens the conversation on line 1. The first story step of an arc can run to five
# lines, so tap until the engine says the meeting landed instead of assuming a line count.
MET1=""
for i in 1 2 3 4 5 6 7; do
  adb -s "$S" shell input tap $TX $TY; sleep 1.3
  adb -s "$S" logcat -d -s godot:V > "$L.9" 2>/dev/null
  MET1=$(grep -o "NPC met res_[a-z]* total=1/[0-9]*" "$L.9" | tail -1)
  [ -n "$MET1" ] && break
done
[ -n "$MET1" ] && note "PASS the conversation finished and met the resident ($MET1)" || { note "FAIL conversation never completed ($(grep -o 'NPC line res_[a-z]* [0-9]*/[0-9]*' "$L.9" | tail -1))"; fail=1; }
# The journal only builds its list when it is opened, so open it with the same touch a
# player would use, then read both the engine's count and the frame it drew.
JP=$(grep -o 'UPOINT journal=[0-9]*,[0-9]*' "$L.7" | tail -1 | grep -oE '[0-9]+,[0-9]+' | tail -1)
JX=${JP%,*}; JY=${JP#*,}
[ -n "${JX:-}" ] && note "PASS journal button reported by the engine at $JX,$JY" || { note "FAIL engine never reported the JOURNAL button"; fail=1; JX=0; JY=0; }
adb -s "$S" shell input tap $JX $JY; sleep 2
adb -s "$S" exec-out screencap -p > build/tab_npc_journal.png
adb -s "$S" logcat -d -s godot:V > "$L.9b" 2>/dev/null
grep -qE "JOURNAL residents listed=$NPCN met=[1-9]" "$L.9b" && note "PASS journal lists the resident you met ($(grep -o 'JOURNAL residents listed=[0-9]* met=[0-9]*' "$L.9b" | tail -1))" || { note "FAIL journal did not list the meeting ($(grep -o 'JOURNAL residents listed=[0-9]* met=[0-9]*' "$L.9b" | tail -1))"; fail=1; }
# All five, plus the journal open on screen, then a clean relaunch to prove the save kept it.
devargs "--npc 0 --meetall --journal --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.10" 2>/dev/null
# Count *conversations*, not "met" lines: the resident you already met by hand above reopens
# and advances but is not met a second time, so a met-line count of 4 was correct behaviour
# and a wrong gate. Five distinct conversations plus a final met=5 is the real requirement.
OPENED=$(grep -o 'NPC open res_[a-z]*' "$L.10" | sort -u | wc -l | tr -d ' ')
[ "$OPENED" -eq "$NPCN" ] && note "PASS all $NPCN residents have working dialogue ($OPENED distinct conversations)" || { note "FAIL only $OPENED of $NPCN residents opened a conversation"; fail=1; }
grep -q "NPC met res_[a-z]* total=$NPCN/$NPCN" "$L.10" && note "PASS met count reached $NPCN of $NPCN" || { note "FAIL met count never reached $NPCN/$NPCN"; fail=1; }
grep -q "JOURNAL residents listed=$NPCN met=$NPCN" "$L.10" && note "PASS journal shows $NPCN of $NPCN met" || { note "FAIL journal count wrong"; fail=1; }
JR=$(magick compare -metric AE -fuzz 8% -crop "$((SW*40/100))x$((SH*70/100))+$((SW*30/100))+$((SH*10/100))" +repage build/tab_npc_journal.png build/tab_npc_open.png null: 2>&1 | awk '{printf "%d\n", $1+0} END{if (NR==0) printf "0\n"}')
[ "${JR:-0}" -gt 40000 ] && note "PASS journal panel is on screen with the resident list (${JR} px differ)" || { note "FAIL journal not visible (${JR:-0} px)"; fail=1; }
magick build/tab_npc_journal.png -quality 88 docs/tablet-npc-journal.jpg
adb -s "$S" shell input tap $JX $JY; sleep 1
devargs ""
adb -s "$S" logcat -d -s godot:V > "$L.11" 2>/dev/null
grep -q "WORLD READY .*met=$NPCN" "$L.11" && note "PASS residents survive a relaunch (save has met=$NPCN)" || { note "FAIL met count not restored ($(grep -o 'WORLD READY [a-z=0-9 /]*' "$L.11" | tail -1))"; fail=1; }

echo "[13b] two-pointer Talk (M5): the walk stick held on pointer 0 while TALK is tapped on pointer 1"
# The gap the Phase-3 injector could not close (POLISH-REPORT row-1 close): TALK only exists
# near a resident, and the injector could not stage one. --twotalk does, on the shipped
# routing, and its verdict is the conversation itself: opened, then a line advanced.
devargs "--twotalk --fresh --lane twtt --hour 12.0 --touchlog"
adb -s "$S" logcat -d -s godot:V > "$L.11b" 2>/dev/null
grep -q "AB twotalk=1" "$L.11b" && note "PASS two-pointer mode armed" || { note "FAIL two-pointer mode not armed"; fail=1; }
TTW=$(grep -o "TOUCHLOG walk ui_move=[0-9.]*" "$L.11b" | tail -1 | cut -d= -f2)
[ -n "$TTW" ] && note "PASS the stick pointer walked on its own finger (ui_move=$TTW)" || { note "FAIL stick pointer never walked"; fail=1; }
grep -q "TWOTALK open=1" "$L.11b" && note "PASS second finger opened a conversation under the held stick ($(grep -o 'TWOTALK open=1 target=[a-z_]*' "$L.11b" | tail -1))" || { note "FAIL second-finger tap never opened a conversation"; fail=1; }
grep -q "TWOTALK advance=1" "$L.11b" && note "PASS the conversation advanced on a second tap past the 300 ms guard ($(grep -o 'TWOTALK advance=1 line=[0-9]*/[0-9]*' "$L.11b" | tail -1))" || { note "FAIL conversation did not advance"; fail=1; }
grep -q "TWOTALK done pass=1" "$L.11b" && note "PASS two-pointer Talk verdict line present" || { note "FAIL two-pointer Talk: $(grep -o 'TWOTALK done.*' "$L.11b" | tail -1 || echo no-verdict-line)"; fail=1; }
# 48 dp floor on the one contextual button (the thumb cluster was measured in the polish hud
# pass; panel is 340 dpi, 2.125 px/dp, so the floor is 102 panel px on both axes).
TPS=$(grep -o "TALKPOINT [0-9]* [0-9]* scale=[0-9.]* size=[0-9]*x[0-9]*" "$L.11b" | tail -1)
TW=$(echo "$TPS" | grep -o 'size=[0-9]*' | cut -d= -f2); TH=$(echo "$TPS" | grep -oE 'x[0-9]+$' | tr -d x)
[ "${TW:-0}" -ge 102 ] && [ "${TH:-0}" -ge 102 ] && note "PASS TALK pill clears 48 dp (${TW}x${TH} px = $(awk -v w="${TW:-0}" -v h="${TH:-0}" 'BEGIN{printf "%.1f x %.1f dp", w/2.125, h/2.125}'))" || { note "FAIL TALK pill under 48 dp (${TW:-none}x${TH:-?} px)"; fail=1; }

echo "[14] settings: text, joystick size and handedness, reduced motion, 30 fps, camera look speed and invert Y, vibration, run mode, captions, map marks; and they persist"
wake
devargs "--hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.12" 2>/dev/null
S0=$(grep 'SETTINGS loaded' "$L.12" | tail -1)
[ -n "$S0" ] && note "PASS settings read at boot ($S0)" || { note "FAIL no SETTINGS line at boot"; fail=1; }
SET_PT=$(grep 'UPOINT ' "$L.12" | tail -1 | grep -o 'settings=[0-9]*,[0-9]*' | tail -1 | cut -d= -f2)
SPX=${SET_PT%,*}; SPY=${SET_PT#*,}
[ -n "${SPX:-}" ] && note "PASS SETTINGS button reported at $SPX,$SPY" || { note "FAIL engine never reported the SETTINGS button"; fail=1; SPX=0; SPY=0; }
adb -s "$S" exec-out screencap -p > build/tab_set_base.png
adb -s "$S" shell input tap $SPX $SPY; sleep 2
adb -s "$S" logcat -d -s godot:V > "$L.13" 2>/dev/null
SPOTS=$(grep -c 'SPOT ' "$L.13" 2>/dev/null || echo 0)
adb -s "$S" exec-out screencap -p > build/tab_settings.png
# Same launch, same clock, one tap apart: anything that differs here is the panel itself.
SP=$(magick compare -metric AE -fuzz 8% -crop "$((SW*70/100))x$((SH*70/100))+$((SW*15/100))+$((SH*10/100))" +repage build/tab_set_base.png build/tab_settings.png null: 2>&1 | awk '{printf "%d\n", $1+0} END{if (NR==0) printf "0\n"}')
[ "${SP:-0}" -gt 40000 ] && note "PASS settings panel is on screen ($SP px differ, $SPOTS row buttons reported)" || { note "FAIL settings panel not visible ($SP px differ)"; fail=1; }
magick build/tab_settings.png -quality 88 docs/tablet-settings.jpg
# Tap one choice on every visible row. Each tap prints a SETTING line, so the panel is
# proven to reach the state machine, not just to draw. M8: the sheet scrolls now, so the
# rows from "camera look speed" down are clipped at open, so they are scrolled into view and
# tapped at their re-reported spots instead of at stale open-time coordinates.
for row in text2 joy2 right_hand1 reduced_motion1 fps301; do
  PT=$(grep -o "SPOT $row=[0-9]*,[0-9]*" "$L.13" | tail -1 | grep -oE '[0-9]+,[0-9]+$')
  if [ -z "$PT" ]; then note "FAIL no reported position for row $row"; fail=1; continue; fi
  adb -s "$S" shell input tap ${PT%,*} ${PT#*,}; sleep 1.2
done
adb -s "$S" logcat -d -s godot:V > "$L.14" 2>/dev/null
for want in "set text" "set joy" "set right_hand" "set reduced_motion" "set fps30"; do
  grep -q "SETTINGS $want" "$L.14" && note "PASS tap applied $want" || { note "FAIL tap did not apply $want"; fail=1; }
done
# M8: the sheet is a ScrollContainer now (twelve rows) and five rows fit, so everything from
# "camera look speed" down is clipped at open. The engine reports only rows a finger can
# reach, so each tail row is scrolled into view in small steps and tapped as soon as it is
# reported, rather than assuming five clipped rows can be visible at once. The logcat file is
# cumulative (so the SETTINGS lines below are all kept); each step greps only its own slice.
: > "$L.14b"
adb -s "$S" logcat -c
for row in cam_sens2 invert_y1 run_mode1 captions1 markers1; do
  PT=""
  for attempt in 1 2 3 4 5 6 7 8; do
    adb -s "$S" shell input swipe 700 950 700 800 400 >/dev/null; sleep 1.2
    adb -s "$S" logcat -d -t 400 -s godot:V > "$L.14b.step" 2>/dev/null
    cat "$L.14b.step" >> "$L.14b"
    PT=$(grep -o "SPOTB $row=[0-9]*,[0-9]*" "$L.14b.step" | tail -1 | grep -oE '[0-9]+,[0-9]+$')
    [ -n "$PT" ] && break
  done
  if [ -z "$PT" ]; then note "FAIL row $row never scrolled into reach"; fail=1; continue; fi
  adb -s "$S" shell input tap ${PT%,*} ${PT#*,}; sleep 1.2
done
SB=$(grep -c 'SPOTB ' "$L.14b" || true)
[ "$SB" -ge 8 ] && note "PASS the settings sheet scrolled and re-reported ${SB} row positions (SPOTB)" || { note "FAIL settings scroll never re-reported positions (SPOTB=$SB)"; fail=1; }
adb -s "$S" logcat -d -s godot:V > "$L.14c" 2>/dev/null
cat "$L.14b" >> "$L.14c"
for want in "set cam_sens" "set invert_y" "set run_mode" "set captions" "set markers"; do
  grep -q "SETTINGS $want" "$L.14c" && note "PASS tap applied $want" || { note "FAIL tap did not apply $want"; fail=1; }
done
SM=$(grep 'SETTINGS set fps30' "$L.14" | tail -1)
echo "$SM" | grep -q 'fps=30' && note "PASS 30 fps mode engaged ($SM)" || { note "FAIL frame rate setting did not change Engine.max_fps ($SM)"; fail=1; }
adb -s "$S" exec-out screencap -p > build/tab_settings_set.png
CH=$(magick compare -metric AE -fuzz 8% -crop "$((SW*70/100))x$((SH*40/100))+$((SW*15/100))+$((SH*10/100))" +repage build/tab_settings.png build/tab_settings_set.png null: 2>&1 | awk '{printf "%d\n", $1+0} END{if (NR==0) printf "0\n"}')
[ "${CH:-0}" -gt 4000 ] && note "PASS the chosen row visibly changed state ($CH px differ)" || { note "FAIL chosen settings not reflected on screen ($CH px)"; fail=1; }
# The panel covers the thumb cluster, so it closes through its own CLOSE button.
CL=$(grep 'SPOT close=' "$L.14" | tail -1 | grep -o '[0-9]*,[0-9]*$')
if [ -z "$CL" ]; then CL=$(grep 'SPOT close=' "$L.13" | tail -1 | grep -o '[0-9]*,[0-9]*$'); fi
if [ -n "$CL" ]; then adb -s "$S" shell input tap ${CL%,*} ${CL#*,}; sleep 1.5; note "PASS settings panel closed by touch"; else note "FAIL CLOSE position never reported"; fail=1; fi
# Handedness has to be behaviour, not a label: the joystick must live on the right now, and the
# other half must stop moving the player. Both halves are proven, not just the new one.
adb -s "$S" logcat -d -s godot:V > "$L.14" 2>/dev/null
P0=$(grep -o 'pos=[-0-9]*,[-0-9]*,[-0-9]*' "$L.14" | tail -1)
adb -s "$S" shell input swipe 2400 1450 2750 1350 4000 >/dev/null; sleep 4
adb -s "$S" logcat -d -s godot:V > "$L.15" 2>/dev/null
P1=$(grep -o 'pos=[-0-9]*,[-0-9]*,[-0-9]*' "$L.15" | tail -1)
if [ -n "$P1" ] && [ "$P0" != "$P1" ]; then
  note "PASS right-thumb mode moves the player from the right side ($P0 -> $P1)"
else
  note "FAIL right-side swipe did not move the player ($P0 -> ${P1:-no pos line})"
  fail=1
fi
# The negative test has to start from where the player actually stands after the first swipe,
# not from where they stood before it, or a correct build fails.
adb -s "$S" logcat -d -s godot:V > "$L.15b" 2>/dev/null
PB=$(grep -o 'pos=[-0-9]*,[-0-9]*,[-0-9]*' "$L.15b" | tail -1)
X0=$(echo "$PB" | cut -d= -f2 | cut -d, -f1); Z0=$(echo "$PB" | cut -d= -f2 | cut -d, -f3)
adb -s "$S" shell input swipe 550 1450 200 1350 4000 >/dev/null; sleep 4
adb -s "$S" logcat -d -s godot:V > "$L.15c" 2>/dev/null
P2=$(grep -o 'pos=[-0-9]*,[-0-9]*,[-0-9]*' "$L.15c" | tail -1)
X2=$(echo "$P2" | cut -d= -f2 | cut -d, -f1); Z2=$(echo "$P2" | cut -d= -f2 | cut -d, -f3)
[ "$X0" = "$X2" ] && [ "$Z0" = "$Z2" ] && note "PASS left half no longer moves the player ($PB -> $P2)" || { note "FAIL left half still drives movement ($PB -> $P2)"; fail=1; } || { note "FAIL right-side swipe did not move the player ($P0 -> $P1)"; fail=1; }
# And it must survive a relaunch with no dev args at all.
devargs ""
adb -s "$S" logcat -d -s godot:V > "$L.16" 2>/dev/null
S2=$(grep 'SETTINGS loaded' "$L.16" | tail -1)
echo "$S2" | grep -q 'text=1.18' && echo "$S2" | grep -q 'joy=1.20' && echo "$S2" | grep -q 'right_hand=true' && echo "$S2" | grep -q 'motion=true' && echo "$S2" | grep -q 'fps=30' && echo "$S2" | grep -q 'cam_sens=1.50' && echo "$S2" | grep -q 'invert_y=true' && echo "$S2" | grep -q 'run_mode=toggle' && echo "$S2" | grep -q 'captions=true' && echo "$S2" | grep -q 'markers=shapes' && note "PASS all ten probed settings persist across relaunch ($S2)" || { note "FAIL settings did not persist ($S2)"; fail=1; }

# Put the tablet back the way a player would find it, and prove the reset works too.
devargs "--settingsreset"
adb -s "$S" logcat -d -s godot:V > "$L.17" 2>/dev/null
RS=$(grep 'SETTINGS reset' "$L.17" | tail -1)
echo "$RS" | grep -q 'text=1.00' && echo "$RS" | grep -q 'fps=60' && echo "$RS" | grep -q 'cam_sens=1.00' && echo "$RS" | grep -q 'invert_y=false' && echo "$RS" | grep -q 'run_mode=hold' && echo "$RS" | grep -q 'captions=false' && echo "$RS" | grep -q 'markers=classic' && note "PASS settings reset to defaults ($RS)" || { note "FAIL reset did not restore defaults ($RS)"; fail=1; }

echo "[15] second region: Greydown Moor is walkable, discoverable, journaled and mapped"
wake
devargs "--atmoor --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.18" 2>/dev/null
RC=$(grep 'REGIONS ' "$L.18" | tail -1)
grep -qE 'REGIONS isle=2[0-9] moor=2[0-9] hollow=2[0-9] lake=[2-9][0-9] peak=[2-9][0-9]' "$L.18" && note "PASS all five regions carry their content ($RC)" || { note "FAIL region counts at boot ($RC)"; fail=1; }
MOORBUILD=$(grep 'MOOR landmarks=' "$L.18" | tail -1)
grep -q 'MOOR landmarks=' "$L.18" && note "PASS the moor's landmarks are in the scene ($MOORBUILD)" || { note "FAIL moor landmarks never built ($MOORBUILD)"; fail=1; }
RGN=$(grep 'REGION here=moor' "$L.18" | tail -1)
[ -n "$RGN" ] && note "PASS the game knows the player is standing on the moor ($RGN)" || { note "FAIL entering the moor was never detected; the teleport may have found no ground"; fail=1; }
# Baseline must come from before the teleport, or the discovery you are trying to prove has
# already been counted and the delta is zero. WORLD READY is printed at boot, before the dev
# teleport is applied, so it is the honest "before" number.
F0=$(grep -o 'WORLD READY found=[0-9]*' "$L.18" | head -1 | cut -d= -f2)
grep -qE 'REGION here=moor.*found=0/[0-9]+' "$L.18" && note "PASS the moor had nothing recorded before this walk ($RGN)" || { note "FAIL the moor already had discoveries when the region was entered, so the walk proves nothing ($RGN)"; fail=1; }
sleep 6
adb -s "$S" logcat -d -s godot:V > "$L.19" 2>/dev/null
F1=$(grep -o 'found=[0-9]*' "$L.19" | tail -1 | cut -d= -f2)
if [ -z "$F0" ]; then note "FAIL no boot discovery baseline in the log; cannot prove a moor find landed"; fail=1
elif [ "${F1:-0}" -gt "$F0" ]; then note "PASS a moor discovery actually landed ($F0 -> $F1 found)"
else note "FAIL nothing was discovered on the moor ($F0 -> $F1 found)"; fail=1; fi
adb -s "$S" exec-out screencap -p > build/tab_moor.png
MO=$(magick compare -metric AE -fuzz 8% build/tab_set_base.png build/tab_moor.png null: 2>&1 | awk '{printf "%d\n", $1+0} END{if (NR==0) printf "0\n"}')
[ "${MO:-0}" -gt 200000 ] && note "PASS the moor looks like somewhere else ($MO px differ from the harbour at the same hour)" || { note "FAIL the moor frame is indistinguishable from the harbour ($MO px)"; fail=1; }
magick build/tab_moor.png -quality 88 docs/tablet-moor.jpg
JP=$(grep 'UPOINT ' "$L.19" | tail -1 | grep -o 'journal=[0-9]*,[0-9]*' | cut -d= -f2)
if [ -n "$JP" ]; then
  adb -s "$S" shell input tap ${JP%,*} ${JP#*,}; sleep 2
  adb -s "$S" logcat -d -s godot:V > "$L.20" 2>/dev/null
  JREP=$(grep 'JOURNAL regions' "$L.20" | tail -1)
  echo "$JREP" | grep -q 'moor=[1-9]' && note "PASS the Field Journal lists the moor and its progress ($JREP)" || { note "FAIL journal does not show moor progress ($JREP)"; fail=1; }
  adb -s "$S" exec-out screencap -p > build/tab_moor_journal.png
  magick build/tab_moor_journal.png -quality 88 docs/tablet-moor-journal.jpg
else
  note "FAIL engine never reported the JOURNAL button for the moor check"; fail=1
fi
# Journal first, from the clean HUD. M10b: the atlas disc left the thumb cluster, so the
# atlas leg goes journal -> ATLAS row; the row's real coordinates come from the engine's own
# ATLASPOINT line, printed when the journal opens.
devargs "--atmoor --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.20b" 2>/dev/null
JP2=$(grep 'UPOINT ' "$L.20b" | tail -1 | grep -o 'journal=[0-9]*,[0-9]*' | cut -d= -f2)
AP=""
if [ -n "$JP2" ]; then
  adb -s "$S" shell input tap ${JP2%,*} ${JP2#*,}; sleep 2
  adb -s "$S" logcat -d -s godot:V > "$L.20c" 2>/dev/null
  AP=$(grep 'ATLASPOINT ' "$L.20c" | tail -1 | grep -o 'journal_atlas=[0-9]*,[0-9]*' | cut -d= -f2)
fi
if [ -n "$AP" ]; then
  adb -s "$S" shell input tap ${AP%,*} ${AP#*,}; sleep 2
  adb -s "$S" logcat -d -s godot:V > "$L.21" 2>/dev/null
  # Exactly this slice and no others: reading the later hollow slices as well let another region's
  # atlas footer satisfy the moor's check, which is how this line failed once already.
  AFOOT=$(grep 'ATLAS footer=' "$L.21" | tail -1)
  echo "$AFOOT" | grep -q 'Greydown Moor' && note "PASS the atlas names the region you are in and how much you know ($AFOOT)" || { note "FAIL atlas footer never named the moor ($AFOOT)"; fail=1; }
  echo "$AFOOT" | grep -q 'wet, wooded bowl' && { note "FAIL atlas footer quotes the hollow's blurb on the moor ($AFOOT)"; fail=1; } || note "PASS the moor footer carries the moor's own description"
else
  note "FAIL engine never reported the ATLAS button for the moor check"; fail=1
fi
devargs ""

echo "[16] third region: Wren Hollow is walkable, discoverable, journaled and mapped"
wake
devargs "--athollow --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.22" 2>/dev/null
RC3=$(grep 'REGIONS ' "$L.22" | tail -1)
grep -qE 'REGIONS isle=2[0-9] moor=2[0-9] hollow=2[0-9] lake=[2-9][0-9] peak=[2-9][0-9]' "$L.22" && note "PASS all five regions carry their content ($RC3)" || { note "FAIL region counts at boot are below the floors ($RC3)"; fail=1; }
HLAND=$(grep 'HOLLOW landmarks=' "$L.22" | tail -1)
grep -q 'HOLLOW landmarks=' "$L.22" && note "PASS the hollow's landmarks are in the scene ($HLAND)" || { note "FAIL hollow landmarks never built ($HLAND)"; fail=1; }
RGN3=$(grep 'REGION here=hollow' "$L.22" | tail -1)
[ -n "$RGN3" ] && note "PASS the game knows the player is standing in the hollow ($RGN3)" || { note "FAIL entering the hollow was never detected; the teleport may have landed off the map ($RGN3)"; fail=1; }
G3=$(grep -o 'WORLD READY found=[0-9]*' "$L.22" | head -1 | cut -d= -f2)
grep -qE 'REGION here=hollow.*found=0/[0-9]+' "$L.22" && note "PASS the hollow had nothing recorded before this walk ($RGN3)" || { note "FAIL the hollow was already partly recorded, so the walk proves nothing ($RGN3)"; fail=1; }
sleep 6
adb -s "$S" logcat -d -s godot:V > "$L.23" 2>/dev/null
H1=$(grep -o 'found=[0-9]*' "$L.23" | tail -1 | cut -d= -f2)
if [ -z "$G3" ]; then note "FAIL no boot discovery baseline in the hollow log"; fail=1
elif [ "${H1:-0}" -gt "$G3" ]; then note "PASS a hollow discovery actually landed ($G3 -> $H1 found)"
else note "FAIL nothing was discovered in the hollow ($G3 -> $H1 found)"; fail=1; fi
adb -s "$S" exec-out screencap -p > build/tab_hollow.png
for BASE in build/tab_set_base.png build/tab_moor.png; do
  HD=$(magick compare -metric AE -fuzz 8% "$BASE" build/tab_hollow.png null: 2>&1 | awk '{printf "%d\n", $1+0} END{if (NR==0) printf "0\n"}')
  [ "${HD:-0}" -gt 200000 ] && note "PASS the hollow looks like somewhere else ($HD px differ from $(basename "$BASE"))" || { note "FAIL the hollow frame is nearly identical to $BASE (${HD:-0} px); that is not a distinct region"; fail=1; }
done
magick build/tab_hollow.png -quality 88 docs/tablet-hollow.jpg
# Journal first, from the clean HUD, then a second relaunch for the atlas: an open panel swallows
# the next tap, and the first version of this check tapped atlas before journal and failed on it.
devargs "--athollow --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.24" 2>/dev/null
JP3=$(grep 'UPOINT ' "$L.24" | tail -1 | grep -o 'journal=[0-9]*,[0-9]*' | cut -d= -f2)
if [ -n "$JP3" ]; then
  adb -s "$S" shell input tap ${JP3%,*} ${JP3#*,}; sleep 2
  adb -s "$S" logcat -d -s godot:V > "$L.26" 2>/dev/null
  J3=$(grep 'JOURNAL regions' "$L.26" | tail -1)
  echo "$J3" | grep -q 'hollow=[1-9]' && note "PASS the Field Journal lists the hollow and its progress ($J3)" || { note "FAIL journal does not show a recorded hollow discovery ($J3)"; fail=1; }
  adb -s "$S" exec-out screencap -p > build/tab_hollow_journal.png
  magick build/tab_hollow_journal.png -quality 88 docs/tablet-hollow-journal.jpg
else
  note "FAIL engine never reported the JOURNAL button for the hollow check"; fail=1
fi
# A second relaunch: the journal panel would otherwise eat the next taps, and (M10b) the
# atlas now opens from the journal's own ATLAS row, reported as ATLASPOINT when it opens.
devargs "--athollow --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.27" 2>/dev/null
JP4=$(grep 'UPOINT ' "$L.27" | tail -1 | grep -o 'journal=[0-9]*,[0-9]*' | cut -d= -f2)
AP3=""
if [ -n "$JP4" ]; then
  adb -s "$S" shell input tap ${JP4%,*} ${JP4#*,}; sleep 2
  adb -s "$S" logcat -d -s godot:V > "$L.27b" 2>/dev/null
  AP3=$(grep 'ATLASPOINT ' "$L.27b" | tail -1 | grep -o 'journal_atlas=[0-9]*,[0-9]*' | cut -d= -f2)
fi
if [ -n "$AP3" ]; then
  adb -s "$S" shell input tap ${AP3%,*} ${AP3#*,}; sleep 2
  adb -s "$S" logcat -d -s godot:V > "$L.28" 2>/dev/null
  AF3=$(grep 'ATLAS footer=' "$L.28" | tail -1)
  echo "$AF3" | grep -q 'Wren Hollow' && note "PASS the atlas names the hollow you are standing in ($AF3)" || { note "FAIL atlas footer does not name Wren Hollow while standing in it ($AF3)"; fail=1; }
  # The blurb has to belong to the region being named: a lookup by array position once handed
  # Wren Hollow the moor's description, and the footer printed it straight onto the screen.
  echo "$AF3" | grep -q 'Heather upland' && { note "FAIL atlas footer quotes another region's blurb in the hollow ($AF3)"; fail=1; } || note "PASS the hollow footer carries the hollow's own description"
else
  note "FAIL engine never reported the ATLAS button for the hollow check"; fail=1
fi
devargs ""

echo "[16c] M10b thumb cluster: four discs, each proven by a real touch"
# M10b acceptance: the shipped cluster is exactly four buttons (journal, settings, pause,
# ascend) and every one of them answers to a real adb tap, the channel the thumb uses.
# One fresh disposable lane does all four legs in a row; sweep_litter removes the lane
# save at the end. --touchlog arms the jump print, --hudredraw arms the REDRAW counter,
# whose pad/map/stam zeroes here double as the standing-still redraw proof.
wake
devargs "--fresh --lane m10btn --hour 12.0 --touchlog --hudredraw"
adb -s "$S" logcat -d -s godot:V > "$L.39" 2>/dev/null
grep -q 'SAVE lane=m10btn' "$L.39" && note "PASS [16c] disposable lane m10btn active" || { note "FAIL [16c] SAVE lane line absent"; fail=1; }
grep -q 'AB hudredraw=1' "$L.39" && note "PASS [16c] REDRAW counter armed" || { note "FAIL [16c] --hudredraw never reached the HUD"; fail=1; }
UP39=$(grep 'UPOINT ' "$L.39" | tail -1)
JPC=$(echo "$UP39" | grep -o 'journal=[0-9]*,[0-9]*' | cut -d= -f2)
SETPT=$(echo "$UP39" | grep -o 'settings=[0-9]*,[0-9]*' | cut -d= -f2)
PAUPT=$(echo "$UP39" | grep -o 'pause=[0-9]*,[0-9]*' | cut -d= -f2)
JMPT=$(echo "$UP39" | grep -o 'jump=[0-9]*,[0-9]*' | cut -d= -f2)
ATW=$(echo "$UP39" | grep -o 'atlas=-1,-1' || true)
[ -n "$JPC" ] && [ -n "$SETPT" ] && [ -n "$PAUPT" ] && [ -n "$JMPT" ] \
	&& note "PASS [16c] engine reported all four discs ($UP39)" \
	|| { note "FAIL [16c] UPOINT missing a disc coordinate ($UP39)"; fail=1; }
[ -n "$ATW" ] && note "PASS [16c] the fifth disc is gone: atlas reports off-cluster (-1,-1)" \
	|| note "note: [16c] atlas=-1 sentinel absent from the UPOINT line"
# Leg 1, ascend: the jump disc fires the action (TOUCHLOG tap jump is _ui_jump_down's own line).
adb -s "$S" shell input tap ${JMPT%,*} ${JMPT#*,}; sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.40" 2>/dev/null
grep -q 'TOUCHLOG tap jump' "$L.40" && note "PASS [16c] ascend disc fired jump on touch" || { note "FAIL [16c] jump disc tap produced no TOUCHLOG line"; fail=1; }
# Leg 2, pause: the disc opens (PPOINT rows); the panel then closes through its own
# RESUME row, the same proven-by-touch route the settings leg uses for its close.
# (The pause panel is modal by design: _panel's full-rect CenterContainer is a
# MOUSE_FILTER_STOP dimmer, exactly like journal and settings, so a thumb tap lands
# on the panel, not on the disc underneath. Closing via a reported row is the real
# touch path a player takes.)
adb -s "$S" shell input tap ${PAUPT%,*} ${PAUPT#*,}; sleep 1.5
adb -s "$S" logcat -d -s godot:V > "$L.41" 2>/dev/null
grep -q 'PPOINT resume=' "$L.41" && note "PASS [16c] pause disc opened the pause rows" || { note "FAIL [16c] pause tap produced no PPOINT rows"; fail=1; }
RP41=$(grep -o 'PPOINT resume=[0-9]*,[0-9]*' "$L.41" | tail -1 | grep -oE '[0-9]+,[0-9]+' | tail -1)
if [ -n "$RP41" ]; then
	adb -s "$S" shell input tap ${RP41%,*} ${RP41#*,}; sleep 1
else
	note "note: [16c] PPOINT resume coordinate absent, close leg cannot tap"
fi
adb -s "$S" logcat -d -s godot:V > "$L.42" 2>/dev/null
grep -q 'PAUSE open=0' "$L.42" && note "PASS [16c] pause RESUME row closed the panel" || { note "FAIL [16c] resume-row tap produced no PAUSE open=0"; fail=1; }
# Leg 3, settings: the panel answers with its SPOT rows; close it via its own reported row
# so the journal leg below taps a clean HUD.
adb -s "$S" shell input tap ${SETPT%,*} ${SETPT#*,}; sleep 2
adb -s "$S" logcat -d -s godot:V > "$L.43" 2>/dev/null
SP43=$(grep -o 'SPOT close=[0-9]*,[0-9]*' "$L.43" | tail -1 | grep -oE '[0-9]+,[0-9]+' | tail -1)
[ -n "$SP43" ] && note "PASS [16c] settings disc opened the sheet (SPOT rows printed)" || { note "FAIL [16c] settings tap produced no SPOT rows"; fail=1; }
if [ -n "$SP43" ]; then
	adb -s "$S" shell input tap ${SP43%,*} ${SP43#*,}; sleep 1
fi
# Leg 4, journal: the book opens and prints its region report.
adb -s "$S" shell input tap ${JPC%,*} ${JPC#*,}; sleep 1.5
adb -s "$S" logcat -d -s godot:V > "$L.44" 2>/dev/null
grep -q 'JOURNAL regions ' "$L.44" && note "PASS [16c] journal disc opened the book" || { note "FAIL [16c] journal tap produced no JOURNAL line"; fail=1; }
# Redraw discipline, same lane, standing still the whole run: pad/map/stam must all read 0
# (frames= only ever counts the engine's own draw loop).
grep -q 'REDRAW pad=0 map=0 stam=0' "$L.44" \
	&& note "PASS [16c] REDRAW flat while still: $(grep 'REDRAW ' "$L.44" | tail -1)" \
	|| { note "FAIL [16c] a HUD canvas item repainted while nothing changed ($(grep 'REDRAW ' "$L.44" | tail -1))"; fail=1; }
adb -s "$S" shell am force-stop "$PKG"
devargs ""

echo "[16d] M9 audio: five buses on the sheet, a real tap moves the mix, bytes persist, runtime proves itself"
# Device half of the M9 acceptance. AUDIO INIT names the five buses at boot; a real
# thumb tap on each of the five bus rows and on MUTE applies it (SETTINGS set +
# AUDIO why=). The values then ride SETTINGS loaded when the SAME lane reboots
# without --fresh, so persistence is proven by bytes. Settings live inside the
# lane file (user://save_%s.json), so this relaunch must name --lane m9gate;
# [14] can boot with no dev args only because it taps on the default player lane.
wake
devargs "--fresh --lane m9gate --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.45" 2>/dev/null
grep -q 'SAVE lane=m9gate' "$L.45" && note "PASS [16d] disposable lane m9gate active" || { note "FAIL [16d] SAVE lane line absent"; fail=1; }
grep -q 'AUDIO INIT buses=5 order=Master,Music,Ambience,SFX,UI' "$L.45" \
	&& note "PASS [16d] all five buses registered at boot" \
	|| { note "FAIL [16d] AUDIO INIT never named five buses ($(grep 'AUDIO INIT' "$L.45" | tail -1))"; fail=1; }
UP45=$(grep 'UPOINT ' "$L.45" | tail -1)
SET45=$(echo "$UP45" | grep -o 'settings=[0-9]*,[0-9]*' | cut -d= -f2)
[ -n "$SET45" ] && note "PASS [16d] SETTINGS disc reported at $SET45" || { note "FAIL [16d] no SETTINGS disc coordinate"; fail=1; SET45=0,0; }
adb -s "$S" shell input tap ${SET45%,*} ${SET45#*,}; sleep 2
adb -s "$S" logcat -d -s godot:V > "$L.46" 2>/dev/null
# The bus rows sit under the twelve M8 rows: scroll in small steps until the engine
# re-reports (SPOTB), then tap the wanted value button of each bus, as [14] does.
# Rows are visited top-down (the swipe only scrolls one way), and coordinates come
# from the newest step file only: an SPOTB from an earlier scroll position is stale.
: > "$L.46b"
for row in vol_master1 muted1 vol_music1 vol_amb3 vol_sfx4 vol_ui3; do
	PT=""
	# Wireless taps land later than USB ones, so the first version ran out of swipes before
	# the bottom rows (the UI bus) came into reach. Longer drags, more attempts, and one
	# deliberate bottom-out before giving up: a missed tap must not read as a missing row.
	# Small, even steps only. Longer drags overran a row between samples and lost three rows
	# where the short step had lost one, so travel per attempt stays at 150 px and the count
	# rises instead.
	for attempt in $(seq 1 18); do
		adb -s "$S" shell input swipe 700 950 700 800 400 >/dev/null; sleep 1.3
		adb -s "$S" logcat -d -t 400 -s godot:V > "$L.46.step" 2>/dev/null
		cat "$L.46.step" >> "$L.46b"
		PT=$(grep -o "SPOTB $row=[0-9]*,[0-9]*" "$L.46.step" | tail -1 | grep -oE '[0-9]+,[0-9]+$')
		if [ -z "$PT" ]; then
			PT=$(grep -o "SPOTB $row=[0-9]*,[0-9]*" "$L.46b" | tail -1 | grep -oE '[0-9]+,[0-9]+$')
		fi
		[ -n "$PT" ] && break
	done
	if [ -z "$PT" ]; then note "FAIL [16d] bus row $row never scrolled into reach"; fail=1; continue; fi
	adb -s "$S" shell input tap ${PT%,*} ${PT#*,}; sleep 1.2
done
adb -s "$S" logcat -d -s godot:V > "$L.46c" 2>/dev/null
for want in "set vol_master" "set vol_music" "set vol_amb" "set vol_ui" "set muted"; do
	grep -q "SETTINGS $want" "$L.46c" && note "PASS [16d] tap applied $want" || { note "FAIL [16d] tap did not apply $want"; fail=1; }
done
AW=$(grep 'AUDIO why=setting' "$L.46c" | tail -1)
echo "$AW" | grep -q 'db_music=-12' && echo "$AW" | grep -q 'mute=1' \
	&& note "PASS [16d] the live mix read-back moved with the taps ($AW)" \
	|| { note "FAIL [16d] AUDIO why= did not reflect the tapped values ($AW)"; fail=1; }
mkdir -p docs/evidence/m9
adb -s "$S" exec-out screencap -p > build/tab_m9_buses.png
magick build/tab_m9_buses.png -quality 88 docs/evidence/m9/settings-bus-rows.jpg
# Close the sheet, reboot the SAME lane with no --fresh: the six keys return by bytes.
CL46=$(grep 'SPOT close=' "$L.46" | tail -1 | grep -o '[0-9]*,[0-9]*$')
if [ -n "$CL46" ]; then adb -s "$S" shell input tap ${CL46%,*} ${CL46#*,}; sleep 1.5; fi
devargs "--lane m9gate"
adb -s "$S" logcat -d -s godot:V > "$L.47" 2>/dev/null
S47=$(grep 'SETTINGS loaded' "$L.47" | tail -1)
echo "$S47" | grep -q 'vol_master=0.25' && echo "$S47" | grep -q 'vol_music=0.25' && echo "$S47" | grep -q 'vol_amb=0.75' && echo "$S47" | grep -q 'vol_sfx=1.00' && echo "$S47" | grep -q 'vol_ui=0.75' && echo "$S47" | grep -q 'muted=true' \
	&& note "PASS [16d] all six audio keys persist across relaunch ($S47)" \
	|| { note "FAIL [16d] audio keys did not persist ($S47)"; fail=1; }
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG rm -f files/save_m9gate.json files/save_m9gate.json.bak" >/dev/null 2>&1
# Runtime: the same director code paths a player drives, armed by --audio-selftest.
# One disposable lane proves the day/dusk/night crossfade lines, duck/restore, the
# four cues, and an audible FOOT per surface (wood walked up the ramp, no teleport).
devargs "--fresh --lane m9rt --hour 12.0 --audio-selftest"
sleep 130
adb -s "$S" logcat -d -s godot:V > "$L.48" 2>/dev/null
grep -q 'AUDSELF begin buses=Master,Music,Ambience,SFX,UI beds=3' "$L.48" \
	&& note "PASS [16d] runtime selftest armed on the tablet" \
	|| { note "FAIL [16d] AUDSELF begin absent (device audio init failed?)"; fail=1; }
for want in 'AUDMUS cur=day' 'AUDMUS cur=dusk' 'AUDMUS cur=night'; do
	grep -q "$want" "$L.48" && note "PASS [16d] crossfade line: $want" || { note "FAIL [16d] missing $want"; fail=1; }
done
grep -q 'AUDIO duck=1 base_db=0.00 duck_db=-6.00' "$L.48" && grep -q 'AUDIO duck=0 duck_db=-6.00 restored_db=0.00' "$L.48" \
	&& note "PASS [16d] dialogue ducked music -6 dB and restored it" \
	|| { note "FAIL [16d] duck/restore lines absent"; fail=1; }
DONE48=$(grep 'AUDSELF done' "$L.48" | tail -1)
echo "$DONE48" | grep -q 'cues=4 missing=none' && echo "$DONE48" | grep -q 'duck=1' \
	&& note "PASS [16d] four cues + duck verdict ($DONE48)" \
	|| { note "FAIL [16d] runtime verdict incomplete ($DONE48)"; fail=1; }
for surf in wood sand water grass rock; do
	grep -q "FOOT kind=$surf plays=1" "$L.48" && note "PASS [16d] footfall audible on $surf" || { note "FAIL [16d] no footfall heard on $surf"; fail=1; }
done
grep -q 'AUDSELF quit' "$L.48" && note "PASS [16d] runtime selftest reached its honest quit" || note "note: [16d] AUDSELF quit not yet in the window"
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG rm -f files/save_m9rt.json files/save_m9rt.json.bak" >/dev/null 2>&1
devargs ""

echo "[17] no script errors anywhere in the captured device logs"
ERRS=$(cat "$L" "$L.2" "$L.3" "$L.4" "$L.5" "$L.6" "$L.7" "$L.8" "$L.9" "$L.9b" "$L.10" "$L.11" "$L.12" "$L.13" "$L.14" "$L.15" "$L.15b" "$L.15c" "$L.16" "$L.17" "$L.18" "$L.19" "$L.20" "$L.20b" "$L.20c" "$L.21" "$L.22" "$L.23" "$L.24" "$L.25" "$L.26" "$L.27" "$L.27b" "$L.28" "$L.39" "$L.40" "$L.41" "$L.42" "$L.43" "$L.44" "$L.45" "$L.46" "$L.46b" "$L.46c" "$L.47" "$L.48" 2>/dev/null | grep -cE 'SCRIPT ERROR|Invalid assignment|Nonexistent function|Attempt to call function .* on a previous instance')
if [ "${ERRS:-1}" -eq 0 ]; then
  note "PASS device logs are free of script errors"
else
  note "FAIL ${ERRS} script-error lines from the build on the tablet"
  cat "$L" "$L.2" "$L.3" "$L.4" "$L.5" "$L.6" "$L.7" "$L.8" "$L.9" "$L.10" "$L.11" "$L.12" "$L.13" "$L.14" "$L.15" "$L.15b" "$L.15c" "$L.16" "$L.17" "$L.18" "$L.19" "$L.20" "$L.20b" "$L.20c" "$L.21" "$L.22" "$L.23" "$L.24" "$L.25" "$L.26" "$L.27" "$L.27b" "$L.28" "$L.39" "$L.40" "$L.41" "$L.42" "$L.43" "$L.44" 2>/dev/null | grep -hoE '(SCRIPT ERROR|Invalid assignment).*' | sort | uniq -c | sort -rn | head -4 | sed 's/^/    /'
  fail=1
fi


echo "[18] save recovery: a truncated lane self-heals from its .bak and real progress returns"
# The device acceptance for docs/SAVE-FORMAT.md: real writes on real Android, a kill, a
# deliberate truncation, and assertions on RESTORED PROGRESS - the found count and position
# that were actually on disk - not the recovery log line alone. A disposable lane, because
# recovery writes files and a broken restore must only damage bytes this check created itself.
wake
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"--fresh --lane rec18 --atmoor --hour 12.0 --skip-title\" > files/dev_args.txt'"
adb -s "$S" logcat -c
adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 26
adb -s "$S" shell am force-stop "$PKG"; sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.29" 2>/dev/null
# The progress that must come back is whatever the game ACTUALLY left on disk: autosave
# debounces, so the last log line is not a trustworthy count. Read the save file itself.
adb -s "$S" exec-out "run-as $PKG cat files/save_rec18.json" > build/rec18-before.json 2>/dev/null
FC=$(python3 -c 'import json;d=json.load(open("build/rec18-before.json"));print(len(d["found"]))' 2>/dev/null)
PX=$(python3 -c 'import json;d=json.load(open("build/rec18-before.json"));print(d["pos"][0])' 2>/dev/null)
PZ=$(python3 -c 'import json;d=json.load(open("build/rec18-before.json"));print(d["pos"][2])' 2>/dev/null)
[ "${FC:-0}" -ge 1 ] && note "PASS the recovery run left real progress on disk (found=$FC at $PX,$PZ)" || { note "FAIL rec18 lane never recorded progress; this check would be vacuous"; fail=1; }
# Plant the known-good backup exactly where the game would leave one, then corrupt ONLY the
# live file, in the same shape a mid-write kill leaves: valid bytes cut off halfway.
TRUNC=$(adb -s "$S" shell "run-as $PKG sh -c 'cp files/save_rec18.json files/save_rec18.json.bak && head -c 40 files/save_rec18.json > files/save_rec18.json.t && mv files/save_rec18.json.t files/save_rec18.json && wc -c < files/save_rec18.json'" 2>/dev/null | tr -d '\r ')
note "live lane truncated to ${TRUNC} bytes; .bak holds the full save"
adb -s "$S" shell "run-as $PKG sh -c 'echo \"--lane rec18 --hour 12.0 --skip-title\" > files/dev_args.txt'"
adb -s "$S" logcat -c
adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep 18
adb -s "$S" logcat -d -s godot:V > "$L.30" 2>/dev/null
grep -q 'SAVE recovered from backup' "$L.30" && note "PASS truncated save logged its recovery" || { note "FAIL no 'SAVE recovered from backup' line after truncation"; fail=1; }
RD2=$(grep 'WORLD READY' "$L.30" | tail -1)
echo "$RD2" | grep -q 'loaded=true' && echo "$RD2" | grep -q "found=$FC" \
	&& note "PASS restored progress matches the saved file's own count ($RD2)" \
	|| { note "FAIL restored progress wrong (want found=$FC loaded=true; got: $RD2)"; fail=1; }
# Position is the second half of "progress": a counter can come from anywhere, coordinates
# can only come from the bytes the save wrote.
RR=$(echo "$RD2" | sed -n 's/.*player=(\([-0-9.]*\), \([-0-9.]*\), \([-0-9.]*\)).*/\1 \3/p')
RX=${RR% *}; RZ=${RR#* }
if awk -v ax="${RX:-9999}" -v az="${RZ:-9999}" -v bx="${PX:-0}" -v bz="${PZ:-0}" 'BEGIN{dx=ax-bx; if(dx<0)dx=-dx; dz=az-bz; if(dz<0)dz=-dz; exit (dx<2.5 && dz<2.5) ? 0 : 1}'; then
	note "PASS restored position is where the save left it ($RX,$RZ within 2.5 m of $PX,$PZ)"
else
	note "FAIL restored position is not the saved one (got ${RX:-?},${RZ:-?} want $PX,$PZ)"; fail=1
fi
# The recovery rewrote the live file from the backup; the proof is byte equality, since the
# game does not write anything else to this lane while standing still.
MDL=$(adb -s "$S" shell "run-as $PKG md5sum files/save_rec18.json" 2>/dev/null | awk '{print $1}' | tr -d '\r')
MDB=$(adb -s "$S" shell "run-as $PKG md5sum files/save_rec18.json.bak" 2>/dev/null | awk '{print $1}' | tr -d '\r')
[ -n "$MDL" ] && [ "$MDL" = "$MDB" ] && note "PASS live file rewritten from backup byte-for-byte (md5 ${MDL:0:8}...)" || { note "FAIL live file not restored from backup (live ${MDL:-none} vs bak ${MDB:-none})"; fail=1; }
E18=$(cat "$L.29" "$L.30" 2>/dev/null | grep -cE 'SCRIPT ERROR|Invalid assignment|Nonexistent function')
[ "${E18:-1}" -eq 0 ] && note "PASS recovery ran without script errors" || { note "FAIL ${E18:-?} script-error lines during the recovery run"; fail=1; }
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG rm -f files/save_rec18.json files/save_rec18.json.bak" >/dev/null 2>&1
adb -s "$S" shell am force-stop "$PKG"; adb -s "$S" shell "run-as $PKG sh -c 'rm -f files/dev_args.txt'" >/dev/null 2>&1
note "dev_args cleared; app left installed and pinned to normal time"

# ---- M7: UI shell (title, pause, credits, haptics) --------------------------------------
# Everything above ran with --skip-title (injected in devargs). This section is the other
# half of the milestone on the tablet: the title itself. In-engine touch injection has only
# ever worked on desktop (M5 lesson), so the walk runs --tt-notouch and every finger tap
# here is `adb input tap` at engine-REPORTED coordinates - the channel the player's thumb
# actually uses. Lane m7gate is created here and swept at the end; player lanes untouched.
mkdir -p docs/evidence/m7
devargs_t ""
adb -s "$S" logcat -d -s godot:V > "$L.31" 2>/dev/null
grep -q 'TITLE boot' "$L.31" && note "PASS [19] normal boot lands on the title" || { note "FAIL [19] no TITLE boot line on a normal launch"; fail=1; }
grep -q 'WORLD READY' "$L.31" && { note "FAIL [19] the world loaded without --skip-title"; fail=1; } || note "PASS [19] world stayed behind the title"
CP31=$(grep -o 'TPOINT .*' "$L.31" | tail -1)
[ -n "$CP31" ] && note "PASS [19] title reported its button spots ($CP31)" || { note "FAIL [19] no TPOINT line"; fail=1; }
adb -s "$S" exec-out screencap -p > build/tab_title.png 2>/dev/null
magick build/tab_title.png -quality 88 docs/evidence/m7/tablet-title.jpg
# [20] Seed the disposable lane, then New must ask first; BACK declines; bytes unmoved.
devargs "--fresh --lane m7gate --savenow"
MD_A=$(adb -s "$S" shell "run-as $PKG md5sum files/save_m7gate.json" 2>/dev/null </dev/null | awk '{print $1}' | tr -d '\r')
[ -n "$MD_A" ] && note "PASS [20] seed save written on lane m7gate" || { note "FAIL [20] seed save missing"; fail=1; }
devargs_t "--lane m7gate --titletest --tt-noloc --tt-notouch"
adb -s "$S" logcat -d -s godot:V > "$L.32" 2>/dev/null
grep -q 'TITLETEST confirm=1' "$L.32" && grep -q 'TITLETEST decline=1' "$L.32" && grep -q 'TITLETEST done' "$L.32" \
	&& note "PASS [20] New over an existing save asked first and BACK declined it" \
	|| { note "FAIL [20] titletest walk incomplete (need confirm=1 decline=1 done)"; fail=1; }
grep -qE 'TITLETEST (kbd_credits|kbd_close|pad_settings|pad_close|confirm)=0' "$L.32" \
	&& { note "FAIL [20] a titletest keyboard/pad assert read 0"; fail=1; } \
	|| note "PASS [20] keyboard and pad navigate the title (every assert 1)"
MD_B=$(adb -s "$S" shell "run-as $PKG md5sum files/save_m7gate.json" 2>/dev/null </dev/null | awk '{print $1}' | tr -d '\r')
[ -n "$MD_A" ] && [ "$MD_A" = "$MD_B" ] \
	&& note "PASS [20] declining New left the save byte-identical (md5 ${MD_A:0:8}...)" \
	|| { note "FAIL [20] decline changed the save bytes (${MD_A:-none} -> ${MD_B:-none})"; fail=1; }
# [21] Touch through the OS at the engine's own coordinates. logcat -c (no force-stop: the
# title from [20] is still up), tap, read the panel prints the game itself emits.
CX=$(echo "$CP31" | sed -n 's/.*credits=\([0-9]*\),\([0-9]*\).*/\1/p'); CY=$(echo "$CP31" | sed -n 's/.*credits=\([0-9]*\),\([0-9]*\).*/\2/p')
[ -n "${CX:-}" ] && [ "$CX" -lt "$SW" ] && [ "$CY" -lt "$SH" ] && note "PASS [21] credits point inside the screen ($CX,$CY of $SW x $SH)" || { note "FAIL [21] credits point outside the screen"; fail=1; }
adb -s "$S" logcat -c
adb -s "$S" shell input tap "$CX" "$CY"; sleep 2
KP=$(adb -s "$S" logcat -d -s godot:V | grep -o 'CREDITSPOINT close=[0-9]*,[0-9]*' | tail -1 | grep -oE '[0-9]+,[0-9]+' | tail -1)
KX=${KP%,*}; KY=${KP#*,}
[ -n "${KX:-}" ] && adb -s "$S" shell input tap "$KX" "$KY"; sleep 2
adb -s "$S" logcat -d -s godot:V > "$L.33" 2>/dev/null
grep -q 'CREDITS open=1' "$L.33" && grep -q 'CREDITS open=0' "$L.33" \
	&& note "PASS [21] a real tap opened the credits and tapped its reported close" \
	|| { note "FAIL [21] adb taps at $CX,$CY / ${KX:-?},${KY:-?} did not open+close the credits"; fail=1; }
# [22] Pause: saves on open, freezes the clock, Quit hands back to the title, and the
# title's CONTINUE lands on the exact position the pause saved.
devargs "--lane m7gate --pauseopen"
adb -s "$S" logcat -d -s godot:V > "$L.34" 2>/dev/null
grep -q 'PAUSE open=1 saved=1' "$L.34" && note "PASS [22] pause saves the moment it opens" || { note "FAIL [22] no PAUSE open=1 saved=1 line"; fail=1; }
adb -s "$S" exec-out screencap -p > build/tab_pause.png 2>/dev/null
magick build/tab_pause.png -quality 88 docs/evidence/m7/tablet-pause.jpg
adb -s "$S" shell am force-stop "$PKG"
devargs "--lane m7gate --demo --pausequit"
adb -s "$S" logcat -d -s godot:V > "$L.35" 2>/dev/null
QP=$(grep -m1 'PAUSE quit saved=1' "$L.35")
QH=$(echo "$QP" | sed -n 's/.*hour=\([0-9.]*\).*/\1/p'); QO=$(grep -m1 'PAUSE open=1' "$L.35" | sed -n 's/.*hour=\([0-9.]*\).*/\1/p')
[ -n "$QH" ] && [ "$QH" = "$QO" ] && note "PASS [22] the world clock froze across the whole pause (hour $QH both sides)" || { note "FAIL [22] clock moved across pause (open $QO -> quit $QH)"; fail=1; }
grep -q 'TITLE boot' "$L.35" && note "PASS [22] quit-to-title reached the title" || { note "FAIL [22] no TITLE boot after PAUSE quit"; fail=1; }
devargs_t "--lane m7gate --ttcontinue"
adb -s "$S" logcat -d -s godot:V > "$L.36" 2>/dev/null
QPPOS=$(echo "$QP" | sed -n 's/.*player=(\([-0-9.]*\), \([-0-9.]*\), \([-0-9.]*\)).*/\1,\2,\3/p')
RDPOS=$(grep -m1 'WORLD READY' "$L.36" | sed -n 's/.*player=(\([-0-9.]*\), \([-0-9.]*\), \([-0-9.]*\)).*/\1,\2,\3/p')
[ -n "$QPPOS" ] && [ "$QPPOS" = "$RDPOS" ] && grep -q 'loaded=true' "$L.36" \
	&& note "PASS [22] CONTINUE resumed the exact quit position ($RDPOS)" \
	|| { note "FAIL [22] resume mismatch (quit $QPPOS vs ready $RDPOS)"; fail=1; }
# [23] Haptics fire on all three events in the 20-40 ms band, and the setting row is real.
grep -q 'VIBRATE ms=2[0-9]\|VIBRATE ms=3[0-9]\|VIBRATE ms=40' "$L.34" && note "PASS [23] pause haptics inside the band" || { note "FAIL [23] no in-band VIBRATE line at pause"; fail=1; }
devargs "--lane m7gate --at 110,91 --talk"
adb -s "$S" logcat -d -s godot:V > "$L.37" 2>/dev/null
grep -q 'VIBRATE ms=30 reason=discover' "$L.37" && grep -q 'VIBRATE ms=25 reason=talk' "$L.37" \
	&& note "PASS [23] haptics fire on discovery and talk, not only pause" \
	|| { note "FAIL [23] discover/talk VIBRATE lines missing"; fail=1; }
# [24] Locale + haptics rows under real taps. The [23] run left the app in the world, so
# relaunch plainly onto the title, take a FRESH TPOINT, then reopen settings via the
# reported settings point and tap Spanish (frame must repaint), toggle the haptics row off
# and on (persist must rewrite the lane save), tap back to English and close.
devargs_t "--lane m7gate"
CP39=$(adb -s "$S" logcat -d -s godot:V | grep -o 'TPOINT .*' | tail -1)
adb -s "$S" logcat -c
SPX=$(echo "$CP39" | sed -n 's/.*settings=\([0-9]*\),\([0-9]*\).*/\1/p'); SPY=$(echo "$CP39" | sed -n 's/.*settings=\([0-9]*\),\([0-9]*\).*/\2/p')
adb -s "$S" shell input tap "$SPX" "$SPY"; sleep 1.5
SP=$(adb -s "$S" logcat -d -s godot:V | grep -o 'SETPOINT .*' | tail -1)
L1=$(echo "$SP" | sed -n 's/.*language1=\([0-9]*\),\([0-9]*\).*/\1/p'); L1Y=$(echo "$SP" | sed -n 's/.*language1=\([0-9]*\),\([0-9]*\).*/\2/p')
L0=$(echo "$SP" | sed -n 's/.*language0=\([0-9]*\),\([0-9]*\).*/\1/p'); L0Y=$(echo "$SP" | sed -n 's/.*language0=\([0-9]*\),\([0-9]*\).*/\2/p')
HX=$(echo "$SP" | sed -n 's/.*haptics0=\([0-9]*\),\([0-9]*\).*/\1/p'); HY=$(echo "$SP" | sed -n 's/.*haptics0=\([0-9]*\),\([0-9]*\).*/\2/p')
H1X=$(echo "$SP" | sed -n 's/.*haptics1=\([0-9]*\),\([0-9]*\).*/\1/p'); H1Y=$(echo "$SP" | sed -n 's/.*haptics1=\([0-9]*\),\([0-9]*\).*/\2/p')
adb -s "$S" shell input tap "$L1" "$L1Y"; sleep 1.5
adb -s "$S" exec-out screencap -p > build/tab_title_es.png 2>/dev/null
magick build/tab_title_es.png -quality 88 docs/evidence/m7/tablet-title-es.jpg
adb -s "$S" shell input tap "$HX" "$HY"; sleep 1
adb -s "$S" shell input tap "$H1X" "$H1Y"; sleep 1
adb -s "$S" shell input tap "$L0" "$L0Y"; sleep 1
CLX=$(echo "$SP" | sed -n 's/.*close=\([0-9]*\),\([0-9]*\).*/\1/p'); CLY=$(echo "$SP" | sed -n 's/.*close=\([0-9]*\),\([0-9]*\).*/\2/p')
adb -s "$S" shell input tap "$CLX" "$CLY"; sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.38" 2>/dev/null
grep -q 'TITLE settings_open=1' "$L.38" && grep -q 'locale=es after language' "$L.38" && grep -q 'locale=en after language' "$L.38" && grep -q 'TITLE settings_open=0' "$L.38" \
	&& note "PASS [24] real taps drove the settings sheet and both locales round-tripped" \
	|| { note "FAIL [24] locale round-trip missing under adb taps"; fail=1; }
grep -q 'SAVE title settings written=true' "$L.38" && note "PASS [24] the haptics row persisted through the atomic title write" || { note "FAIL [24] toggling the haptics row never persisted"; fail=1; }
# Frames the walk photographed from inside the engine (the same pixels the panel drew).
for f in m7_title m7_credits m7_confirm; do
	adb -s "$S" exec-out "run-as $PKG cat files/$f.png" > "build/tab_$f.png" 2>/dev/null
	if magick "build/tab_$f.png" -quality 88 "docs/evidence/m7/tablet-$f.jpg" 2>/dev/null && [ -s "docs/evidence/m7/tablet-$f.jpg" ]; then
		note "PASS [24] in-engine frame archived: docs/evidence/m7/tablet-$f.jpg"
	else
		note "FAIL [24] could not archive in-engine frame $f"; fail=1
	fi
	adb -s "$S" shell "run-as $PKG rm -f files/$f.png" >/dev/null 2>&1
done
adb -s "$S" shell "run-as $PKG rm -f files/save_m7gate.json files/save_m7gate.json.bak" >/dev/null 2>&1

# [25] M11 daily layer: Pell's soup pot, end to end under real taps, lane m11r.
# docs/SLICE-OF-LIFE.md: a fresh day completes (choose -> stir x3 -> ladle), the same
# lane relaunched stays done_today, a wrong pick logs the mistake-reset and the day is
# still doable, and --dayjump to the next day reopens the pot with skip armed. Every
# tap lands on an engine-reported coordinate (RITPROMPT/RITPANEL, the ATLASPOINT
# channel). These legs run after [17], so they scan their own logs for script errors.
echo "[25] M11 soup pot: real-tap ritual walk on lane m11r"
rit_tap() { adb -s "$S" shell input tap ${1%,*} ${1#*,}; sleep 1.3; }
rit_pt() { grep -o "$1=[0-9]*,[0-9]*" "$2" | tail -1 | grep -oE '[0-9]+,[0-9]+' | tail -1; }
devargs "--ritwalk --fresh --lane m11r --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.49" 2>/dev/null
grep -q 'SAVE lane=m11r' "$L.49" && note "PASS [25] disposable lane m11r active" || { note "FAIL [25] engine is not on lane m11r"; fail=1; }
grep -q 'AB ritwalk=1' "$L.49" && note "PASS [25] player staged at the pot, prompt visible" || { note "FAIL [25] --ritwalk never showed the prompt"; fail=1; }
grep -q 'RITUAL harbor_soup state=available day=' "$L.49" && note "PASS [25] boot state available on a fresh day" || { note "FAIL [25] boot state line absent"; fail=1; }
RP=$(rit_pt 'RITPROMPT tend' "$L.49")
[ -n "$RP" ] && note "PASS [25] engine reported the TEND button ($RP)" || { note "FAIL [25] no RITPROMPT line"; fail=1; }
adb -s "$S" logcat -c
rit_tap "$RP"
adb -s "$S" logcat -d -s godot:V > "$L.50" 2>/dev/null
WANT=$(grep -o 'RITUAL open state=available want=[a-z]* skip=0' "$L.50" | tail -1 | sed -n 's/.*want=\([a-z]*\).*/\1/p')
[ -n "$WANT" ] && note "PASS [25] panel open, chalk asks for $WANT (skip unarmed on soup one)" || { note "FAIL [25] open line missing or skip armed too early"; fail=1; }
PB=$(rit_pt "pick_$WANT" "$L.50")
[ -n "$PB" ] && rit_tap "$PB" || { note "FAIL [25] the wanted ingredient button was never reported"; fail=1; }
adb -s "$S" logcat -d -s godot:V > "$L.51" 2>/dev/null
grep -q "RITUAL pick ok=1 want=$WANT got=$WANT" "$L.51" && note "PASS [25] the chalked ingredient was accepted" || { note "FAIL [25] pick of $WANT was not accepted"; fail=1; }
SP=$(rit_pt 'stir' "$L.51")
[ -n "$SP" ] && note "PASS [25] stir step reached under real layout" || { note "FAIL [25] no stir button after a right pick"; fail=1; }
D="$L.51"
for i in 1 2 3; do
	# The stir button re-centres when its label counts up, so every turn is tapped at
	# the coordinate the engine reported for THAT layout (ATLASPOINT lesson).
	SP=$(rit_pt 'stir' "$D")
	[ -n "$SP" ] && rit_tap "$SP" || { note "FAIL [25] stir button lost at turn $i"; fail=1; break; }
	adb -s "$S" logcat -d -s godot:V > "$L.52" 2>/dev/null
	D="$L.52"
done
grep -q 'RITUAL stir n=3' "$L.52" && note "PASS [25] three turns of the ladle counted" || { note "FAIL [25] stir never reached three"; fail=1; }
LP=$(rit_pt 'ladle' "$L.52")
[ -n "$LP" ] && rit_tap "$LP" || { note "FAIL [25] ladle button never reported"; fail=1; }
sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.53" 2>/dev/null
grep -q 'RITUAL done id=harbor_soup day=.* count=1 journal=1' "$L.53" \
	&& note "PASS [25] soup shared: count 1, journal note, autosave requested" \
	|| { note "FAIL [25] the day never completed"; fail=1; }
# Leg 2: same lane, relaunched on the same day. The done_today state must reload as
# done_today (the roadmap's "reloading cannot repeat today's ritual", proven by boot).
devargs "--ritwalk --lane m11r --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.54" 2>/dev/null
grep -q 'RITUAL harbor_soup state=done_today day=.* count=1' "$L.54" \
	&& note "PASS [25] relaunch same day boots done_today with the count kept" \
	|| { note "FAIL [25] same-day relaunch did not reload done_today"; fail=1; }
RP2=$(rit_pt 'RITPROMPT tend' "$L.54")
adb -s "$S" logcat -c
rit_tap "$RP2"
adb -s "$S" logcat -d -s godot:V > "$L.55" 2>/dev/null
grep -q 'RITUAL open state=done_today' "$L.55" && grep -q 'RITPANEL state=done_today' "$L.55" \
	&& note "PASS [25] LOOK offers the shared day only (no action buttons)" \
	|| { note "FAIL [25] done_today panel did not open look-only"; fail=1; }
CL=$(rit_pt 'close' "$L.55")
if [ -n "$CL" ]; then
	rit_tap "$CL"
	adb -s "$S" logcat -d -s godot:V | grep -q 'RITUAL panel closed' \
		&& note "PASS [25] LOOK sheet dismissed on its own close button" \
		|| { note "FAIL [25] close tap left the panel up"; fail=1; }
else
	note "FAIL [25] no close coordinate reported"; fail=1
fi
# Leg 3: a wrong pick resets the ritual and the day is still doable (fresh lane).
devargs "--ritwalk --fresh --lane m11r --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.56" 2>/dev/null
RP3=$(rit_pt 'RITPROMPT tend' "$L.56")
adb -s "$S" logcat -c
rit_tap "$RP3"
adb -s "$S" logcat -d -s godot:V > "$L.57" 2>/dev/null
WANT3=$(grep -o 'RITUAL open state=available want=[a-z]* skip=0' "$L.57" | tail -1 | sed -n 's/.*want=\([a-z]*\).*/\1/p')
WRONG=""
for cand in kelp potato eel; do
	[ "$cand" != "$WANT3" ] && [ -z "$WRONG" ] && WRONG=$cand
done
WP=$(rit_pt "pick_$WRONG" "$L.57")
[ -n "$WP" ] && rit_tap "$WP" || { note "FAIL [25] wrong-ingredient button never reported"; fail=1; }
sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.58" 2>/dev/null
grep -q "RITUAL pick ok=0 want=$WANT3 got=$WRONG" "$L.58" && grep -q 'RITUAL mistake -> reset phase=choose' "$L.58" \
	&& note "PASS [25] wrong pick resets to step one and is logged" \
	|| { note "FAIL [25] mistake did not log/reset"; fail=1; }
PB3=$(rit_pt "pick_$WANT3" "$L.58")
[ -z "$PB3" ] && PB3=$(rit_pt "pick_$WANT3" "$L.57")
[ -n "$PB3" ] && rit_tap "$PB3" || { note "FAIL [25] wanted button vanished after a mistake"; fail=1; }
adb -s "$S" logcat -d -s godot:V > "$L.59" 2>/dev/null
SP3=$(rit_pt 'stir' "$L.59")
rit_tap "$SP3"; rit_tap "$SP3"; rit_tap "$SP3"
adb -s "$S" logcat -d -s godot:V > "$L.60" 2>/dev/null
LP3=$(rit_pt 'ladle' "$L.60")
[ -n "$LP3" ] && rit_tap "$LP3" || { note "FAIL [25] ladle never reached after the reset"; fail=1; }
sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.61" 2>/dev/null
grep -q 'RITUAL done id=harbor_soup day=.* count=1 journal=1' "$L.61" \
	&& note "PASS [25] the day is still doable after a mistake (count 1, not 2)" \
	|| { note "FAIL [25] post-mistake completion missing"; fail=1; }
# Leg 4: --dayjump one day reopens the pot (availability derives from the clock, not
# from a flag), now with skip armed (count > 0), and one skip press completes the day.
devargs "--ritwalk --lane m11r --dayjump 1 --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.62" 2>/dev/null
grep -q 'DAYJUMP day=' "$L.62" && grep -q 'RITUAL harbor_soup state=available day=.* count=1' "$L.62" \
	&& note "PASS [25] dayjump lands the next day with the pot available again" \
	|| { note "FAIL [25] dayjump did not reopen the ritual"; fail=1; }
RP4=$(rit_pt 'RITPROMPT tend' "$L.62")
adb -s "$S" logcat -c
rit_tap "$RP4"
adb -s "$S" logcat -d -s godot:V > "$L.63" 2>/dev/null
grep -q 'RITUAL open state=available want=[a-z]* skip=1' "$L.63" \
	&& note "PASS [25] repeat day offers the skip courtesy (skip=1)" \
	|| { note "FAIL [25] skip not armed on a day with count>0"; fail=1; }
SKP=$(rit_pt 'skip' "$L.63")
[ -n "$SKP" ] && rit_tap "$SKP" || { note "FAIL [25] skip button never reported"; fail=1; }
sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.64" 2>/dev/null
grep -q 'RITUAL skip day=.*' "$L.64" && grep -q 'RITUAL done id=harbor_soup day=.* count=2 journal=1' "$L.64" \
	&& note "PASS [25] skip completes the day in one press (count 2)" \
	|| { note "FAIL [25] skip did not complete the day"; fail=1; }
# The ritual's one line of dialogue is up now; the TALK pill reads FINISH and still
# reports TALKPOINT. Retire it the way a thumb would before reaching for the book.
TP25=$(grep -o 'TALKPOINT [0-9]* [0-9]*' "$L.64" | tail -1 | awk '{print $2","$3}')
[ -n "$TP25" ] && rit_tap "$TP25" || { note "FAIL [25] FINISH pill never reported after the ritual line"; fail=1; }
# The journal Today page on the same device run: open the book and read its line.
JP=$(grep -o 'UPOINT .*' "$L.62" | tail -1 | grep -o 'journal=[0-9]*,[0-9]*' | cut -d= -f2)
adb -s "$S" logcat -c
rit_tap "$JP"
adb -s "$S" logcat -d -s godot:V > "$L.65" 2>/dev/null
grep -q 'JOURNALTODAY harbor_soup=done_today count=2' "$L.65" \
	&& note "PASS [25] journal Today page shows the shared day and the warm total" \
	|| { note "FAIL [25] journal Today line missing or wrong"; fail=1; }
ERR25=$(cat "$L.49" "$L.50" "$L.51" "$L.52" "$L.53" "$L.54" "$L.55" "$L.56" "$L.57" "$L.58" "$L.59" "$L.60" "$L.61" "$L.62" "$L.63" "$L.64" "$L.65" 2>/dev/null | grep -cE 'SCRIPT ERROR|Invalid assignment|Nonexistent function|Attempt to call function .* on a previous instance')
[ "${ERR25:-1}" -eq 0 ] && note "PASS [25] no script error anywhere in the M11 legs" || { note "FAIL [25] ${ERR25} script-error lines in the M11 legs"; fail=1; }
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG rm -f files/save_m11r.json files/save_m11r.json.bak" >/dev/null 2>&1
devargs ""

# [26] M12 people and rituals: the scripted schedule walk on device, lane m12r. The
# same harness the desktop run proves (--schedtest): bucket forces, a movement measure
# after each reposition, a real-handler conversation per bucket, the journal's Today
# page and a save flush. The verdict line is the leg; the JOURNALTODAY suffix proves
# all five rituals derived from the same saved day on THIS build, and NPCS=14 proves
# the moor and hollow people exist on the tablet, not just headless.
echo "[26] M12 schedule walk: 14 residents, bucket dialogue, five-ritual journal"
devargs "--schedtest --fresh --lane m12r --hour 12.0"
# The walk needs ~14 s of beats after world assembly, and assembly takes 10-12 s on
# this tablet: devargs' 20 s is not enough to catch the verdict line.
sleep 18
adb -s "$S" logcat -d -s godot:V > "$L.66" 2>/dev/null
grep -q 'SAVE lane=m12r' "$L.66" && note "PASS [26] disposable lane m12r active" || { note "FAIL [26] engine is not on lane m12r"; fail=1; }
grep -q 'NPCS built=14' "$L.66" && note "PASS [26] fourteen residents built on device" || { note "FAIL [26] not 14 residents on device ($(grep -o 'NPCS built=[0-9]*' "$L.66" | tail -1))"; fail=1; }
grep -q 'SCHEDULEDTEST done bad=0 verdict=PASS' "$L.66" && note "PASS [26] schedule walk verdict PASS ($(grep -o 'SCHEDULEDTEST step=[a-z.]* ok=[01]' "$L.66" | wc -l | tr -d ' ') steps logged)" || { note "FAIL [26] schedule walk verdict ($(grep -o 'SCHEDULEDTEST done bad=[0-9]* verdict=[A-Z]*' "$L.66" | tail -1))"; fail=1; }
grep -q 'JOURNALTODAY harbor_soup=.*moor_peat_fire=.*hollow_mill_loaf=.*lake_dusk_count=.*peak_observatory_log=' "$L.66" && note "PASS [26] journal Today page carries all five rituals" || { note "FAIL [26] Today page missing a ritual ($(grep -o 'JOURNALTODAY.*' "$L.66" | tail -1))"; fail=1; }
ERR26=$(grep -cE 'SCRIPT ERROR|Invalid assignment|Nonexistent function|Attempt to call function .* on a previous instance' "$L.66" 2>/dev/null)
[ "${ERR26:-1}" -eq 0 ] && note "PASS [26] no script error in the M12 leg" || { note "FAIL [26] ${ERR26} script-error lines in the M12 leg"; fail=1; }
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG rm -f files/save_m12r.json files/save_m12r.json.bak" >/dev/null 2>&1

# [27] M12b warmth pass: the scripted micro-interaction walk on device, lane m12b, then
# a real-thumb pass on the two prompts the walk cannot tap for itself. Run A proves
# (--warmthtest): all fifteen spots raise their ACT pill, fire their gesture and print
# their one line, the gull builds, and the hut sheet opens seeded with one provenance
# keepsake and one READ row. Run B (--warmthspot shelf, same lane, not fresh) parks the
# player at the shelf and taps like a thumb: ACT pill -> sheet -> READ the letter ->
# parchment -> FINISH, proving the delivered letter persists across the process restart
# between the runs and retires into the kept envelope.
echo "[27] M12b warmth pass: fifteen spots verdict + thumb on the hut shelf"
devargs "--warmthtest --fresh --lane m12b --hour 12.0"
# Same rule [26] learned the hard way: devargs' 20 s is not enough for this leg.
# Boot is 10-12 s on this tablet, the 15-spot walk ticks at 0.35 s each, and the gull
# follow step holds 6 s after the shelf step: the verdict line lands at ~26 s.
sleep 12
adb -s "$S" logcat -d -s godot:V > "$L.67" 2>/dev/null
grep -q 'SAVE lane=m12b' "$L.67" && note "PASS [27] disposable lane m12b active" || { note "FAIL [27] engine is not on lane m12b"; fail=1; }
grep -q 'WARMTH built=15 regions=15' "$L.67" && note "PASS [27] fifteen micro-interactions built on device" || { note "FAIL [27] warmth spots missing ($(grep -o 'WARMTH built=[0-9]* regions=[0-9]*' "$L.67" | tail -1))"; fail=1; }
grep -q 'GULL built at=' "$L.67" && note "PASS [27] the harbour gull builds on device" || { note "FAIL [27] no GULL built line"; fail=1; }
grep -q 'WARMTHTEST done spots=15 bad=0 verdict=PASS' "$L.67" && note "PASS [27] warmth walk verdict PASS ($(grep -c 'ACT id=' "$L.67") interactions fired)" || { note "FAIL [27] warmth walk verdict ($(grep -o 'WARMTHTEST done.*' "$L.67" | tail -1))"; fail=1; }
grep -q 'LETTER delivered=res_maren at=hut-door' "$L.67" && note "PASS [27] letter posts to the hut door on device" || { note "FAIL [27] no LETTER delivered line"; fail=1; }
ERR27A=$(grep -cE 'SCRIPT ERROR|Invalid assignment|Nonexistent function|Attempt to call function .* on a previous instance' "$L.67" 2>/dev/null)
[ "${ERR27A:-1}" -eq 0 ] && note "PASS [27] no script error in the warmth walk" || { note "FAIL [27] ${ERR27A} script-error lines in the warmth walk"; fail=1; }
# Run B: same lane, no --fresh. The letter the walk delivered must have survived the
# restart as a door envelope, and the shelf must offer it.
devargs "--warmthspot shelf --lane m12b --hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.68" 2>/dev/null
grep -q 'LETTER restore=res_osric at=hut-door' "$L.68" && note "PASS [27] unread letter restored at the door after restart" || { note "FAIL [27] letter did not restore ($(grep -o 'LETTER restore=[a-z_]* at=[a-z-]*' "$L.68" | head -1))"; fail=1; }
grep -q 'LETTER restore=res_maren at=shelf' "$L.68" && note "PASS [27] read letter survives the restart shelf-retired" || { note "FAIL [27] read letter not restored to the shelf"; fail=1; }
grep -q 'AB warmth=1 spot=shelf prompt=[0-9]*,[0-9]* verdict=prompt_visible' "$L.68" && note "PASS [27] engine reported the LOOK pill at the shelf" || { note "FAIL [27] shelf prompt never raised"; fail=1; }
AP=$(rit_pt 'ACTPROMPT id=shelf pt' "$L.68")
[ -n "$AP" ] && rit_tap "$AP" || { note "FAIL [27] ACTPROMPT spot never printed"; fail=1; }
sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.69" 2>/dev/null
# The seeded keepsake is a prop-only seed (no keepsake: flag by design), so after the
# restart it is legitimately keeps=0; the two letters are flag-backed and prove the
# restore. The gate must not pin the keepsake count across the restart.
grep -q 'SHELF open=1 keeps=[0-9]* letters=2' "$L.69" && note "PASS [27] thumb opens the hut shelf, two letters on it" || { note "FAIL [27] sheet did not open ($(grep -o 'SHELF open=[0-9].*' "$L.69" | tail -1))"; fail=1; }
RD=$(rit_pt 'read_res_osric' "$L.69")
[ -n "$RD" ] && rit_tap "$RD" || { note "FAIL [27] READ row never reported its spot"; fail=1; }
sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.70" 2>/dev/null
grep -q 'LETTER read=res_osric kept=1' "$L.70" && note "PASS [27] READ retires the door letter into the kept envelope" || { note "FAIL [27] read did not stick"; fail=1; }
TP27=$(grep -o 'TALKPOINT [0-9]* [0-9]*' "$L.70" | tail -1 | awk '{print $2","$3}')
[ -n "$TP27" ] && rit_tap "$TP27" || { note "FAIL [27] parchment FINISH pill never reported"; fail=1; }
sleep 1
adb -s "$S" logcat -d -s godot:V > "$L.71" 2>/dev/null
grep -q 'SHELF panel closed\|DIALOGUE closed' "$L.71" && note "PASS [27] parchment dismisses under a real tap" || note "note [27] close line not sampled (harmless)"
ERR27B=$(cat "$L.68" "$L.69" "$L.70" "$L.71" 2>/dev/null | grep -cE 'SCRIPT ERROR|Invalid assignment|Nonexistent function|Attempt to call function .* on a previous instance')
[ "${ERR27B:-1}" -eq 0 ] && note "PASS [27] no script error in the thumb leg" || { note "FAIL [27] ${ERR27B} script-error lines in the thumb leg"; fail=1; }
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG rm -f files/save_m12b.json files/save_m12b.json.bak" >/dev/null 2>&1
# Clear the dev args WITHOUT relaunching: the save restore below force-stops and pushes,
# and a foregrounded app between those two steps could autosave over the restored bytes.
adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"\" > files/dev_args.txt'" >/dev/null 2>&1

# Give the human their island back. pm clear wiped the profile; the saves that were in it are
# only bytes until they are put back, so this is the half of the rescue that counts. Both lanes
# are restored, and each one is verified by md5: the legacy profile save and the live lane the
# game actually writes. A run that leaves either one behind has damaged the player's game.
adb -s "$S" shell am force-stop "$PKG"
while IFS= read -r SV; do
	[ -n "$SV" ] || continue
	SB="build/save-vault/pre-gate-$SV"
	[ -f "$SB" ] || continue
	# adb shell allocates a pty and forwards stdin: inside a `while read` loop it eats the
	# loop's own input. Found the hard way in this very run - without </dev/null the first
	# iteration swallowed the rest of the index and only save.json was restored.
	adb -s "$S" push "$SB" /data/local/tmp/sv.json >/dev/null 2>&1 </dev/null
	if adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && cp /data/local/tmp/sv.json files/$SV && md5sum files/$SV'" 2>/dev/null </dev/null | grep -qi "$(md5 -q "$SB" | cut -c1-8)"; then
		note "PASS $SV restored to the profile (md5 matches $SB)"
	else
		note "FAIL $SV restore did not verify - the backup is at $SB, do not launch the game before putting it back"
		fail=1
	fi
	adb -s "$S" shell rm /data/local/tmp/sv.json >/dev/null 2>&1 </dev/null
done < build/save-vault/pre-gate-index.txt
# ...and take back what the run created: any save-shaped file that was NOT on the device
# before the run (a .bak the intermediate player-lane checks rotated, a .tmp from a killed
# write, a rec18 lane the recovery check leaves nothing of) is test litter in a player's
# profile, and "the recovery files or their absence survived unchanged" means the absence
# too. Only files absent at the start are removed - rescued bytes were just restored above.
sweep_litter() {
	adb -s "$S" shell "run-as $PKG sh -c 'cd files 2>/dev/null && ls'" 2>/dev/null </dev/null | tr -d '\r' | grep -E '^save' > /tmp/save-now.txt || true
	while IFS= read -r SV; do
		[ -n "$SV" ] || continue
		grep -qx "$SV" build/save-vault/pre-gate-index.txt || {
			adb -s "$S" shell "run-as $PKG rm -f files/$SV" >/dev/null 2>&1 </dev/null
			note "removed test-created $SV from the profile (was absent before the run)"
		}
	done < /tmp/save-now.txt
}
sweep_litter

# The md5 above is true for about one second, and that is not long enough to mean "the player's game
# is safe". This tablet gets played by hand, and Android brings the game back to the foreground after
# the script ends - a launch was logged at 16:58:40 with the engine recreating an empty dev_args file -
# and whichever instance is then alive autosaves whatever it holds in memory over the file this script
# just put back. On 2026-11-24 that is exactly how a 24-find, day-81 save came back as a 2.7 KB fresh
# game two minutes after this loop printed "PASS save_player.json restored": the md5 check had been
# true, and the rescue copy taken at the start of the run was the only thing that could undo it.
# So settle, look again, and repair in place - and say out loud that the second write happened,
# because it is the event the first check is structurally blind to.
sleep 25
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
while IFS= read -r SV; do
	[ -n "$SV" ] || continue
	SB="build/save-vault/pre-gate-$SV"
	[ -f "$SB" ] || continue
	WANT=$(md5 -q "$SB")
	LIVE=$(adb -s "$S" shell "run-as $PKG md5sum files/$SV" 2>/dev/null </dev/null | awk '{print $1}' | tr -d '\r')
	if [ "$LIVE" = "$WANT" ]; then
		note "PASS $SV still intact 25 s after the restore (md5 ${WANT:0:8}...)"
	else
		adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1 </dev/null; sleep 1
		adb -s "$S" push "$SB" /data/local/tmp/sv.json >/dev/null 2>&1 </dev/null
		adb -s "$S" shell "run-as $PKG sh -c 'cp /data/local/tmp/sv.json files/$SV'" >/dev/null 2>&1 </dev/null
		adb -s "$S" shell rm /data/local/tmp/sv.json >/dev/null 2>&1 </dev/null
		note "WARN $SV was rewritten AFTER the restore (live ${LIVE:0:8}... != ${WANT:0:8}...): something launched the game and its autosave landed on top of the restore. Force-stopped and restored again from $SB. If the tablet is being played by hand, do not run this script while it is in use."
	fi
done < build/save-vault/pre-gate-index.txt
# A game instance that woke during the 25 s could also have rotated a fresh .bak or left a
# .tmp behind the first sweep; sweep again so the profile ends exactly as it started.
sweep_litter
# The [20]-onward legs write dev_args again after the [18] clear, and the file outlives the script:
# left behind, the owner's next launch boots the swept test lane and their real save looks gone.
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1 </dev/null
adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt" >/dev/null 2>&1 </dev/null
if adb -s "$S" shell "run-as $PKG ls files/dev_args.txt" >/dev/null 2>&1 </dev/null; then
	note "WARN dev_args.txt survived the final clear; the next normal launch will use test flags"
else
	note "dev_args cleared at gate end; the next normal launch is the player's own game"
fi

echo; [ $fail -eq 0 ] && echo "AD-HOC VERIFICATION PASSED" || echo "AD-HOC VERIFICATION FAILED"; exit $fail
