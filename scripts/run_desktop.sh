#!/bin/bash
# Run the game on the Mac windowed (WASD + mouse, F5 saves).
# SNAPSHOT=1 [WAIT=8] runs headless-ish: launches, waits, kills, copies the in-game screenshot.
set -u
cd "$(dirname "$0")/.."
G=${GODOT_BIN:-/opt/homebrew/bin/godot}
userdir="$PWD/build/godot-user"
mkdir -p build "$userdir"
if [ "${SNAPSHOT:-0}" = "1" ]; then
  rm -f "$userdir/shot.png"
  "$G" --path game --font-support=disabled --user-dir "$userdir" -- ${EXTRA:---shot} >build/run.log 2>&1 &
  pid=$!
  sleep "${WAIT:-12}"
  kill $pid 2>/dev/null || true
  wait $pid 2>/dev/null || true
  if [ -f "$userdir/shot.png" ]; then
    cp "$userdir/shot.png" build/shot.png
    echo "SHOT=build/shot.png"
  else
    echo "SHOT=none"
  fi
  tail -5 build/run.log
else
  exec "$G" --path game --font-support=disabled --user-dir "$userdir"
fi