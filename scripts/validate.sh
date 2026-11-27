#!/bin/bash
# Validate GDScript by running the content validator headless (fails on parse errors).
set -u
cd "$(dirname "$0")/.."
G=${GODOT_BIN:-/opt/homebrew/bin/godot}
log=build/validate.log
mkdir -p build
"$G" --headless --path game --import >build/import.log 2>&1
if grep -qE 'SCRIPT ERROR|Parse Error|Cannot open' build/import.log; then
  echo "== IMPORT SCRIPT ERRORS =="
  grep -E 'SCRIPT ERROR|Parse Error|at:|ERROR' build/import.log | head -40
  exit 1
fi
"$G" --headless --path game --font-support=disabled --script res://tools/validate_content.gd >"$log" 2>&1
code=$?
if [ $code -ne 0 ] || grep -qE 'SCRIPT ERROR|Parse Error|Cannot open' "$log"; then
  echo "== VALIDATE FAILED (godot exit $code) =="
  cat "$log"
  exit 1
fi
grep -E 'validate_content' "$log"
# A shader that lives inside a .gd string is invisible to both stages above: nothing they run ever boots
# the world scene, so a broken sky shader once passed with "VALIDATE OK" and rendered a black dome on the
# tablet. This stage boots the real scene once on a throwaway lane and fails on any shader or script error.
blog=build/validate-boot.log
"$G" --headless --path game --quit-after 60 -- --fresh --lane validate --skip-title >"$blog" 2>&1
if grep -qE 'SHADER ERROR|SCRIPT ERROR|Parse Error' "$blog"; then
  echo "== BOOT ERRORS (scene assembled, but the engine rejected something it had to draw or run) =="
  grep -E 'SHADER ERROR|SCRIPT ERROR|Parse Error|at: ' "$blog" | head -20
  exit 1
fi
if ! grep -q 'WORLD READY' "$blog"; then
  echo "== BOOT FAILED: no WORLD READY line, so the scene never assembled =="
  tail -20 "$blog"
  exit 1
fi
grep -m1 'WORLD READY' "$blog"
echo "BOOT OK (sky shader compiled, world assembled on lane validate)"
echo "VALIDATE OK"