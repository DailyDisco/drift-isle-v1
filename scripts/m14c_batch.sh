#!/bin/bash
# M14c: the device contract in ONE admitted batch.
#
#   ~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14c_batch.sh
#
# Same shape as scripts/m14b_batch.sh (read that one first). Order:
#   1. vault the profile (save_vault.sh); stop on any unverifiable byte;
#   2. build the debug APK from the working tree and install it (no pm clear: the profile stays put);
#   3. the 30-minute soak (scripts/soak.sh) on shipping settings - FIRST on purpose: it is the
#      measurement a warm, low tablet invalidates, and the battery only falls as the batch runs;
#   4. the device gate (scripts/verify_adhoc.sh, which does pm clear and restores the saves);
#   5. the carried-save coordinate probe: the player's real save is COPIED into a disposable lane on
#      device (never opened in place) and loaded with --footprints, which prints the loaded player
#      position, the terrain height there, and whether it falls inside a hero building's footprint.
#      The real file is proven untouched by step 6;
#   6. re-check the vault against step 1, restore and re-verify if anything moved.
#
# Exit: 0 everything passed; 1 a measured leg failed; 2 the run could not be made valid.
set -u
cd "$(dirname "$0")/.."
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/m14c}
TS=$(date '+%Y%m%d-%H%M%S')
V=${VAULT:-build/save-vault/m14c-batch-$TS}
mkdir -p "$OUT"
HERE="$(cd "$(dirname "$0")" && pwd)"
LOG=build/m14c-batch-$TS.log

echo "== M14c batch $TS, vault $V, device $S =="
"$HERE/save_vault.sh" backup "$V" > "$LOG" 2>&1
if [ $? -ne 0 ]; then echo "BATCH STOP: save vault failed"; tail -3 "$LOG"; exit 2; fi
tail -3 "$LOG"

echo "== [2] build + install the M14c APK (no pm clear) =="
./scripts/build_android.sh > build/m14c-build.log 2>&1
brc=$?
if [ $brc -ne 0 ]; then echo "BATCH STOP: build failed (exit $brc) see build/m14c-build.log"; tail -3 build/m14c-build.log; exit 2; fi
# The wireless adb link drops mid-transfer (see verify_adhoc.sh's keepalive note), so retry once
# through adb connect before calling it dead.
adb -s "$S" install -r build/game-debug.apk > build/m14c-install.log 2>&1 \
	|| { adb connect "$S" >/dev/null 2>&1; sleep 2; adb -s "$S" install -r build/game-debug.apk > build/m14c-install.log 2>&1; }
grep -q Success build/m14c-install.log || { echo "BATCH STOP: install failed:"; tail -3 build/m14c-install.log; exit 2; }
echo "  installed $(du -h build/game-debug.apk | cut -f1) md5 $(md5 -q build/game-debug.apk)"

src=0
grc=0
crc=0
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

echo "== [5] carried-save coordinate probe (real save copied into a disposable lane) =="
FP=build/m14c-footprints.log
: > "$FP"
if ! adb -s "$S" shell "run-as $PKG sh -c 'cd files && cp save_player.json save_m14cload.json'" > "$FP" 2>&1; then
	echo "  probe STOP: could not copy the player save into the lane (nothing opened in place)"
	crc=2
else
	adb -s "$S" shell "run-as $PKG sh -c 'cd files && md5sum save_player.json save_m14cload.json'" >> "$FP" 2>&1
	adb -s "$S" shell am force-stop "$PKG" >> "$FP" 2>&1
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && printf \"--lane m14cload --skip-title --footprints\n\" > files/dev_args.txt'" >> "$FP" 2>&1
	adb -s "$S" logcat -c >> "$FP" 2>&1
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >> "$FP" 2>&1
	sleep 30
	adb -s "$S" logcat -d >> "$FP" 2>&1
	adb -s "$S" exec-out screencap -p > "$OUT/footprints-relaunch.png" 2>/dev/null
	adb -s "$S" shell am force-stop "$PKG" >> "$FP" 2>&1
	adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt files/save_m14cload.json" >> "$FP" 2>&1
	if adb -s "$S" shell "run-as $PKG ls files/save_m14cload.json" >/dev/null 2>&1; then
		echo "  probe: the disposable lane file survived cleanup"
		crc=2
	fi
	FPG=$(grep -o 'FOOTPRINT player=.*' "$FP" | tail -1)
	echo "  $FPG"
case "$FPG" in
	*inside=none*) : ;;
	*) echo "  probe FAIL: no inside=none verdict (see $FP)"; crc=1 ;;
esac
fi
grep -c 'FOOTPRINT ' "$FP" >/dev/null 2>&1 || crc=1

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
[ "$crc" -eq 0 ] || { echo "BATCH: coordinate probe did not pass (exit $crc)"; rc=1; }
echo "M14C BATCH DONE (exit $rc)"
exit $rc
