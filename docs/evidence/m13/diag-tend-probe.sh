#!/bin/bash
# throwaway M13 diagnostic: why does a tend tap open the panel under --ritwalk (gate [25])
# but never from the funnel walk? Two phases, one tablet, guarded by drift-omp-sequence.
set -u
S=${DEVICE:-TABLET_IP:5555}
PKG=com.craftdigital.driftisle
stage() { # stage <args> : mirrors audit_probe.sh devargs - the gate launches skip the title
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1; sleep 1
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$1\" > files/dev_args.txt'" >/dev/null 2>&1
	local want="$1 --skip-title --devprint" got
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$want\" > files/dev_args.txt'" >/dev/null 2>&1
	got=$(adb -s "$S" shell "run-as $PKG cat files/dev_args.txt" 2>/dev/null | tr -d '\r')
	[ "$got" = "$want" ] || { echo "PROBE ABORT: dev_args='$got'"; exit 1; }
}
launch() { # launch <tag>
	adb -s "$S" logcat -c >/dev/null 2>&1
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
	sleep "${LAUNCH_WAIT:-20}"
}
tend_taps() { # tend_taps <tag> : tap the engine's own tend point twice
	local rp; rp=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -o 'RITPROMPT tend=[0-9]*,[0-9]*' | tail -1 | grep -oE '[0-9]+,[0-9]+')
	[ -n "$rp" ] || { echo "PROBE: no RITPROMPT yet"; return 1; }
	echo "PROBE: tapping tend=$rp"
	adb -s "$S" shell input tap ${rp%,*} ${rp#*,} >/dev/null 2>&1; sleep 1.4
	adb -s "$S" shell input tap ${rp%,*} ${rp#*,} >/dev/null 2>&1; sleep 1.4
}
report() { # report <tag>
	echo "== $1: engine saw =="
	adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -aE "RIT near|RIT far|RITPROMPT|RITUAL open|RITPANEL|NPC open|TOUCHLOG press" | tail -14
}
echo "== phase A: gate-style park (--ritwalk), proven tap =="
stage "--ritwalk --fresh --lane probea --hour 12.0 --touchlog"
launch
for i in $(seq 1 60); do adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q 'RITPROMPT tend' && break; sleep 1; done
tend_taps A; report A
echo "== phase B: walked arrival (--at near, walk in), same tap =="
stage "--fresh --lane probeb --hour 10 --touchlog"
launch
for i in $(seq 1 60); do adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q 'WORLD READY' && break; sleep 1; done
sleep 2
# creep toward the pot without world coords: forward until the engine says near
for i in $(seq 1 14); do
	adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q 'RIT near pot' && break
	adb -s "$S" shell input swipe 345 1450 345 1150 1200 >/dev/null 2>&1
	if [ $((i % 3)) -eq 0 ]; then
		if [ $(((i / 3) % 2)) -eq 1 ]; then adb -s "$S" shell input swipe 2000 900 1300 930 800 >/dev/null 2>&1
		else adb -s "$S" shell input swipe 1300 900 2000 930 800 >/dev/null 2>&1; fi
		adb -s "$S" shell input swipe 345 1450 345 1150 700 >/dev/null 2>&1
		if [ $(((i / 3) % 2)) -eq 1 ]; then adb -s "$S" shell input swipe 2000 900 1300 930 800 >/dev/null 2>&1
		else adb -s "$S" shell input swipe 1300 900 2000 930 800 >/dev/null 2>&1; fi
	fi
done
adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -q 'RIT near pot' || echo "PROBE: creep never tripped the ring"
tend_taps B; report B
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
adb -s "$S" shell "run-as $PKG rm -f files/save_probea.json files/save_probea.json.bak files/save_probeb.json files/save_probeb.json.bak files/dev_args.txt" >/dev/null 2>&1
echo "PROBE DONE"
