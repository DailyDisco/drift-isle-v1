#!/bin/bash
# Run the game on the Mac windowed (WASD + mouse, F5 saves).
# SNAPSHOT=1 [WAIT=8] runs headless-ish: launches, waits, kills, copies the in-game screenshot.
set -u
cd "$(dirname "$0")/.."
G=${GODOT_BIN:-/opt/homebrew/bin/godot}
userdir="$PWD/build/godot-user"
mkdir -p build "$userdir"
if [ "${SNAPSHOT:-0}" = "1" ]; then
  # A scripted snapshot run is a TEST lane by definition: never write the lane the player
  # or a human debug session uses. DRIFT_SAVE isolates the save file (see save_service.gd);
  # without this line three agents snapshotting at once would share one save.
  export DRIFT_SAVE="${DRIFT_SAVE:-dev}"
  shotsrc="$userdir/Drift Isle/shot.png"
  # The SHOTSAVED path (app_userdata) is where the game actually writes; it must be purged
  # too or a failed run silently re-ships the previous run's pixels.
  rm -f "$shotsrc" "$userdir/shot.png" "$HOME/Library/Application Support/Godot/app_userdata/Drift Isle/shot.png"
  "$G" --path game --font-support=disabled --user-dir "$userdir" -- ${EXTRA:---shot} >build/run.log 2>&1 &
  pid=$!
  sleep "${WAIT:-12}"
  kill $pid 2>/dev/null || true
  wait $pid 2>/dev/null || true
  # Godot resolves user:// from its own app-data dir, so trust the path the game printed.
  printed=$(grep -o 'SHOTSAVED .*' build/run.log | tail -1 | sed 's/^SHOTSAVED //; s/ err=.*$//')
  if [ -n "$printed" ] && [ -f "$printed" ]; then shotsrc="$printed"; fi
  if [ ! -f "$shotsrc" ] && [ -f "$userdir/shot.png" ]; then shotsrc="$userdir/shot.png"; fi
  if [ -f "$shotsrc" ]; then
    cp "$shotsrc" build/shot.png
    echo "SHOT=build/shot.png"
  else
    echo "SHOT=none"
  fi
  tail -5 build/run.log
else
  exec "$G" --path game --font-support=disabled --user-dir "$userdir"
fi