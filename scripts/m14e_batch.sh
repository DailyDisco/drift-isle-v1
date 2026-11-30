#!/bin/bash
# M14e: the device contract in ONE admitted batch (three visible defects: contact slabs,
# the dusk sky streak, the gull).
#
#   ~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14e_batch.sh
#
# Same shape as scripts/m14d_batch.sh (read that one first). Order:
#   1. vault the profile (save_vault.sh); stop on any unverifiable byte;
#   2. build the debug APK from the working tree and install it (no pm clear);
#   3. the 30-minute soak (scripts/soak.sh) on shipping settings - FIRST on purpose;
#   4. the device gate (scripts/verify_adhoc.sh, which does pm clear and restores the saves);
#   5. the defect device frames: harbour noon (gull + ground), lake dusk (sky), gull after
#      the settle (shotdelay-style wait inside the run) - each launched on a disposable lane;
#   6. re-check the vault against step 1, restore and re-verify if anything moved.
#
# Exit: 0 everything passed; 1 a measured leg failed; 2 the run could not be made valid.
set -u
cd "$(dirname "$0")/.."
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/m14e}
TS=$(date '+%Y%m%d-%H%M%S')
V=${VAULT:-build/save-vault/m14e-batch-$TS}
mkdir -p "$OUT"
HERE="$(cd "$(dirname "$0")" && pwd)"
LOG=build/m14e-batch-$TS.log

echo "== M14e batch $TS, vault $V, device $S =="
"$HERE/save_vault.sh" backup "$V" > "$LOG" 2>&1
if [ $? -ne 0 ]; then echo "BATCH STOP: save vault failed"; tail -3 "$LOG"; exit 2; fi
tail -3 "$LOG"

echo "== [2] build + install the M14e APK (no pm clear) =="
./scripts/build_android.sh > build/m14e-build.log 2>&1
brc=$?
if [ $brc -ne 0 ]; then echo "BATCH STOP: build failed (exit $brc) see build/m14e-build.log"; tail -3 build/m14e-build.log; exit 2; fi
adb -s "$S" install -r build/game-debug.apk > build/m14e-install.log 2>&1 \
	|| { adb connect "$S" >/dev/null 2>&1; sleep 2; adb -s "$S" install -r build/game-debug.apk > build/m14e-install.log 2>&1; }
grep -q Success build/m14e-install.log || { echo "BATCH STOP: install failed:"; tail -3 build/m14e-install.log; exit 2; }
echo "  installed $(du -h build/game-debug.apk | cut -f1) md5 $(md5 -q build/game-debug.apk)"

src=0
grc=0
frc=0
echo "== [3] the 30-minute soak =="
OUT="$OUT" "$HERE/soak.sh" > "$OUT/soak-batch.log" 2>&1
src=$?
tail -6 "$OUT/soak-batch.log" | sed 's/^/  /'
echo "  soak exit $src"

echo "== [4] the device gate (pm clear) =="
DEVICE="$S" "$HERE/verify_adhoc.sh" > "$OUT/gate-run.log" 2>&1
grc=$?
tail -3 "$OUT/gate-run.log" | sed 's/^/  /'
echo "  gate exit $grc (full log $OUT/gate-run.log)"

echo "== [5] defect device frames (disposable lanes) =="
FR="$OUT/tablet"
mkdir -p "$FR"
wake() {
	adb -s "$S" shell settings put system screen_off_timeout 2147483647 >/dev/null
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null; sleep 1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null; sleep 1
}
shot_run() {
	# $1 name, $2 extra dev args (always a fresh disposable lane inside), $3 sleep seconds.
	local name="$1" extra="$2" wait_s="${3:-30}"
	local lane="m14e$name"
	adb -s "$S" shell am force-stop "$PKG"
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$extra --fresh --lane $lane --skip-title --devprint\" > files/dev_args.txt'"
	adb -s "$S" logcat -c
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
	sleep "$wait_s"
	wake
	adb -s "$S" exec-out screencap -p > "$FR/$name.png"
	adb -s "$S" logcat -d -s godot:V > "$FR/$name.log"
	adb -s "$S" shell am force-stop "$PKG"
	adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_$lane.json"
	if [ -s "$FR/$name.png" ]; then echo "  shot $name md5 $(md5 -q "$FR/$name.png")"; else echo "  shot $name FAILED"; frc=1; fi
}
wake
# The three defect views, on the deep-link poses the desktop rig uses (DriftIsleActivity
# maps --at/--face through the intent; the pose args ride the dev_args file).
shot_run harbour-noon "--hour 12.0 --at 104,98 --face 118,105" 35
# 55 s: the gull folds and lands 2.5 s after the player stops moving; the walk-in settle
# plus the approach lerp needs the extra time before the cap.
shot_run gull-rest "--hour 12.0 --at 104,98 --face 118,105" 55
shot_run lake-dusk "--hour 19.3 --at 12,110 --face -2,96" 35
for f in "$FR"/harbour-noon.log "$FR"/gull-rest.log "$FR"/lake-dusk.log; do
	if grep -q "GULL built at=" "$f"; then
		echo "  gull builds in $(basename "$f")"
	else
		echo "  gull MISSING in $(basename "$f")"; frc=1
	fi
done

echo "== [6] vault re-check =="
"$HERE/save_vault.sh" check "$V" > "$LOG" 2>&1
if [ $? -eq 0 ]; then
	tail -1 "$LOG"
else
	tail -3 "$LOG"
	echo "  profile drifted; restoring the verified bytes"
	"$HERE/save_vault.sh" restore "$V" > "$LOG" 2>&1
	if [ $? -ne 0 ]; then echo "BATCH STOP: restore failed - do not launch the game before putting $V back"; tail -4 "$LOG"; exit 2; fi
	tail -4 "$LOG"
fi

rc=0
[ "$src" -eq 0 ] || { echo "BATCH: soak did not pass (exit $src)"; rc=1; }
[ "$grc" -eq 0 ] || { echo "BATCH: gate did not pass (exit $grc)"; rc=1; }
[ "$frc" -eq 0 ] || { echo "BATCH: a defect frame failed"; rc=1; }
echo "VAULT $V"
[ $rc -eq 0 ] && echo "M14E BATCH PASSED" || echo "M14E BATCH FAILED"
exit $rc