#!/usr/bin/env bash
# M4 CI entry point (docs/ROADMAP-1.0.md M4, work item 3): every check that does not
# need a tablet, in one command. No ADB, no device, no network, no credentials.
#
#   validate.sh      content validator + string guard + headless world boot
#   tools_selftest.py  measurement-tool self-tests (stub adb, synthetic logs)
#   test.sh          M1 save-integrity suite in a throwaway user dir
#   check_frame.sh   sky gates on the COMMITTED reference frames
#
# The committed frames are the device-free half of the sky gate: they cannot catch a
# regression that only shows on the tablet, but they catch a checker that stopped
# checking and a reference image that quietly changed. Device work stays in
# verify_adhoc.sh. .github/workflows/ci.yml runs this same script once a remote exists;
# there is no remote yet, so nothing runs it automatically (docs/RELEASE.md).
set -u
cd "$(dirname "$0")/.."
mkdir -p build
LOG=build/ci.log
: >"$LOG"
fail=0

step() { # step <name> <command...>
  local name=$1; shift
  echo "---- $name: $*" >>"$LOG"
  if "$@" >>"$LOG" 2>&1; then
    echo "PASS $name"
  else
    echo "FAIL $name  (full log: $LOG)"
    tail -30 "$LOG" | sed 's/^/    /'
    fail=1
  fi
}

# Frames must exist and be tracked, or a deleted frame would pass by never being read.
for f in docs/tablet-night-after.png docs/tablet-gameplay.png; do
  [ -f "$f" ] || { echo "FAIL reference frame missing: $f"; fail=1; }
done

step validate      ./scripts/validate.sh
step selftest      python3 scripts/tools_selftest.py
step save-tests    ./scripts/test.sh
step frame-night   ./scripts/check_frame.sh night docs/tablet-night-after.png
step frame-moon    ./scripts/check_frame.sh moon  docs/tablet-night-after.png
step frame-day     ./scripts/check_frame.sh day   docs/tablet-gameplay.png

grep '^FRAMECHECK' "$LOG" | sed 's/^/  /'
if [ $fail -ne 0 ]; then
  echo "== CI FAILED (device-free checks; log: $LOG)"
  exit 1
fi
echo "CI OK (device-free: validate + string guard + boot, tool self-tests, save tests, sky frames)"