#!/bin/bash
# Capture (or refresh) the Play store screenshots from the shipping build on the tablet.
#   ./scripts/store_shots.sh            -> build/store/tablet/<name>.png
#   DEVICE=<serial> ./scripts/store_shots.sh
# Every frame is a real device screencap of a disposable lane; nothing here is desktop art.
# The panel shots ride the dev deep links (--journal/--mapopen/--talk/--warmthspot), so the
# surfaces are the shipped ones and no thumb has to navigate. Frames are inspected by eye
# afterwards: 2944x1840, no letterboxing, no dev text on screen.
set -u
cd "$(dirname "$0")/.."
S=${DEVICE:-TABLET_SERIAL}; PKG=com.craftdigital.driftisle
OUT=${OUT:-build/store/tablet}
mkdir -p "$OUT"
fail=0

wake() {
	adb -s "$S" shell settings put system screen_off_timeout 2147483647 >/dev/null 2>&1
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; sleep 1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1; sleep 1
}

shot() {
	# $1 name, $2 dev args, $3 seconds to settle
	local name="$1" extra="$2" wait_s="${3:-32}"
	local lane="store-$name"
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$extra --fresh --lane $lane --skip-title\" > files/dev_args.txt'" >/dev/null 2>&1
	adb -s "$S" logcat -c >/dev/null 2>&1
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
	sleep "$wait_s"
	wake
	# The status bar and the swipe pill are not part of the game: drop them from the frame.
	adb -s "$S" shell settings put global policy_control immersive.full=* >/dev/null 2>&1
	sleep 2
	adb -s "$S" exec-out screencap -p > "$OUT/$name.png"
	adb -s "$S" shell settings put global policy_control null >/dev/null 2>&1
	adb -s "$S" logcat -d -s godot:V > "$OUT/$name.log" 2>/dev/null
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
	adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_$lane.json" >/dev/null 2>&1
	if [ -s "$OUT/$name.png" ]; then
		echo "  shot $name $(magick identify -format '%wx%h' "$OUT/$name.png" 2>/dev/null) md5 $(md5 -q "$OUT/$name.png")"
	else
		echo "  shot $name FAILED"; fail=1
	fi
}

wake
echo "== store shots on $S"
shot 1-harbour-noon "--hour 12.0 --at 104,98 --face 118,105" 36
shot 2-journal "--find survey --journal --hour 12.0 --at 104,98 --face 118,105" 34
shot 3-dialogue "--npc 0 --talk --hour 12.0" 34
shot 4-pot "--warmthspot pot --hour 12.0" 34
shot 5-atlas "--mapopen --hour 12.0" 34
shot 6-shelf "--warmthspot shelf --hour 12.0" 34
shot 7-lake-dusk "--hour 19.3 --at 12,110 --face -2,96" 36
shot 8-peak-night "--hour 23.0 --at -90,-95 --face -80,-70" 36

# Any panel that did not open is a capture that has to be re-posed, not a screenshot shipped.
for l in "$OUT"/*.log; do
	b=$(basename "$l" .log)
	case "$b" in
	2-journal) grep -q 'JOURNAL' "$l" || { echo "  $b: journal not open in the log"; fail=1; } ;;
	5-atlas) grep -qi 'atlas' "$l" || { echo "  $b: atlas not open in the log"; fail=1; } ;;
	esac
done
echo "STORE SHOTS $([ $fail -eq 0 ] && echo OK || echo 'INCOMPLETE - inspect the frames')"
exit $fail
