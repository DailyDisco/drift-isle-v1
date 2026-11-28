#!/usr/bin/env bash
# One-shot M9 rock-leg probe: proves the rock footstep re-anchor on the tablet in
# ~3 minutes without paying for the full 20-minute gate. Same disposable-lane rules
# as the gate: fresh lane, md5-vault every save* first, restore, post-checks.
# Run ONLY through the guard: ~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m9_rock_probe.sh
set -uo pipefail
S=${DEVICE:-TABLET_SERIAL}; PKG=com.craftdigital.driftisle
fail=0; note(){ echo "  $1"; }
command -v adb >/dev/null || { echo "no adb"; exit 2; }
adb -s "$S" get-state >/dev/null 2>&1 || { echo "tablet offline"; exit 2; }
adb -s "$S" shell pidof "$PKG" >/dev/null 2>&1 && { echo "game RUNNING - refusing (never stop a player session)"; exit 2; }
dumpsys_batt=$(adb -s "$S" shell dumpsys battery | grep -m1 level | tr -dc '0-9')
echo "probe start $(date '+%H:%M') battery=${dumpsys_batt}%"

mkdir -p build/save-vault
: > build/save-vault/probe-list.txt
adb -s "$S" shell "run-as $PKG ls files" 2>/dev/null | tr -d '\r' | grep -E '^save.*\.json(\.bak)?$' > build/save-vault/probe-list.txt
while read -r f; do
	[ -n "$f" ] || continue
	if adb -s "$S" exec-out "run-as $PKG cat files/$f" > "build/save-vault/probe-pre-$f" 2>/dev/null; then
		[[ -s "build/save-vault/probe-pre-$f" ]] || { echo "  backup EMPTY: $f - stopping"; exit 2; }
	else
		echo "  backup FAILED: $f - stopping"; exit 2
	fi
done < build/save-vault/probe-list.txt
echo "  backed up $(wc -l < build/save-vault/probe-list.txt | tr -d ' ') save files, md5:"
while read -r f; do
	[ -n "$f" ] || continue
	echo "    $f $(md5 -q "build/save-vault/probe-pre-$f")"
done < build/save-vault/probe-list.txt

# The installed APK must carry THIS world.gd or the probe measures stale code
# (run 1 did exactly that: no rockleg lines existed in the installed build).
./scripts/build_android.sh > build/m9-probe-build.log 2>&1 || { echo "  APK build FAILED (build/m9-probe-build.log)"; exit 2; }
U=$(adb -s "$S" shell pm list users | sed -n 's/.*UserInfo{id=\([0-9]*\).*/\1/p' | head -1)
adb -s "$S" install -r --user "${U:-0}" build/game-debug.apk 2>&1 | grep -q Success || { echo "  install FAILED"; exit 2; }
echo "  APK built + installed ($(du -h build/game-debug.apk | cut -f1))"

L=build/m9_probe.log
devargs() { adb -s "$S" shell am force-stop "$PKG"; adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$1 --skip-title --devprint\" > files/dev_args.txt'"; adb -s "$S" logcat -c; adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1; sleep 20; }
adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; sleep 1
adb -s "$S" logcat -G 16M >/dev/null 2>&1
devargs "--fresh --lane m9probe --hour 12.0 --audio-selftest"
sleep 130
adb -s "$S" logcat -d -s godot:V > "$L" 2>/dev/null
grep -q 'SAVE lane=m9probe' "$L" && note "PASS probe lane m9probe active" || { note "FAIL probe lane line absent"; fail=1; }
grep -q 'AUDSELF begin buses=Master,Music,Ambience,SFX,UI beds=3' "$L" && note "PASS selftest armed" || { note "FAIL selftest not armed"; fail=1; }
grep -E "AUDSELF rockleg|AUDSELF rockprobe|FOOT kind=rock|AUDSELF foot=rock" "$L" | sed 's/^/    /'
RPLAYS=$(grep -o 'AUDSELF foot=rock plays=[0-9]*' "$L" | tail -1 | grep -o '[0-9]*$')
[ "${RPLAYS:-0}" -ge 2 ] && note "PASS rock footfalls audible on the tablet (plays=$RPLAYS)" || { note "FAIL rock plays=${RPLAYS:-none}"; fail=1; }
grep -q 'AUDSELF done' "$L" && note "done line: $(grep 'AUDSELF done' "$L" | tail -1 | sed 's/.*: //')" || note "note: selftest did not reach done in the window"

adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG rm -f files/save_m9probe.json files/save_m9probe.json.bak files/dev_args.txt" >/dev/null 2>&1
# Post-checks: every saved byte returns exactly as found.
while read -r f; do
	[ -n "$f" ] || continue
	adb -s "$S" exec-out "run-as $PKG cat files/$f" 2>/dev/null > /tmp/m9probe-post.bin
	if [ ! -s "/tmp/m9probe-post.bin" ] && [ ! -s "build/save-vault/probe-pre-$f" ]; then continue; fi
	if cmp -s /tmp/m9probe-post.bin "build/save-vault/probe-pre-$f"; then
		note "PASS $f unchanged"
	else
		echo "  restoring $f"
		adb -s "$S" push "build/save-vault/probe-pre-$f" /data/local/tmp/probe-restore >/dev/null 2>&1
		adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && cp /data/local/tmp/probe-restore files/$f'" || { note "FAIL restore $f"; fail=1; }
		adb -s "$S" exec-out "run-as $PKG cat files/$f" 2>/dev/null > /tmp/m9probe-post.bin
		cmp -s /tmp/m9probe-post.bin "build/save-vault/probe-pre-$f" && note "PASS $f restored" || { note "FAIL $f still differs"; fail=1; }
	fi
done < build/save-vault/probe-list.txt
adb -s "$S" shell rm -f /data/local/tmp/probe-restore >/dev/null 2>&1
rm -f /tmp/m9probe-post.bin
[ "$fail" -eq 0 ] && echo "ROCK PROBE PASSED" || echo "ROCK PROBE FAILED"
exit "$fail"