#!/bin/bash
# Measure what glow costs on the tablet, and what it does to the night sky.
#
# This is not part of verify_adhoc.sh and must not be folded into it: the gate's job is to fail the
# build when the shipped look regresses, and glow is a question being measured, not a feature that
# has been accepted. Nothing here changes any threshold; it reads the same PERF self-report the gate
# reads and runs the same check_frame.sh the gate runs, on frames captured with --glow.
#
#   DEVICE=TABLET_SERIAL ./scripts/measure_glow.sh
#
# Compare the printed fps against the same samples in the newest green build/verify_*.log, which is
# the glow-off baseline. Verdict rule from docs/ITEM9-SPEC.md: glow is only acceptable if the
# harbour stays at the gate's 55 and check_frame.sh still reports the night star count with a ramp
# that does not invert.
set -u
S=${DEVICE:?set DEVICE to the tablet serial}
PKG=com.craftdigital.driftisle
OUT=${OUT:-build/glow}
mkdir -p "$OUT"
W=/sdcard/dcim/Camera
devargs(){ adb -s "$S" shell am force-stop "$PKG"; adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$1 --devprint\" > files/dev_args.txt'"; adb -s "$S" logcat -c; adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; }
wake(){ adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; sleep 1; }
fpsmin(){ awk '/PERF fps=/{for(i=1;i<=NF;i++) if($i ~ /^fps=/){sub("fps=","",$i); print $i+0}}' "$1" | sort -n | head -1; }
fpsmed(){ awk '/PERF fps=/{for(i=1;i<=NF;i++) if($i ~ /^fps=/){sub("fps=","",$i); print $i+0}}' "$1" | sort -n | awk '{a[NR]=$1} END{if(NR==0) print 0; else print a[int((NR+1)/2)]}'; }
fpsn(){ grep -c "PERF fps=" "$1"; }

wake
echo "== glow ON, harbour, daytime"
devargs "--glow"; sleep 42
adb -s "$S" logcat -d -s godot:V > "$OUT/day.log"
adb -s "$S" exec-out screencap -p > "$OUT/day.png"
grep -m1 "GLOW enabled" "$OUT/day.log" || echo "FAIL --glow did not reach the build"
echo "   fps samples=$(fpsn "$OUT/day.log") min=$(fpsmin "$OUT/day.log") median=$(fpsmed "$OUT/day.log")"
echo "   draw/prim: $(grep -m1 'PERF fps=' "$OUT/day.log" | grep -oE 'draw=[0-9]+ prim=[0-9]+ vram=[0-9.]+')"

echo "== glow ON, night, camera pinned at the moon (gate's own night args + --glow)"
devargs "--glow --lookmoon --hour 24.0"  # the same args the gate uses for its night frames
sleep 46
adb -s "$S" logcat -d -s godot:V > "$OUT/night.log"
adb -s "$S" exec-out screencap -p > "$OUT/night.png"
echo "   fps samples=$(fpsn "$OUT/night.log") min=$(fpsmin "$OUT/night.log") median=$(fpsmed "$OUT/night.log")"

echo "== night sky checks on the glow frame (same script the gate uses, same modes)"
./scripts/check_frame.sh moon "$OUT/night.png" 2>&1 | sed 's/^/   /'
./scripts/check_frame.sh night "$OUT/night.png" 2>&1 | sed 's/^/   /'
echo "== frames: $OUT/day.png $OUT/night.png"