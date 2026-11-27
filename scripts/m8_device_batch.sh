#!/bin/bash
# M8 device batch: ONE guarded batch doing independent save backup -> gate ->
# VRAM report -> three-aspect wm size frames -> 15-min perf session -> restore
# and postchecks, in this order, in one process. Designed to run inside
# ~/.local/bin/drift-omp-sequence --with-tablet so the guard holds the device
# lock for the whole batch. Never stops a player session: it refuses to start
# if the game is running. Any stop condition (backup verify fail, gate fail at
# the save layer, restore mismatch) exits non-LOUD with the vault paths printed.
#
# Evidence: build/m8dev/*.log, frames build/m8dev/*.png (copied to docs/evidence
# by the milestone writer, never read from here afterwards).
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=build/m8dev
TS=$(date +%Y%m%dT%H%M%S)
VAULT=build/save-vault/m8-$TS
mkdir -p "$OUT" "$VAULT"
say() { echo "== $*"; }
die() { say "STOP: $*"; say "vault: $VAULT"; exit 2; }

adb -s "$S" get-state >/dev/null 2>&1 || die "tablet $S not present"
PID=$(adb -s "$S" shell pidof "$PKG" | tr -d '\r')
[ -z "$PID" ] || die "game running on tablet (pid $PID): this batch never stops a player session"

# ---- independent backup of every save* file (2.1), BEFORE anything else --------------
adb -s "$S" shell "run-as $PKG sh -c 'cd files 2>/dev/null && ls'" 2>/dev/null | tr -d '\r' \
	| grep -E '^save' > "$VAULT/list.txt" || true
: > "$VAULT/index.txt"
while IFS= read -r SV; do
	[ -n "$SV" ] || continue
	if adb -s "$S" exec-out "run-as $PKG cat files/$SV" > "$VAULT/$SV" 2>/dev/null </dev/null; then
		D1=$(adb -s "$S" exec-out "run-as $PKG md5sum files/$SV" 2>/dev/null | tr -d '\r' | cut -d' ' -f1)
		D2=$(md5 -q "$VAULT/$SV")
		[ -s "$VAULT/$SV" ] || die "backup of $SV is empty"
		case "$SV" in
			*.corrupt.*|*.tmp) : ;;
			*) python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$VAULT/$SV" 2>/dev/null </dev/null || die "backup of $SV is not valid JSON (contaminated read)";;
		esac
		[ "$D1" = "$D2" ] || die "md5 mismatch for $SV (device $D1 vs local $D2)"
		echo "$SV" >> "$VAULT/index.txt"
		say "backed up $SV $(wc -c < "$VAULT/$SV") bytes md5=$D2 (device match)"
	else
		die "could not read $SV"
	fi
done < "$VAULT/list.txt"
say "battery $(adb -s "$S" shell 'dumpsys battery | grep -m1 level' | tr -d '\r')  clock $(date)"

# ---- 1) the full gate (it rescues/restores saves itself; our vault is the outer net) --
say "gate start $(date)"
DEVICE="$S" ./scripts/verify_adhoc.sh > "$OUT/verify_adhoc-$TS.log" 2>&1
GATE=$?
say "gate exit=$GATE"
tail -3 "$OUT/verify_adhoc-$TS.log"
[ "$GATE" = 0 ] || { say "gate FAILED; running restore before exit"; }

# ---- 2) HUD/total VRAM on the final installed build ----------------------------------
if [ "$GATE" = 0 ]; then
	say "vramreport start $(date)"
	DEVICE="$S" LANE=m8vram OUT="$OUT" WAIT=95 ./scripts/vramreport_run.sh m8-vram "" > "$OUT/vram-$TS.log" 2>&1
	VC=$?
	say "vram exit=$VC"
	grep -E "VRAM (full|hud_holds|nohud|video)" "$OUT/vram-$TS.log" | head -8 || say "NO VRAM LINES"
fi

