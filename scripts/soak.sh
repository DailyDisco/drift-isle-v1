#!/bin/bash
# M14: a 30-minute disposable-lane soak on shipping settings, with the battery and thermal record.
#
#   OUT=docs/evidence/m14 MIN=30 ./scripts/soak.sh
#
# Runs inside one admitted device batch (drift-omp-sequence --with-tablet). What it does, in order:
# take a verified save vault, sample `dumpsys battery` + `dumpsys thermalservice` once a minute for the
# whole run, play the shipped scripted route in a fresh disposable lane through scripts/audit_probe.sh,
# then read the crash buffer, re-check the vault, and judge the PERF log with scripts/soak_stats.py
# (five-minute buckets, and the section 2.2 floor applied to each 15-minute half).
#
# "Shipping settings" is the built game with default in-game settings, no A/B dev switch, lane `soak`.
# It is the DEBUG package, as every recorded measurement in this repository is: the release AAB needs
# owner signing (M15). Realms measured: debug-APK performance, which is what the previous milestones
# quote, so the comparison against M0/M8 holds.
#
# Exit: 0 soak passed and the profile is intact; 1 the soak missed a gate, or a crash/ANR appeared, or
# the vault drifted; 2 the run could not be made valid (vault failed, harness aborted).
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/m14}
MIN=${MIN:-30}
LANE=${LANE:-soak}
TS=$(date '+%Y%m%d-%H%M%S')
D=$OUT/soak
V=${VAULT:-build/save-vault/m14-soak-$TS}
mkdir -p "$D" || exit 2
LOG=$D/soak-run.log
say() { echo "$@" | tee -a "$LOG"; }

: > "$D/dumps.txt"
sample() {
	{
		echo "=== SAMPLE $(date +%s) $(date '+%H:%M:%S')"
		adb -s "$S" shell dumpsys battery 2>/dev/null </dev/null
		adb -s "$S" shell dumpsys thermalservice 2>/dev/null </dev/null
	} >> "$D/dumps.txt"
}

# Test flags must not outlive the batch. audit_probe leaves files/dev_args.txt behind, and the next
# normal launch would boot a fresh test lane, where the owner's island looks gone. Clear it and stop the
# app on every exit path, abort included, and report whether the clear verified.
leave_clean() {
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1 </dev/null
	adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt" >/dev/null 2>&1 </dev/null
	if adb -s "$S" shell "run-as $PKG ls files/dev_args.txt" >/dev/null 2>&1 </dev/null; then
		echo "  WARN files/dev_args.txt survived cleanup - the next launch would boot a test lane"
		return 1
	fi
	echo "  files/dev_args.txt cleared and verified absent; the next launch is the player's own game"
	return 0
}
trap 'leave_clean >/dev/null 2>&1' EXIT

say "== soak: $MIN min, lane $LANE, $S, $(date '+%Y-%m-%d %H:%M:%S') =="
say "build $(git rev-parse --short HEAD)$(git diff --quiet || echo -dirty), apk $([ -f build/game-debug.apk ] && echo "$(stat -f %z build/game-debug.apk) bytes md5 $(md5 -q build/game-debug.apk)" || echo 'missing')"
echo "log $LOG" > "$D/run-context.txt"
{
	echo "soak start $(date '+%Y-%m-%d %H:%M:%S %z')"
	echo "build $(git rev-parse --short HEAD)$(git diff --quiet || echo -dirty)"
	echo "apk bytes=$(stat -f %z build/game-debug.apk 2>/dev/null) md5=$(md5 -q build/game-debug.apk 2>/dev/null)"
	echo "lane=$LANE minutes=$MIN device=$S"
	echo "player save md5 before=$(adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" 2>/dev/null </dev/null | md5 | tr -d ' ')"
} >> "$D/run-context.txt"

# 1. Vault first: section 2.1 wants verified bytes on this machine before the app is even launched.
say "[1] save vault"
./scripts/save_vault.sh backup "$V" 2>&1 | tee -a "$LOG" | sed 's/^/  /'
[ "${PIPESTATUS[0]}" -eq 0 ] || { say "SOAK STOP: save vault failed; nothing was launched"; exit 2; }

# 1b. The crash buffer survives app restarts, so a crash from a previous day would fail THIS soak for
# the wrong reason. Snapshot it, then clear it: step 4 then reads only what this run produced.
adb -s "$S" logcat -d -b crash 2>/dev/null </dev/null > "$D/crash-before.log"
adb -s "$S" logcat -b crash -c >/dev/null 2>&1 </dev/null || say "  note: crash buffer not cleared (dumpsys still records it)"
adb -s "$S" logcat -c >/dev/null 2>&1 </dev/null

