#!/usr/bin/env bash
# Phase 3 row 2: run the in-engine --vramreport on the tablet and keep the evidence.
# Same discipline as touch2_p3_run.sh: disposable lane, save byte-invariance asserted,
# dev_args removed and game stopped on the way out, battery reported.
#   DEVICE=TABLET_SERIAL ./scripts/vramreport_run.sh arm0 ""            # baseline
#   DEVICE=TABLET_SERIAL ./scripts/vramreport_run.sh arm1 "--feel"      # switch armed
set -u
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
LABEL=${1:?usage: vramreport_run.sh LABEL [EXTRA]}
EXTRA=${2:-}
LANE=${LANE:-ft}
OUT=${OUT:-docs/evidence/polish/feel}
WAIT=${WAIT:-40}
mkdir -p "$OUT"
md5pre=$(adb -s "$S" exec-out run-as "$PKG" cat files/save_player.json | md5)
adb -s "$S" shell am force-stop "$PKG"; sleep 1
ARGS="--fresh --lane $LANE --skip-title --vramreport $EXTRA"
adb -s "$S" shell "run-as $PKG sh -c 'echo \"$ARGS --devprint\" > files/dev_args.txt'"
adb -s "$S" shell logcat -c
adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
sleep "$WAIT"
adb -s "$S" logcat -d -s godot | grep -E "AB |VRAM |FT |FEELTEST|SAVE lane|WORLD READY|DEVARGS|PERF fps|ERROR" > "$OUT/$LABEL.log"
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt"
md5post=$(adb -s "$S" exec-out run-as "$PKG" cat files/save_player.json | md5)
BAT=$(adb -s "$S" shell "dumpsys battery | grep -m1 level" | tr -d '\r')
echo "== $LABEL args='$ARGS' $BAT"
grep -E "VRAM |AB vram|SAVE lane" "$OUT/$LABEL.log" || echo "NO VRAM LINES"
if [ "$md5pre" = "$md5post" ]; then LINE="SAVE INVARIANT ($md5pre)"; else LINE="SAVE CHANGED pre=$md5pre post=$md5post"; fi
echo "$LINE" >> "$OUT/$LABEL.log"   # keep the evidence file self-contained
echo "$LINE"