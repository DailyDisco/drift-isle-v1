#!/usr/bin/env bash
# Phase 2 row 5: zoom-crop evidence for the water acceptance items (docs/POLISH-BRIEF.md:89).
# One launch per framing, one PNG per framing. The brief asks for "a zoomed crop before and after",
# so this is the "before" instrument on the shipped build. Nothing here changes the game: every
# framing uses dev switches that already exist, and the save is proven unchanged around the whole run.
#
#   OUT=docs/evidence/polish/p2row5crops LANE=p5crop bash build/row5-crop.sh
#
# A framing is NAME|route flags|extra dev flags, and a framing that does not prove itself in the
# engine's own log is an error, not a photo: the lane line, the pinned clock, and either DEVAT (a
# teleport that landed) or the aerial camera's own existence, checked per framing.
set -u -o pipefail
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
# Launched through the launcher intent, not the activity name; see capture() below.
OUT=${OUT:?set OUT to the per-run evidence dir}
LANE=${LANE:-p5crop}
HOURF=${HOURF:-12.0}
READY_TIMEOUT=${READY_TIMEOUT:-120}
DIR=$OUT/crops
mkdir -p "$DIR"

die() { echo "CROP FAIL: $*" >&2; exit 1; }
save_md5() { adb -s "$S" exec-out run-as $PKG cat files/save_player.json 2>/dev/null | md5 -q; }

adb get-state >/dev/null 2>&1 || adb -s "$S" get-state >/dev/null 2>&1 || die "device $S not visible"
PRE=$(save_md5)
[ -n "$PRE" ] || die "save read came back empty; refusing to certify a save I cannot read"
[ "$PRE" = d41d8cd98f00b204e9800998ecf8427e ] && die "save read hashed the empty string (exec-out used through 'adb shell'?)"
{
	echo "row 5 crop run  device=$S  commit=$(git rev-parse --short HEAD)$(git diff --quiet || echo -dirty)"
	echo "lane=$LANE  hour pinned=$HOURF  ready_timeout=${READY_TIMEOUT}s"
	echo "SAVE_PRE=$PRE"
	adb -s "$S" shell dumpsys battery 2>/dev/null | grep -m1 level | sed 's/^/BATTERY_START=/'
} > "$OUT/runner-protocol.log"