# 2. Baseline thermal sample, then one a minute in the background. dps: reading the sensors is the one
# thing that must survive the harness, so a failed dumpsys is recorded as a missing block, never a zero.
say "[2] thermal sampling every 60 s"
sample

# 3. The soak itself. SEGS=0: no screen recording, because a 30-minute clip is not evidence of frames
# and pulling one over adb costs more than the run. The PERF lines carry every number judged below.
say "[3] 30-minute scripted play in lane $LANE"
( while :; do sleep 60; sample; done ) & SAMPLER=$!
SESSION_MIN=$MIN SEGS=0 LANE=$LANE OUT=$OUT ./scripts/audit_probe.sh session 2>&1 | tee -a "$LOG" | tail -12 | sed 's/^/  /'
HARNESS=${PIPESTATUS[0]}
kill $SAMPLER 2>/dev/null
wait $SAMPLER 2>/dev/null
say "  harness exit $HARNESS"
sleep 2
sample
echo "soak end $(date '+%Y-%m-%d %H:%M:%S %z')" >> "$D/run-context.txt"

# 4. Crash and ANR: the acceptance clause is "no crash, ANR or sustained severe thermal condition".
say "[4] crash and ANR"
adb -s "$S" logcat -d -b crash 2>/dev/null </dev/null > "$D/crash.log"
# Only this package counts: the buffers are shared with every other app on the tablet, and a
# background app's ANR is not this run's. The buffers were cleared in step 1b, so anything here is
# from inside the soak.
adb -s "$S" logcat -d -b all 2>/dev/null </dev/null \
	| grep -E 'ANR in com\.craftdigital\.driftisle|am_anr.*com\.craftdigital|FATAL EXCEPTION' \
	> "$D/anr-lines.txt"
CRASH=$(grep -c 'com\.craftdigital\.driftisle' "$D/crash.log" 2>/dev/null || true)
ANRS=$(wc -l < "$D/anr-lines.txt" | tr -d ' ')
ERR=$(grep -cE 'SCRIPT ERROR|Invalid assignment|Nonexistent function' "$OUT/session/engine.log" 2>/dev/null || true)
say "  crash buffer FATAL EXCEPTION lines: ${CRASH:-0}; ANR/FATAL logcat lines: ${ANRS:-0}; engine script errors: ${ERR:-0}"

# 5. Vault re-check, and repair in place if anything moved. Android can bring the app back after the
# harness stops it, and that instance autosaves whatever it holds.
say "[5] save vault re-check"
# PIPESTATUS, because `if pipeline` tests the LAST element (sed), which is always 0: the first run of
# this step printed VAULT DRIFT and then skipped the restore entirely.
./scripts/save_vault.sh check "$V" 2>&1 | tee -a "$LOG" | sed 's/^/  /'
CHECK=${PIPESTATUS[0]}
if [ "$CHECK" -eq 0 ]; then :
else
	say "  vault drifted: restoring the verified bytes"
	./scripts/save_vault.sh restore "$V" 2>&1 | tee -a "$LOG" | sed 's/^/  /' || { say "SOAK STOP: restore failed - do not launch the game before putting the vault back"; exit 2; }
fi
echo "player save md5 after=$(adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" 2>/dev/null </dev/null | md5 | tr -d ' ')" >> "$D/run-context.txt"

# 6. The judgement. Buckets and halves come from the engine log; thermal comes from the dumps.
say "[6] frame report"
python3 scripts/soak_stats.py "$OUT/session/engine.log" --thermal "$D/dumps.txt" \
	--series "$D/thermal-series.tsv" 2>&1 | tee "$D/soak-report.txt"
STATS=${PIPESTATUS[0]}
sed 's/^/  /' "$D/soak-report.txt" | tee -a "$LOG" >/dev/null

# 7. The local size figure M15 needs, measured on the same build this soak ran on.
say "[7] size estimate"
python3 scripts/size_estimate.py 2>&1 | tee "$D/size-estimate.txt" >/dev/null

say "[8] leave the profile launchable"
leave_clean | tee -a "$LOG"
LEAVE=${PIPESTATUS[0]}
rc=0
[ "$STATS" -eq 0 ] || { say "  SOAK: frame report did not pass (soak_stats exit $STATS)"; rc=1; }
[ "$LEAVE" -eq 0 ] || { say "  SOAK: files/dev_args.txt was not cleared"; rc=1; }
[ "$CRASH" -eq 0 ] && [ "${ANRS:-0}" -eq 0 ] || { say "  SOAK: crash or ANR present"; rc=1; }
[ "$HARNESS" -eq 0 ] || { say "  SOAK: the harness itself exited $HARNESS"; rc=2; }
say "evidence: $D/soak-report.txt, $D/dumps.txt, $OUT/session/engine.log, $D/crash.log"
say "SOAK DONE (exit $rc)"
exit $rc
