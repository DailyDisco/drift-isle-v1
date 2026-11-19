#!/bin/bash
# Build a debug APK for the tablet via Godot's Gradle build. Env: JAVA_HOME + ANDROID_HOME.
set -u
cd "$(dirname "$0")/.."
G=${GODOT_BIN:-/opt/homebrew/bin/godot}

# An export never failed on a broken script, so a build with parse errors used to ship
# happily and only show up as a black screen and 90 script errors a second on the tablet.
# Validate first; nothing is exported from a tree that does not validate.
if ! ./scripts/validate.sh >/dev/null 2>&1; then
  echo "ABORT: validate.sh failed; refusing to export a broken build"
  ./scripts/validate.sh 2>&1 | head -12
  exit 1
fi
export JAVA_HOME=${JAVA_HOME:-/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home}
export ANDROID_HOME=${ANDROID_HOME:-$HOME/Library/Android/sdk}
export ANDROID_SDK_ROOT="$ANDROID_HOME"
mkdir -p build
"$G" --headless --path game --import >build/import.log 2>&1 || { echo "IMPORT FAILED"; tail -20 build/import.log; exit 1; }
"$G" --headless --path game --export-debug Android "$PWD/build/game-debug.apk" >build/export.log 2>&1
code=$?
if [ $code -ne 0 ] || [ ! -f build/game-debug.apk ]; then
  echo "EXPORT FAILED (exit $code)"
  grep -vE '^\s*$' build/export.log | tail -40
  exit 1
fi
ls -la build/game-debug.apk
echo "BUILD OK"