#!/bin/bash
# M14d: the device contract in ONE admitted batch (rank 5, sky and UI polish).
#
#   ~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14d_batch.sh
#
# Same shape as scripts/m14c_batch.sh (read that one first). Order:
#   1. vault the profile (save_vault.sh); stop on any unverifiable byte;
#   2. build the debug APK from the working tree and install it (no pm clear);
#   3. the 30-minute soak (scripts/soak.sh) on shipping settings - FIRST on purpose;
#   4. the device gate (scripts/verify_adhoc.sh, which does pm clear and restores the saves);
#   5. the rank-5 device frames: sky dusk, journal, dialogue, minimap - each launched on a
#      disposable lane through the shipped dev entry points, screencapped, plus the --hudfit
#      audit line at default and LARGE text (panel px are native, so the overlap proof is
#      measured on the real panel);
#   6. re-check the vault against step 1, restore and re-verify if anything moved.
#
# Exit: 0 everything passed; 1 a measured leg failed; 2 the run could not be made valid.
set -u
cd "$(dirname "$0")/.."
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/m14d}
TS=$(date '+%Y%m%d-%H%M%S')
V=${VAULT:-build/save-vault/m14d-batch-$TS}
mkdir -p "$OUT"
HERE="$(cd "$(dirname "$0")" && pwd)"
LOG=build/m14d-batch-$TS.log

echo "== M14d batch $TS, vault $V, device $S =="
"$HERE/save_vault.sh" backup "$V" > "$LOG" 2>&1
if [ $? -ne 0 ]; then echo "BATCH STOP: save vault failed"; tail -3 "$LOG"; exit 2; fi
tail -3 "$LOG"

echo "== [2] build + install the M14d APK (no pm clear) =="
./scripts/build_android.sh > build/m14d-build.log 2>&1
brc=$?
if [ $brc -ne 0 ]; then echo "BATCH STOP: build failed (exit $brc) see build/m14d-build.log"; tail -3 build/m14d-build.log; exit 2; fi
adb -s "$S" install -r build/game-debug.apk > build/m14d-install.log 2>&1 \
	|| { adb connect "$S" >/dev/null 2>&1; sleep 2; adb -s "$S" install -r build/game-debug.apk > build/m14d-install.log 2>&1; }
grep -q Success build/m14d-install.log || { echo "BATCH STOP: install failed:"; tail -3 build/m14d-install.log; exit 2; }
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

echo "== [5] rank-5 device frames + hudfit audit (disposable lanes) =="
FR="$OUT/tablet"
mkdir -p "$FR"
wake() {
	adb -s "$S" shell settings put system screen_off_timeout 2147483647 >/dev/null
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null; sleep 1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null; sleep 1
}
shot_run() {
	# $1 name, $2 extra dev args (always a fresh disposable lane inside).
	local name="$1" extra="$2"
	local lane="m14d$name"
	adb -s "$S" shell am force-stop "$PKG"
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$extra --fresh --lane $lane --skip-title --devprint\" > files/dev_args.txt'"
	adb -s "$S" logcat -c
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
	sleep 30
	wake
	adb -s "$S" exec-out screencap -p > "$FR/$name.png"
	adb -s "$S" logcat -d -s godot:V > "$FR/$name.log"
	adb -s "$S" shell am force-stop "$PKG"
	adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_$lane.json"
	if [ -s "$FR/$name.png" ]; then echo "  shot $name md5 $(md5 -q "$FR/$name.png")"; else echo "  shot $name FAILED"; frc=1; fi
}
wake
shot_run sky-dusk "--hour 18.9"
shot_run panel-journal "--hour 12.0 --meetall --journal"
shot_run panel-dialogue "--hour 12.0 --npc 0 --talk"
shot_run panel-minimap "--hour 12.0 --mapopen"
shot_run hudfit "--hour 12.0 --npc 0 --hudfit"
shot_run hudfit-large "--hour 12.0 --npc 0 --hudfit --textscale 1.18"
grep -h "^HUDFIT rects" "$FR"/hudfit*.log > "$FR/hudfit-verdicts.txt" || true
grep -h "JOURNALFIT" "$FR/panel-journal.log" >> "$FR/hudfit-verdicts.txt" || true
if grep -q "JOURNALFIT .* over=0 hscroll=0" "$FR/panel-journal.log"; then
	echo "  journal fit OK: $(grep -m1 'JOURNALFIT' "$FR/panel-journal.log")"
else
	echo "  journal fit FAIL: $(grep -m1 'JOURNALFIT' "$FR/panel-journal.log" || echo no-line)"
	frc=1
fi
for f in "$FR"/hudfit.log "$FR"/hudfit-large.log; do
	if grep -q "HUDFIT rects=.* bad=0" "$f"; then
		echo "  hudfit OK: $(grep -m1 'HUDFIT rects' "$f")"
	else
		echo "  hudfit FAIL on $(basename "$f"): $(grep -m1 'HUDFIT' "$f" || echo no-line)"
		frc=1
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
[ "$frc" -eq 0 ] || { echo "BATCH: rank-5 frames or hudfit did not pass (exit $frc)"; rc=1; }
echo "M14D BATCH DONE (exit $rc)"
exit $rc