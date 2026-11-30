#!/bin/bash
# Third pass: the four frames the first two passes did not land.
#   /4 pot mid-stir (a longer hold, sampled twice), /6 shelf sheet with keepsakes and letters
#   from a staged lane save, /8 peak night from a wider stand, /fg harbour dusk for the
#   feature graphic.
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
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$2 --lane store-$1 --skip-title\" > files/dev_args.txt'" >/dev/null 2>&1
	adb -s "$S" logcat -c >/dev/null 2>&1
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
}
cap() { # $1 out path
	adb -s "$S" shell settings put global policy_control immersive.full=* >/dev/null 2>&1
	adb -s "$S" exec-out screencap -p > "$1"
	# The nav pill sits inside the last 40 px of the panel: crop it, never retouch the frame.
	magick "$1" -gravity south -chop 0x40 +repage "$1" 2>/dev/null
	adb -s "$S" shell settings put global policy_control null >/dev/null 2>&1
}
xy() { rg -o "$1[^)]*\\)?" "$2" 2>/dev/null | head -1 | rg -o '[0-9]+,[0-9]+' | head -1 | tr ',' ' '; }

wake

# 4 pot: hold TEND for 2.2 s; take one frame a third of the way in and one near the end of
# the hold, so a ring that fills late is still caught.
launch 4-pot "--ritwalk --hour 12.0 --fresh"
sleep 26; wake
adb -s "$S" logcat -d -s godot:V > /tmp/pot3.log 2>/dev/null
PT=$(xy 'RITPROMPT tend=' /tmp/pot3.log)
if [ -n "$PT" ]; then
	set -- $PT
	adb -s "$S" shell input swipe "$1" "$2" "$1" "$2" 2200 >/dev/null 2>&1 &
	sleep 0.7; cap "$OUT/4-pot-a.png"; echo "  4-pot-a hold at $1,$2"
	sleep 0.9; cap "$OUT/4-pot-b.png"; echo "  4-pot-b hold at $1,$2"
	adb -s "$S" logcat -d -s godot:V > "$OUT/4-pot.log" 2>/dev/null
else
	echo "  4-pot: no RITPROMPT line"; fail=1
fi
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1

# 6 shelf: a staged lane with ten keepsakes and ten letters, so the sheet shows provenance
# rows instead of the empty state. The save is pushed, never edited on the device.
adb -s "$S" shell "run-as $PKG sh -c 'cat > files/save_store-6-shelf.json'" < /tmp/save_shelfshow.json
launch 6-shelf "--warmthspot shelf --hour 12.0"
sleep 26; wake
adb -s "$S" logcat -d -s godot:V > /tmp/shelf3.log 2>/dev/null
SH=$(xy 'AB warmth=1 spot=shelf prompt=' /tmp/shelf3.log)
if [ -n "$SH" ]; then
	set -- $SH
	adb -s "$S" shell input tap "$1" "$2" >/dev/null 2>&1; sleep 3
	echo "  6-shelf tapped $1,$2"
	cap "$OUT/6-shelf.png"
	adb -s "$S" logcat -d -s godot:V > "$OUT/6-shelf.log" 2>/dev/null
	grep -q 'KEEPSAKE restore' "$OUT/6-shelf.log" && echo "  keepsakes restored" || { echo "  6-shelf: keepsakes did not restore"; fail=1; }
else
	echo "  6-shelf: no prompt line"; fail=1
fi
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_store-6-shelf.json" >/dev/null 2>&1

# 8 peak night: wider stand west of the dome, facing it, so the structure and the sky both
# read instead of a wall of rock.
launch 8-peak-night "--hour 24.0 --at -78,-92 --face -90,-103"
sleep 26; wake; cap "$OUT/8-peak-night.png"
adb -s "$S" logcat -d -s godot:V > "$OUT/8-peak-night.log" 2>/dev/null
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_store-8-peak-night.json" >/dev/null 2>&1

# Feature graphic: harbour shore looking west along the water at the lit tower.
launch fg-harbour-dusk "--hour 22.0 --at 4,-96 --face -25,-92"
sleep 26; wake; cap "$OUT/fg-harbour-dusk.png"
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_store-fg-harbour-dusk.json" >/dev/null 2>&1
magick "$OUT/fg-harbour-dusk.png" -resize 1024x500^ -gravity center -extent 1024x500 \
	"$OUT/feature-graphic-1024x500.png" 2>/dev/null && echo "  feature graphic rebuilt"

for f in 4-pot-a 4-pot-b 6-shelf 8-peak-night fg-harbour-dusk; do
	[ -s "$OUT/$f.png" ] && echo "  $f $(magick identify -format '%wx%h' "$OUT/$f.png")" || { echo "  $f FAILED"; fail=1; }
done
echo "STORE SHOTS 3 $([ $fail -eq 0 ] && echo OK || echo 'INCOMPLETE - inspect the frames')"
exit $fail
