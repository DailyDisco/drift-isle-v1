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
echo "VALIDATE OK"