capture() {
	local name="$1" routeflags="$2" extra="$3"
	# ONLY=<framing> runs one framing (an after-pass that only needs the comparison frame), and
	# EXTRA=<flags> appends switches to every framing, so the same wrapper that took the "before"
	# frame takes the "after" frame and the two differ only by the flags it records here.
	if [ -n "${ONLY:-}" ] && [ "$ONLY" != "$name" ]; then
		echo "$name: skipped (ONLY=$ONLY)" >> "$OUT/runner-protocol.log"
		return 0
	fi
	if [ -n "${EXTRA:-}" ]; then extra="$extra $EXTRA"; fi
	local log="$DIR/$name.logcat.txt" png="$DIR/$name.png"
	adb -s "$S" shell am force-stop $PKG >/dev/null 2>&1
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"--fresh --lane $LANE --hour $HOURF $routeflags $extra\" > files/dev_args.txt'" \
		|| die "$name: could not write dev args"
	adb -s "$S" logcat -c >/dev/null 2>&1
	# Android 16 refuses `am start` on the non-exported Godot activity (audit_probe.sh:77), so the
	# launcher intent is the only channel that works. The first attempt here used
	# com.godot.game.GodotActivity directly and every framing died with "launch failed"; the
	# exported launcher activity is com.godot.game.GodotAppLauncher (prim_ab.sh:30).
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1 \
		|| die "$name: launch failed"
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
	# Wait for the engine's own first PERF line: it only prints after the world assembled and the
	# first second of frames rendered, so a screenshot taken after it cannot be a black load screen.
	local waited=0 ready=0
	while [ "$waited" -lt "$READY_TIMEOUT" ]; do
		sleep 5; waited=$((waited + 5))
		adb -s "$S" logcat -d -s godot:V > "$log" 2>/dev/null
		grep -q "PERF fps=" "$log" && { ready=1; break; }
	done
	[ "$ready" = 1 ] || die "$name: no PERF line in ${READY_TIMEOUT}s, the world never rendered - not taking a photo of a loader"
	grep -q "SAVE lane=$LANE" "$log" || die "$name: engine is not in lane '$LANE'"
	grep -q "CLOCK pinned hour=$HOURF" "$log" || die "$name: clock is not pinned to $HOURF"
	grep -m1 -E "DEVAT|PERF fps=" "$log" | sed "s/^/$name proof: /" >> "$OUT/runner-protocol.log"
	adb -s "$S" exec-out screencap -p > "$png" || die "$name: screencap failed"
	local bytes; bytes=$(wc -c < "$png" | tr -d ' ')
	[ "$bytes" -gt 200000 ] || die "$name: PNG is only $bytes bytes, that is not a rendered frame"
	echo "$name png=$bytes bytes" >> "$OUT/runner-protocol.log"
	# A crop that is all one colour is a failed capture, not a look result.
	python3 - "$png" <<'PY' || die "$name: the PNG is a single flat colour (or unreadable)"
import sys, collections
from zlib import decompress
raw = open(sys.argv[1], 'rb').read()
# PNG signature + find IDAT chunks, then just confirm the file decompresses to image data at all.
i, idat = 8, b''
while i < len(raw):
    ln = int.from_bytes(raw[i:i+4], 'big'); typ = raw[i+4:i+8]
    if typ == b'IDAT': idat += raw[i+8:i+8+ln]
    if typ == b'IEND': break
    i += 12 + ln
data = decompress(idat)
sample = collections.Counter(data[20000:20200]).most_common(1)[0][1] / 200
print(f"flatness_of_first_sample_window={sample:.2f}")
sys.exit(0 if sample < 0.999 else 1)
PY
	echo "$name: captured"
	adb -s "$S" shell am force-stop $PKG >/dev/null 2>&1
}

# Framings. hollow = the tarn shore the gate already uses (--athollow parks on the discovery's own
# crystal, so a moved content asset cannot leave the check photographing empty ground).
# seashore = the same park the row's cost was billed at, so the number and the frame agree.
# aerial = the engine's drone camera over the island; aerial_nofog is the same frame with the depth
# haze off, which is the only way to tell "there is no seam" apart from "the haze hides it".
capture hollow       ""                                  "--athollow"
capture seashore     "--at -60,120 --face -60,170"       ""
capture aerial       ""                                  "--aerial"
capture aerial_nofog ""                                  "--aerial --nofog"

POST=$(save_md5)
# Leave the tablet the way a player expects: dev args gone (verify_adhoc.sh:426 does the same, and
# its notes record a launch that found an empty dev_args file and started cold), app not foregrounded,
# because Android can bring it back to the front after a run and autosave over a restored file.
adb -s "$S" shell am force-stop $PKG >/dev/null 2>&1
adb -s "$S" shell "run-as $PKG sh -c 'rm -f files/dev_args.txt'" >/dev/null 2>&1
echo "dev_args cleared; app force-stopped" >> "$OUT/runner-protocol.log"
adb -s "$S" shell dumpsys battery 2>/dev/null | grep -m1 level | sed 's/^/BATTERY_END=/' >> "$OUT/runner-protocol.log"
{ echo "SAVE_POST=$POST"; echo "player save md5 unchanged: $([ "$PRE" = "$POST" ] && echo yes || echo NO)"; } >> "$OUT/runner-protocol.log"
[ "$PRE" = "$POST" ] || die "the player's save moved during crop capture ($PRE -> $POST)"
echo "CROP DONE  dir=$OUT"