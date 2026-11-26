#!/bin/bash
# M1 save-integrity tests (docs/SAVE-FORMAT.md). Headless, no tablet.
#
# Runs game/tools/test_save.gd against the REAL save_service.gd in a throwaway Godot
# user dir: the legacy-adoption case genuinely exercises the player lane, so the run's
# user:// must not be the developer's real save directory - that swap is the whole
# reason a save test is allowed to touch the player lane at all.
#
# The outer half re-checks the log from the outside: every case is counted, and the
# production log lines ("SAVE recovered from backup", the future-schema refusal, the
# .corrupt.* quarantine names) must actually have been printed by the game code -
# a green suite whose recovery path never spoke is worse than a red one.
set -u
cd "$(dirname "$0")/.."
G=${GODOT_BIN:-/opt/homebrew/bin/godot}
mkdir -p build
log=build/test-save.log
u=$(mktemp -d "${TMPDIR:-/tmp}/driftisle-save-test.XXXXXX")
"$G" --headless --path game --user-dir "$u" --script res://tools/test_save.gd >"$log" 2>&1
code=$?
rm -rf "$u"

fails=0
if grep -qE 'SCRIPT ERROR|Parse Error|Cannot open' "$log"; then
	echo "== script errors inside the test run =="
	grep -E 'SCRIPT ERROR|Parse Error|at:' "$log" | head -20
	fails=1
fi
npass=$(grep -c ' result=PASS' "$log" || true)
nfail=$(grep -c ' result=FAIL' "$log" || true)
grep ' result=FAIL' "$log" | sed 's/^/  FAIL /'
[ "$npass" -ge 10 ] || { echo "only $npass cases passed; M1 requires at least 10"; fails=1; }
[ "$nfail" = "0" ] || { echo "$nfail cases failed"; fails=1; }
[ "$code" = "0" ] || { echo "godot exited $code"; fails=1; }
grep -q 'SAVE recovered from backup' "$log" || { echo "recovery never logged its line"; fails=1; }
grep -q 'SAVE refused' "$log" || { echo "the future-schema refusal never logged"; fails=1; }
grep -q 'SAVE preserved as save_selftest.json.*\.corrupt\.' "$log" || { echo "no .corrupt.* quarantine line"; fails=1; }

if [ $fails -ne 0 ]; then
	echo "== SAVE TEST FAILED (log: $log) =="
	exit 1
fi
echo "SAVE TEST OK ($npass cases, user-dir throwaway, log: $log)"
exit 0