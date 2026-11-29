#!/bin/bash
# M14 resume: the whole remaining device contract in ONE admitted batch.
#
#   ~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14_batch.sh
#
# Why one command: the guard admits a batch only while the game is stopped and the tablet is idle, an
# abort used to leave the app running (which then refused every later batch), and the profile must be
# proven intact on both sides of the destructive gate. So the vault, the soak, the gate, the restore and
# the postchecks all travel together, in this order:
#
#   1. vault the profile (scripts/save_vault.sh) and stop on any unverifiable byte;
#   2. SOAK=1: the 30-minute soak (scripts/soak.sh), which takes its own vault and leaves the app stopped
#      with files/dev_args.txt cleared;
#   3. GATE=1: the device gate (scripts/verify_adhoc.sh), which does `pm clear` and restores at its end;
#   4. re-check the vault against the copy taken in step 1, restore and re-verify if anything moved.
#
# Order matters: the soak runs first because it is the measurement that a warm, low battery invalidates,
# while the gate is a pass/fail suite. Both are reported, and either one failing fails the batch.
#
# SOAK=0 or GATE=1 selects one half. Exit: 0 both halves of the contract passed; 1 one of them did not;
# 2 the run could not be made valid (vault, restore).
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/m14}
SOAK=${SOAK:-1}
GATE=${GATE:-1}
TS=$(date '+%Y%m%d-%H%M%S')
V=${VAULT:-build/save-vault/m14-batch-$TS}
mkdir -p "$OUT"

HERE=$(cd "$(dirname "$0")" && pwd)
LOG=build/m14-batch-$TS.log
echo "== M14 batch $TS: soak=$SOAK gate=$GATE, vault $V =="
# Exit statuses are read from the file, never from `script | tail`: a pipeline reports tail's status,
# which is 0 whatever the script did. Two M14 tools shipped that bug before it was caught here.
"$HERE/save_vault.sh" backup "$V" > "$LOG" 2>&1
if [ $? -ne 0 ]; then echo "BATCH STOP: save vault failed"; tail -3 "$LOG"; exit 2; fi
tail -3 "$LOG"

soak_rc=0
gate_rc=0
if [ "$SOAK" = "1" ]; then
	echo "== the 30-minute soak =="
	OUT="$OUT" "$HERE/soak.sh"
	soak_rc=$?
	echo "  soak exit $soak_rc"
fi
if [ "$GATE" = "1" ]; then
	echo "== the device gate (pm clear) =="
	# The gate rescues and restores the saves itself; the vault above is the independent copy that proves
	# it did. Its log is the evidence, so it goes to a tracked path in the evidence directory.
	DEVICE="$S" "$HERE/verify_adhoc.sh" > "$OUT/gate-attempt-$TS.log" 2>&1
	gate_rc=$?
	tail -3 "$OUT/gate-attempt-$TS.log" | sed 's/^/  /'
	echo "  gate exit $gate_rc (full log $OUT/gate-attempt-$TS.log)"
fi

echo "== vault re-check =="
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
[ "$soak_rc" -eq 0 ] || { echo "BATCH: soak did not pass (exit $soak_rc)"; rc=1; }
[ "$gate_rc" -eq 0 ] || { echo "BATCH: gate did not pass (exit $gate_rc)"; rc=1; }
echo "M14 BATCH DONE (exit $rc)"
exit $rc
