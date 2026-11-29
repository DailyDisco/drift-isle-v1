#!/bin/bash
# M14b: the whole device contract in ONE admitted batch.
#
#   ~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14b_batch.sh
#
# Same shape as scripts/m14_batch.sh (read that one first), with the two differences M14b needs:
# the new graphics must be BUILT and INSTALLED before anything is measured - soak and wade bill the
# installed APK, only the gate builds one itself - and the wade arms run before the soak, because
# "no median or minimum regression" is judged on the same parked spot the pre-graphics baseline used
# (docs/evidence/m14/wade/), on shipping settings.
#
# Order:
#   1. vault the profile (save_vault.sh); stop on any unverifiable byte;
#   2. build the debug APK from the working tree and install it (no pm clear: the profile stays put);
#   3. the 30-minute soak (scripts/soak.sh) on shipping settings - FIRST on purpose: it is the
#      measurement a warm, low tablet invalidates (docs/evidence/m14 run 1), and the battery only
#      falls as the batch runs;
#   4. wade arms (scripts/wade_arms.sh), base vs --wateroff, the same parked spot and hours the
#      pre-graphics baseline used (docs/evidence/m14/wade/) so the regression check is matched;
#   5. the device gate (scripts/verify_adhoc.sh, which does pm clear and restores the saves);
#   6. re-check the vault against step 1, restore and re-verify if anything moved.
#
# Exit: 0 everything passed; 1 a measured half failed; 2 the run could not be made valid.
set -u
cd "$(dirname "$0")/.."
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/m14b}
TS=$(date '+%Y%m%d-%H%M%S')
V=${VAULT:-build/save-vault/m14b-batch-$TS}
mkdir -p "$OUT"
HERE="$(cd "$(dirname "$0")" && pwd)"
LOG=build/m14b-batch-$TS.log

echo "== M14b batch $TS, vault $V, device $S =="
"$HERE/save_vault.sh" backup "$V" > "$LOG" 2>&1
if [ $? -ne 0 ]; then echo "BATCH STOP: save vault failed"; tail -3 "$LOG"; exit 2; fi
tail -3 "$LOG"

echo "== [2] build + install the M14b APK (no pm clear) =="
./scripts/build_android.sh > build/m14b-build.log 2>&1
brc=$?
if [ $brc -ne 0 ]; then echo "BATCH STOP: build failed (exit $brc) see build/m14b-build.log"; tail -3 build/m14b-build.log; exit 2; fi
# The wireless adb link drops mid-transfer (see verify_adhoc.sh's keepalive note), so retry
# once through adb connect before calling it dead. Keep the output: a bare grep hid the reason
# on the first M14b attempt.
adb -s "$S" install -r build/game-debug.apk > build/m14b-install.log 2>&1 \
	|| { adb connect "$S" >/dev/null 2>&1; sleep 2; adb -s "$S" install -r build/game-debug.apk > build/m14b-install.log 2>&1; }
grep -q Success build/m14b-install.log || { echo "BATCH STOP: install failed:"; tail -3 build/m14b-install.log; exit 2; }
echo "  installed $(du -h build/game-debug.apk | cut -f1) md5 $(md5 -q build/game-debug.apk)"

wrc=0
src=0
grc=0
echo "== [3] the 30-minute soak =="
OUT="$OUT" "$HERE/soak.sh" > "$OUT/soak-batch.log" 2>&1
src=$?
tail -6 "$OUT/soak-batch.log" | sed 's/^/  /'
echo "  soak exit $src"

echo "== [4] wade arms (base vs wateroff, REPEATS=${REPEATS:-2} DUR=${DUR:-90}) =="
OUT="$OUT" REPEATS="${REPEATS:-2}" DUR="${DUR:-90}" "$HERE/wade_arms.sh" > "$OUT/wade-batch.log" 2>&1
wrc=$?
tail -6 "$OUT/wade-batch.log" | sed 's/^/  /'
echo "  wade exit $wrc"

echo "== [5] the device gate (pm clear) =="
DEVICE="$S" "$HERE/verify_adhoc.sh" > "$OUT/gate-run.log" 2>&1
grc=$?
tail -3 "$OUT/gate-run.log" | sed 's/^/  /'
echo "  gate exit $grc (full log $OUT/gate-run.log)"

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
[ "$wrc" -eq 0 ] || { echo "BATCH: wade arms did not pass (exit $wrc)"; rc=1; }
[ "$src" -eq 0 ] || { echo "BATCH: soak did not pass (exit $src)"; rc=1; }
[ "$grc" -eq 0 ] || { echo "BATCH: gate did not pass (exit $grc)"; rc=1; }
echo "M14B BATCH DONE (exit $rc)"
exit $rc