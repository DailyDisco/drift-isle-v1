#!/bin/bash
# Ad-hoc end-to-end verification for Drift Isle (not a test suite).
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}; PKG=com.craftdigital.driftisle; D=$(dirname "$0")
L=$D/hermes-verify-driftisle.log; fail=0; note(){ echo "  $1"; }
echo "[1] content + script parse validation"
./scripts/validate.sh >/dev/null 2>&1 && note "PASS validate.sh" || { note "FAIL validate.sh"; fail=1; }
echo "[2] traversal: climb a cliff, then glide (desktop demo)"
SNAPSHOT=1 WAIT=24 EXTRA="--demo --abilities --hour 10" ./scripts/run_desktop.sh >/dev/null 2>&1
CL=$(grep -o 'DEMO climb y0=[0-9.]* y1=[0-9.]*' build/run.log | tail -1)
GR=$(grep -o 'DEMO glide y0=[0-9.]* y1=[0-9.]* rate=[0-9.]*' build/run.log | tail -1)
gain=$(echo "$CL" | awk -F'[= ]' '{printf "%.1f", $6-$4}')
rate=$(echo "$GR" | awk -F'rate=' '{print $2}')
awk -v g="${gain:-0}" 'BEGIN{exit !(g>3.0)}' && note "PASS climb gained ${gain} m ($CL)" || { note "FAIL climb ($CL)"; fail=1; }
awk -v r="${rate:-99}" 'BEGIN{exit !(r<6.0)}' && note "PASS glide fall rate ${rate} m/s (free fall would be ~45)" || { note "FAIL glide rate ($GR)"; fail=1; }
grep -q 'DEMO DONE' build/run.log && note "PASS demo completed" || { note "FAIL demo hung/aborted"; fail=1; }
echo "[3] clean APK build"
./scripts/build_android.sh >/dev/null 2>&1 && note "PASS build $(du -h build/game-debug.apk | cut -f1)" || { note "FAIL build"; fail=1; }
echo "[4] 16 KB page alignment"
"$HOME/Library/Android/sdk/build-tools/36.1.0/zipalign" -c -P 16 4 build/game-debug.apk >/dev/null 2>&1 && note "PASS zipalign -P 16" || { note "FAIL zipalign"; fail=1; }
echo "[5] install + cold launch + perf"
adb -s "$S" install -r build/game-debug.apk 2>&1 | grep -q Success && note "PASS install" || { note "FAIL install"; fail=1; }
adb -s "$S" shell am force-stop "$PKG"; adb -s "$S" shell pm clear "$PKG" >/dev/null; adb -s "$S" logcat -c
adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 14
adb -s "$S" logcat -d -s godot:V > "$L" 2>/dev/null
grep -q 'WORLD READY' "$L" && note "PASS world assembled" || { note "FAIL no WORLD READY"; fail=1; }
grep -q 'SCALING' "$L" && note "PASS mobile 3D scaling active" || note "note: scaling line absent"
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
	adb -s "$S" exec-out screencap -p > /tmp/live_a.png
	adb -s "$S" shell input swipe 2200 900 2100 900 200 >/dev/null; sleep 1
	adb -s "$S" exec-out screencap -p > /tmp/live_b.png
	local n; n=$(magick compare -metric AE -fuzz 5% /tmp/live_a.png /tmp/live_b.png null: 2>&1 | grep -oE "^[0-9]+" || echo 0)
	[ "${n:-0}" -gt 5000 ]
}
devargs() { adb -s "$S" shell am force-stop "$PKG"; adb -s "$S" shell "run-as $PKG sh -c 'echo \"$1\" > files/dev_args.txt'"; adb -s "$S" logcat -c; adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 20; }
wake
devargs "--lookmoon --hour 24.0"
if display_live; then note "PASS tablet panel is live (drag moved the frame)"; else note "FAIL tablet panel is not updating: refusing to judge stale pixels"; fail=1; fi
devargs "--lookmoon --hour 24.0"
adb -s "$S" logcat -d -s godot:V > "$L.5" 2>/dev/null
grep -q 'DEVARGS' "$L.5" && note "PASS dev args reached the debug build" || { note "FAIL dev args channel dead (run-as or non-debug build?)"; fail=1; }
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
wake
devargs "--hour 12.0"
adb -s "$S" logcat -d -s godot:V > "$L.6" 2>/dev/null
adb -s "$S" exec-out screencap -p > build/tab_day_check.png
DFPS=$(grep -o 'fps=[0-9]*' "$L.6" | tail -1 | cut -d= -f2)
[ "${DFPS:-0}" -ge 50 ] && note "PASS day fps=$DFPS with the new sky" || { note "FAIL day fps=${DFPS:-none}"; fail=1; }
./scripts/check_frame.sh day build/tab_day_check.png | sed 's/^/  /' | sed 's/$/ (ramp + stars off)/'
./scripts/check_frame.sh day build/tab_day_check.png >/dev/null || { note "FAIL day frame regressed"; fail=1; }
adb -s "$S" shell am force-stop "$PKG"; adb -s "$S" shell "run-as $PKG sh -c 'rm -f files/dev_args.txt'" >/dev/null 2>&1
note "dev_args cleared; app left installed and pinned to normal time"

echo; [ $fail -eq 0 ] && echo "AD-HOC VERIFICATION PASSED" || echo "AD-HOC VERIFICATION FAILED"; exit $fail