# ---- 3) three-aspect frames via wm size (the real three-aspect proof) -----------------
if [ "$GATE" = 0 ]; then
	SZ0=$(adb -s "$S" shell wm size | tr -d '\r' | tail -1 | grep -oE '[0-9]+x[0-9]+')
	say "native wm size $SZ0"
	trap 'adb -s "$S" shell wm size reset >/dev/null 2>&1; adb -s "$S" shell wm density reset >/dev/null 2>&1' EXIT
	for SZ in 2944x1840 1280x720 2400x1080; do
		TAG=$(echo "$SZ" | tr 'x' '_')
		# size only, density untouched (M3 proved ES at 1280x720 this way); restore after EACH
		adb -s "$S" shell wm size "$SZ"
		sleep 2
		# settings panel leg
		adb -s "$S" shell "run-as $PKG sh -c 'echo \"--fresh --lane m8as$TAG --skip-title --settings\" > files/dev_args.txt'"
		adb -s "$S" shell logcat -c
		adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
		sleep 26
		adb -s "$S" exec-out screencap -p > "$OUT/aspect_$TAG.png"
		adb -s "$S" logcat -d -s godot:V > "$OUT/aspect_$TAG.log" 2>/dev/null
		adb -s "$S" shell am force-stop "$PKG"
		# atlas panel leg: the tallest sheet in the game (M8 shrink fix target)
		adb -s "$S" shell "run-as $PKG sh -c 'echo \"--fresh --lane m8as$TAG --skip-title --revealall --mapopen\" > files/dev_args.txt'"
		adb -s "$S" shell logcat -c
		adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
		sleep 26
		adb -s "$S" exec-out screencap -p > "$OUT/aspect_atlas_$TAG.png"
		adb -s "$S" logcat -d -s godot:V > "$OUT/aspect_atlas_$TAG.log" 2>/dev/null
		adb -s "$S" shell am force-stop "$PKG"
		adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt"
		adb -s "$S" shell wm size reset
		sleep 2
		[ "$(adb -s "$S" shell wm size | tr -d '\r' | tail -1 | grep -oE '[0-9]+x[0-9]+')" = "$SZ0" ] || say "WARN size not back to $SZ0 after $SZ"
		grep -q "SPOT " "$OUT/aspect_$TAG.log" && say "aspect $SZ frame + settings row spots logged" || say "aspect $SZ: NO SPOT lines (frame may be title screen)"
	done
	trap - EXIT
fi

# ---- 4) 15-minute perf session on the final build (perf floor, section 2.2) -----------
if [ "$GATE" = 0 ]; then
	say "15-min session start $(date)"
	OUT="$OUT" DUR=900 DEVICE="$S" ./scripts/audit_probe.sh session > "$OUT/session-$TS.log" 2>&1
	SC=$?
	say "session exit=$SC"
	SESSLOG=$(ls -t "$OUT"/session-*.log 2>/dev/null | head -1)
	python3 scripts/session_stats.py "$OUT" 2>/dev/null | tail -4 || true
fi

# ---- 5) restore every backed-up save and verify (outer net over the gate's restore) ---
say "restore start $(date)"
FAILRESTORE=0
while IFS= read -r SV; do
	[ -n "$SV" ] || continue
	WANT=$(md5 -q "$VAULT/$SV")
	# `adb shell` (NOT exec-out): host stdin pipes through its pty cleanly, while
	# exec-out with a piped stdin wrote EMPTY files (measured: live md5 d41d8cd9..,
	# the empty-string hash). The verify below is what keeps this honest.
	adb -s "$S" shell "run-as $PKG sh -c 'cat > files/$SV'" < "$VAULT/$SV"
	LIVE=$(adb -s "$S" exec-out "run-as $PKG md5sum files/$SV" 2>/dev/null | tr -d '\r' | cut -d' ' -f1)
	if [ "$LIVE" = "$WANT" ]; then say "restored $SV md5 ${WANT:0:8}..."; else say "RESTORE MISMATCH $SV live=$LIVE want=$WANT"; FAILRESTORE=1; fi
done < "$VAULT/index.txt"
sleep 25
while IFS= read -r SV; do
	[ -n "$SV" ] || continue
	WANT=$(md5 -q "$VAULT/$SV")
	LIVE=$(adb -s "$S" exec-out "run-as $PKG md5sum files/$SV" 2>/dev/null | tr -d '\r' | cut -d' ' -f1)
	[ "$LIVE" = "$WANT" ] && say "postcheck 25s: $SV intact" || { say "POSTCHECK DRIFT $SV live=$LIVE want=$WANT"; FAILRESTORE=1; }
done < "$VAULT/index.txt"
adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt" 2>/dev/null
say "battery end $(adb -s "$S" shell 'dumpsys battery | grep -m1 level' | tr -d '\r')  clock $(date)"
[ "$GATE" = 0 ] || die "gate failed (log $OUT/verify_adhoc-$TS.log)"
[ "$FAILRESTORE" = 0 ] || die "save restore/postcheck failed (vault $VAULT)"
say "M8 DEVICE BATCH OK  vault=$VAULT logs=$OUT"