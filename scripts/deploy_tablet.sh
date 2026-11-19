#!/bin/bash
# Install and launch on the tablet, then collect evidence: screenshot + PERF lines.
set -u
cd "$(dirname "$0")/.."
S=${DEVICE:-TABLET_SERIAL}
PKG=${PACKAGE:-com.craftdigital.driftisle}
WAIT=${WAIT:-15}
adb -s "$S" install -r build/game-debug.apk 2>&1 | tail -2
adb -s "$S" shell am force-stop "$PKG" 2>/dev/null || true
adb -s "$S" logcat -c 2>/dev/null || true
adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep "$WAIT"
adb -s "$S" exec-out screencap -p >build/tablet.png
adb -s "$S" logcat -d -s godot:V >build/tablet.log 2>/dev/null
grep -E 'WORLD READY|PERF|SHOT' build/tablet.log | tail -8
echo "SCREENSHOT build/tablet.png ($(sips -g pixelWidth -g pixelHeight build/tablet.png 2>/dev/null | tail -2 | tr -d ' \n'))"