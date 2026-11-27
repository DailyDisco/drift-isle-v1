#!/usr/bin/env bash
# Phase 3 two-finger probe runner.
#
# Why this exists next to scripts/touch2_probe.py: the Android 16 policy on the tablet closed
# /dev/input/* to the shell user (getevent: "could not open ... Permission denied"), which kills
# the sendevent path. scripts/touch2.java injects the same two-finger gesture through the OS's
# own InputManager instead - adb shell holds INJECT_EVENTS, so no root is needed - and the
# verdict still comes from the engine's own --touchlog lines, never from the injector.
#
#   DEVICE=TABLET_SERIAL TARGET-ish:  ./scripts/touch2_p3_run.sh jump            # today's build
#                                ./scripts/touch2_p3_run.sh jump --hudpass   # the fix armed
#
# Named targets (panel px, from the game's own UPOINT lines): jump 2642,1575  journal 1656,1575
# settings 2290,1575  open 2000,900 (camera half, nothing over it)  preview 2700,240 (atlas panel).
# "x,y" also works. M5 adds `talk`: the target comes from the engine's own live TALKPOINT line
# (the button only exists near a resident), the run stages one with EXTRA="--npc 0", and the
# verdict is the conversation opening and advancing, not just a press. Finger A always parks at
# 345,1450, the move-half point every scripted walk in this repo already uses. The run is on a
# disposable lane and asserts the player save is byte-identical across it.
set -u
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
LANE=${LANE:-touch2}
T=${1:?usage: touch2_p3_run.sh TARGET [EXTRA]}
EXTRA=${2:-${EXTRA:-}}
OUT=${OUT:-docs/evidence/polish/touch2p3}
WAIT=${WAIT:-25}
case "$T" in
  jump)    TX=2642; TY=1575 ;;
  journal) TX=1656; TY=1575 ;;
  settings)TX=2290; TY=1575 ;;
  open)    TX=2000; TY=900  ;;
  preview) TX=2700; TY=240  ;;
  talk)    TX="";  TY=""    ;;   # from the engine's TALKPOINT line after launch (M5)
  *)       TX=${T%%,*}; TY=${T##*,} ;;
esac
if [ "$T" = talk ]; then
  # A tap, not a drag: DRAG=0 releases inside the Button, and ASHIFT pushes finger A off the
  # stick centre to the scripted walk (ui_move 0.78: 0.78 x joy_r 78 x scale 2.3 = 140 panel px)
  # while finger B is held down - the release lands mid-walk, stick still held.
  DRAG=${DRAG:-0}; ASHIFT=${ASHIFT:-140}
fi
mkdir -p "$OUT"
md5pre=$(adb -s "$S" exec-out run-as "$PKG" cat files/save_player.json | md5)
adb -s "$S" shell am force-stop "$PKG"; sleep 1
ARGS="--fresh --lane $LANE --hour 10 --touchlog $EXTRA"
adb -s "$S" shell "run-as $PKG sh -c 'echo \"$ARGS\" > files/dev_args.txt'"
adb -s "$S" shell logcat -c
adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
echo "RUN lane=$LANE args='$ARGS' target=($TX,$TY)"
sleep "$WAIT"
if ! adb -s "$S" shell dumpsys power | grep -q mWakefulness=Awake; then
  adb -s "$S" shell input keyevent KEYCODE_WAKEUP
  adb -s "$S" shell wm dismiss-keyguard
  sleep 4
fi
if [ "$T" = talk ]; then
  # The engine reports where the TALK pill actually landed while the staged resident is in
  # earshot; aim at its own words, never at a remembered coordinate.
  PRE="$OUT/engine-${NAME:-talk}-pre.log"
  adb -s "$S" shell "logcat -d -s godot:V" > "$PRE"
  TP=$(grep -o 'TALKPOINT [0-9]* [0-9]*' "$PRE" | tail -1)
  TX=$(echo "$TP" | awk '{print $2}'); TY=$(echo "$TP" | awk '{print $3}')
  [ -n "${TX:-}" ] || { echo "RUN FAIL: engine never reported the TALK button - resident staged? (EXTRA=\"--npc 0\")"; exit 2; }
  echo "RUN talk target from engine TALKPOINT line: $TX,$TY"
fi
adb -s "$S" shell "CLASSPATH=/data/local/tmp/touch2.jar app_process / touch2 345 1450 $TX $TY ${DRAG:-320} 8 3 80 $((345 + ${ASHIFT:-0})) 1450"
sleep 1
LOG="$OUT/engine-${NAME:-$T}${EXTRA:+-}${EXTRA#--}.log"
adb -s "$S" shell "logcat -d -s godot:V" > "$LOG"
md5post=$(adb -s "$S" exec-out run-as "$PKG" cat files/save_player.json | md5)
adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG sh -c 'rm -f files/dev_args.txt'"
batt=$(adb -s "$S" shell "dumpsys battery | grep -m1 'level:'" | tr -cd '0-9')
echo "RUN battery=$batt tablet idle: game stopped, dev_args removed"
grep -E "TOUCHLOG|SAVE lane=|AB hudpass|TALK press|NPC open|NPC line" "$LOG" | sed -E 's/^[[:space:]]*[IVWD]\/godot[^:]*:[[:space:]]*//'
presses=$(grep -c "TOUCHLOG press" "$LOG"); camdrags=$(grep -c "TOUCHLOG camdrag" "$LOG")
laned=$(grep -c "SAVE lane=$LANE" "$LOG")
echo "RUN target=$T extra='$EXTRA' presses=$presses camdrags=$camdrags lane_proven=$laned"
if [ "$md5pre" = "$md5post" ]; then echo "RUN save md5 $md5pre unchanged"; else
  echo "RUN save md5 $md5pre -> $md5post CHANGED - STOP"; exit 1; fi
[ "$laned" -ge 1 ] || { echo "RUN FAIL: engine never reported the lane"; exit 1; }
[ "$presses" -ge 1 ] || { echo "RUN VERDICT: pad received NO touch at $T"; exit 3; }
if grep "TOUCHLOG press" "$LOG" | awk '{for(i=1;i<=NF;i++) if($i ~ /^cam=/){sub("cam=","",$i); if($i!=-1) exit 1}}'; then
  echo "RUN VERDICT: DEAD BOX - touches seen but assigned to neither finger at $T"; exit 5
fi
if [ "$T" = talk ]; then
  # M5 verdict: the dialogue outcome, not the input event. The held walk finger is proven by
  # the TOUCHLOG walk line in the log above; the conversation is the whole point here.
  if grep -q "NPC open res_" "$LOG" && grep -q "NPC line res_" "$LOG"; then
    echo "RUN VERDICT: TWO-FINGER TALK WORKS - conversation opened and advanced under a held stick"
    exit 0
  fi
  echo "RUN VERDICT: press seen but dialogue incomplete (opens=$(grep -c 'NPC open res_' "$LOG") advances=$(grep -c 'NPC line res_' "$LOG"))"; exit 6
fi
if [ "$camdrags" -ge 1 ]; then echo "RUN VERDICT: INPUT WORKS at $T (look finger accepted, yaw moved)"; exit 0; fi
echo "RUN VERDICT: look finger accepted at $T but no yaw change"; exit 4