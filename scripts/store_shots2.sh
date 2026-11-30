#!/bin/bash
# Second pass for the store frames the first pass missed or mis-posed.
#   /1 harbour noon, /2 journal (scrolled to the discovery), /4 pot mid-stir, /6 shelf sheet,
#   /7 lake dusk before the onboarding hint, /8 peak night, /fg harbour dusk (feature graphic).
# Prompts whose position is not a constant (the ritual TEND button, the shelf Read button)
# are read back from the run's own log line and tapped there; nothing is hardcoded to a
# layout that can move.
set -u
cd "$(dirname "$0")/.."
S=${DEVICE:-TABLET_SERIAL}; PKG=com.craftdigital.driftisle
OUT=${OUT:-build/store/tablet}; mkdir -p "$OUT"
fail=0

wake() {
	adb -s "$S" shell settings put system screen_off_timeout 2147483647 >/dev/null 2>&1
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; sleep 1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1; sleep 1
}
launch() { # $1 name, $2 dev args
	adb -s "$S" start-server >/dev/null 2>&1
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$2 --fresh --lane store-$1 --skip-title\" > files/dev_args.txt'" >/dev/null 2>&1
	adb -s "$S" logcat -c >/dev/null 2>&1
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
}
grab() { # $1 name
	adb -s "$S" shell settings put global policy_control immersive.full=* >/dev/null 2>&1
	sleep 2
	adb -s "$S" exec-out screencap -p > "$OUT/$1.png"
	# The nav pill sits inside the last 40 px of the panel: crop it, never retouch the frame.
	magick "$OUT/$1.png" -gravity south -chop 0x40 +repage "$OUT/$1.png" 2>/dev/null
	adb -s "$S" shell settings put global policy_control null >/dev/null 2>&1
	adb -s "$S" logcat -d -s godot:V > "$OUT/$1.log" 2>/dev/null
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
	adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_store-$1.json" >/dev/null 2>&1
	if [ -s "$OUT/$1.png" ]; then echo "  $1 $(magick identify -format '%wx%h' "$OUT/$1.png")"; else echo "  $1 FAILED"; fail=1; fi
}
xy() { # $1 log, $2 regex -> "x y" from the first match
	rg -o "$2[^)]*\\)?" "$1" 2>/dev/null | head -1 | rg -o '[0-9]+,[0-9]+' | head -1 | tr ',' ' '
}

wake

# 1 harbour noon, before the onboarding beats start.
launch 1-harbour-noon "--hour 12.0 --at 104,98 --face 118,105"
sleep 24; wake; grab 1-harbour-noon

# 2 journal, scrolled past Today onto the discovery entry for the found stamp.
launch 2-journal "--find survey --journal --hour 12.0 --at 104,98 --face 118,105"
sleep 26; wake
adb -s "$S" shell input swipe 1472 1500 1472 700 400 >/dev/null 2>&1; sleep 2
adb -s "$S" shell input swipe 1472 1500 1472 900 400 >/dev/null 2>&1; sleep 2
grab 2-journal

# 4 pot: --ritwalk parks at Pell's pot facing it, then a 1.2 s hold on the engine-reported
# TEND button lands mid-stir and the frame is taken while the finger is still down.
launch 4-pot "--ritwalk --hour 12.0"
sleep 26; wake
adb -s "$S" logcat -d -s godot:V > "/tmp/pot.log" 2>/dev/null
PT=$(xy /tmp/pot.log 'RITPROMPT tend')
if [ -n "$PT" ]; then
	set -- $PT
	adb -s "$S" shell input swipe "$1" "$2" "$1" "$2" 1400 >/dev/null 2>&1 &
	sleep 0.45
	adb -s "$S" shell settings put global policy_control immersive.full=* >/dev/null 2>&1
	adb -s "$S" exec-out screencap -p > "$OUT/4-pot.png"
	magick "$OUT/4-pot.png" -gravity south -chop 0x40 +repage "$OUT/4-pot.png" 2>/dev/null
	adb -s "$S" shell settings put global policy_control null >/dev/null 2>&1
	adb -s "$S" logcat -d -s godot:V > "$OUT/4-pot.log" 2>/dev/null
	echo "  4-pot hold at $1,$2"
else
	echo "  4-pot: no RITPROMPT tend line"; fail=1
fi
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_store-4-pot.json" >/dev/null 2>&1

# 6 shelf: park at the shelf, tap the engine-reported Read prompt, then the sheet.
launch 6-shelf "--warmthspot shelf --hour 12.0"
sleep 26; wake
adb -s "$S" logcat -d -s godot:V > "/tmp/shelf.log" 2>/dev/null
SH=$(xy /tmp/shelf.log 'AB warmth=1 spot=shelf prompt=')
if [ -n "$SH" ]; then
	set -- $SH
	adb -s "$S" shell input tap "$1" "$2" >/dev/null 2>&1; sleep 3
	echo "  6-shelf tapped $1,$2"
	grab 6-shelf
else
	echo "  6-shelf: no prompt line"; fail=1
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
fi

# 7 lake dusk, early enough that the 40 s onboarding hint has not covered the frame.
launch 7-lake-dusk "--hour 19.3 --at 12,110 --face -2,96"
sleep 22; wake; grab 7-lake-dusk

# 8 peak night: stand on the plateau facing the observatory dome.
launch 8-peak-night "--hour 24.0 --at -90,-96 --face -90,-104"
sleep 26; wake; grab 8-peak-night

# Feature graphic: the harbour at dusk with the lighthouse lit; the lamp only lights on
# its own night, so this stands at the tower.
launch fg-harbour-dusk "--hour 22.0 --at -25,-88 --face -25,-92"
sleep 26; wake; grab fg-harbour-dusk
magick "$OUT/fg-harbour-dusk.png" -resize 1024x500^ -gravity center -extent 1024x500 \
	"$OUT/feature-graphic-1024x500.png" 2>/dev/null &&
	echo "  feature graphic 1024x500 from fg-harbour-dusk"

echo "STORE SHOTS 2 $([ $fail -eq 0 ] && echo OK || echo 'INCOMPLETE - inspect the frames')"
exit $fail
