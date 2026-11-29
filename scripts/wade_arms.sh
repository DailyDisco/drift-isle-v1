#!/bin/bash
# M14 work item 1: bill the wading state with a repeated fixed-camera park instead of the wandering walk.
#
#   REPEATS=3 DUR=120 ./scripts/wade_arms.sh
#
# The carried question from M8 is whether the water path costs the frames that sit under 55 fps. The
# closed-out measurement method could not answer it: one 15-minute scripted walk is not repeatable (the
# correction-1 session never even entered the wading band) and a single 60 s park moves by about +-5 fps
# on its own (docs/POLISH-REPORT.md close-out). So this instrument is a park that the engine itself
# proves is in the wading state (`AB wade=1 depth=`, added to prim_ab.sh's guards here), at one spot,
# one heading, one pinned hour, the same build, and the same two arms repeated: `base` against
# `--wateroff`. Order alternates base/wateroff every repeat so thermal drift and battery sag land on
# both arms rather than on whichever ran second.
#
# Attribution rule, stated here because it is the whole point: a cost is attributed to water only if the
# wateroff range over the repeats sits entirely below the base range. Overlapping ranges mean the effect
# is smaller than this instrument's run-to-run spread, and the report says so instead of quoting a
# difference as a cause.
#
# Save-safe: the vault backup is the first thing this script does and the re-check is the last, so a
# batch that calls only this script still leaves the profile proven. Every launch is prim_ab.sh's
# `--fresh --lane $LANE`, and prim_ab refuses a run whose player save md5 changed.
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/m14}
REPEATS=${REPEATS:-3}
DUR=${DUR:-120}
PROBE_DUR=${PROBE_DUR:-45}
# The wading band is depth in (0, 0.85] (world.gd --wade, player.gd's own rule). The spot has to be
# found, not remembered: the close-out's park point (-60,120) measures depth -1.77 on this build, so
# the engine falls back to land and there is nothing to bill. These coordinates come from scanning
# Island.height (the game's own field) for a cell with dry ground behind it and open water in front,
# and the probe below is what proves the engine agrees.
AT=${AT:--66,131}          # mid wading band (depth 0.53), shore behind, sea in front
ATFACE=${ATFACE:--83,167}  # looking out to sea: the ocean-facing view measured 60 fps vs 50 shore-facing
HOUR=${HOUR:-12}
LANE=${LANE:-m14wade}      # disposable lane; never the player's
D=$OUT/wade
W=build/m14/wade
mkdir -p "$D" "$W" || exit 2
TS=$(date '+%Y%m%d-%H%M%S')
PROV=$D/provenance.txt

# Test flags must not outlive the batch. audit_probe leaves files/dev_args.txt behind, and the next
# normal launch would boot a fresh test lane, where the owner's island looks gone. Clear it and stop the
# app on every exit path, abort included, and report whether the clear verified.
leave_clean() {
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1 </dev/null
	adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt" >/dev/null 2>&1 </dev/null
	if adb -s "$S" shell "run-as $PKG ls files/dev_args.txt" >/dev/null 2>&1 </dev/null; then
		echo "  WARN files/dev_args.txt survived cleanup - the next launch would boot a test lane"
		return 1
	fi
	echo "  files/dev_args.txt cleared and verified absent; the next launch is the player's own game"
	return 0
}
trap 'leave_clean >/dev/null 2>&1' EXIT

battery() { adb -s "$S" shell dumpsys battery 2>/dev/null </dev/null | grep -E "level:|temperature:" | tr -s ' ' | tr '\n' ' '; }

# Section 2.1: verified bytes on this machine before the app is launched, re-checked at the end.
V=${VAULT:-build/save-vault/m14-wade-$TS}
echo "== save vault $V =="
./scripts/save_vault.sh backup "$V" > "$D/vault.log" 2>&1
if [ $? -ne 0 ]; then
	echo "WADE STOP: save vault failed; nothing was launched"
	tail -3 "$D/vault.log" | sed 's/^/  /'
	exit 2
fi
tail -3 "$D/vault.log" | sed 's/^/  /'

# One cheap run first: a park that fell back to dry land would spend twelve minutes billing the wrong
# state, and prim_ab.sh now dies on exactly that (the `AB wade=1` guard), so this is the spot check.
echo "== wade spot probe: $AT facing $ATFACE, ${PROBE_DUR}s =="
OUT=$D/probe W=$W/probe ROUTE=wade LANE=$LANE AT=$AT ATFACE=$ATFACE HOUR=$HOUR DUR=$PROBE_DUR CONFIGS="base" \
	./scripts/prim_ab.sh > "$D/probe.log" 2>&1
rc=$?
if [ $rc -ne 0 ]; then
	echo "WADE PROBE FAILED (rc=$rc): the engine did not park in the wading band at $AT"
	tail -4 "$D/probe.log" | sed 's/^/  /'
	exit 2
fi
DEPTH=$(grep -o 'AB wade=1 depth=[0-9.]*' "$W/probe/base.log" | head -1)
[ -n "$DEPTH" ] || { echo "WADE PROBE FAILED: no AB wade=1 line in $W/probe/base.log"; exit 2; }
echo "  $DEPTH at $AT"

{
	echo "# Wade-arm provenance, taken $TS"
	echo "build $(git rev-parse --short HEAD)$(git diff --quiet || echo -dirty)"
	echo "spot at=$AT face=$ATFACE hour=$HOUR lane=$LANE"
	echo "arms base vs --wateroff, $REPEATS repeats each, ${DUR}s per run, order base-first then alternating"
	echo "probe $DEPTH"
} > "$PROV"

MD5_PRE=$(adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" 2>/dev/null </dev/null | md5 | tr -d ' ')
: > "$D/battery.tsv"
for r in $(seq 1 "$REPEATS"); do
	for arm in base wateroff; do
		L=$D/run$r-$arm
		B0=$(battery)
		echo "== repeat $r, arm $arm (${DUR}s) =="
		OUT=$L W=$W/run$r-$arm ROUTE=wade LANE=$LANE AT=$AT ATFACE=$ATFACE HOUR=$HOUR DUR=$DUR CONFIGS="$arm" \
			./scripts/prim_ab.sh > "$D/run$r-$arm.log" 2>&1
		rc=$?
		if [ $rc -ne 0 ]; then
			echo "WADE ARM FAILED run$r $arm (rc=$rc); see $D/run$r-$arm.log"
			tail -4 "$D/run$r-$arm.log" | sed 's/^/  /'
			exit 1
		fi
		B1=$(battery)
		printf "run%d\t%s\t%s\t%s\n" "$r" "$arm" "$B0" "$B1" >> "$D/battery.tsv"
	done
done

MD5_POST=$(adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" 2>/dev/null </dev/null | md5 | tr -d ' ')
[ "$MD5_PRE" = "$MD5_POST" ] || { echo "WADE STOP: player save md5 changed ($MD5_PRE -> $MD5_POST)"; exit 1; }
echo "player save md5 unchanged ($MD5_PRE)" | tee -a "$PROV"

# The merged table and the attribution verdict. Rows are read straight out of each run's own
# attribution.tsv (roadmap 2.4: no transcribed numbers), keyed by repeat index. The median (the gate
# axis) and the minimum (report-only) are judged separately, because the arms can agree at the median
# and still separate in the tail, which is a different claim and is labelled as one.
python3 - "$D" "$REPEATS" <<'MERGEPY'
import os, statistics, sys
d, reps = sys.argv[1], int(sys.argv[2])
cols = ["fps_med", "fps_min", "draw_med", "draw_max", "prim_med", "prim_max", "vram_med", "samples"]
runs = []
for r in range(1, reps + 1):
    for arm in ("base", "wateroff"):
        path = os.path.join(d, "run%d-%s" % (r, arm), "ab", "attribution.tsv")
        if not os.path.exists(path):
            sys.exit("%s: missing run table" % path)
        row = [l for l in open(path) if not l.startswith("#")][1].rstrip("\n").split("\t")
        runs.append([str(r), arm] + row[2:])   # drop the config and flags columns
out = open(os.path.join(d, "arms.tsv"), "w")
out.write("# run\tarm\t" + "\t".join(cols) + "\n")
for row in runs:
    out.write("\t".join(row) + "\n")
out.close()
print("merged table %s/arms.tsv (%d runs)" % (d, len(runs)))
print("%-10s %3s %9s %9s %9s %8s %6s" % ("arm", "n", "fps med", "fps min", "prim med", "vram", "draw"))
by = {}
for arm in ("base", "wateroff"):
    a = [r for r in runs if r[1] == arm]
    by[arm] = {"med": [int(r[2]) for r in a], "min": [int(r[3]) for r in a]}
    print("%-10s %3d %4d-%-4d %4d-%-4d %8d %8.1f %6d" % (
        arm, len(a), min(by[arm]["med"]), max(by[arm]["med"]),
        min(by[arm]["min"]), max(by[arm]["min"]),
        int(statistics.median([int(r[6]) for r in a])),
        float(statistics.median([float(r[8]) for r in a])),
        int(statistics.median([int(r[4]) for r in a]))))
bm, bmin = by["base"]["med"], by["base"]["min"]
wm, wmin = by["wateroff"]["med"], by["wateroff"]["min"]
lines = []
if min(bm) > max(wm):
    lines.append("median ATTRIBUTED: hiding water raised the median fps of every repeat "
                 "(base %d-%d > wateroff %d-%d)" % (min(bm), max(bm), min(wm), max(wm)))
else:
    lines.append("median NOT ATTRIBUTED: the medians overlap (base %d-%d, wateroff %d-%d), so the "
                 "level is inside this instrument's run-to-run spread"
                 % (min(bm), max(bm), min(wm), max(wm)))
if all(x < y for x, y in zip(bmin, wmin)):
    lines.append("low tail, report-only (fps_min is not a gate): base's minimum sat below wateroff's "
                 "in all %d paired repeats (base %d-%d, wateroff %d-%d), a gap of %d-%d fps"
                 % (len(bmin), min(bmin), max(bmin), min(wmin), max(wmin),
                    min(y - x for x, y in zip(bmin, wmin)), max(y - x for x, y in zip(bmin, wmin))))
else:
    lines.append("low tail: the minimum does not separate the arms repeat by repeat "
                 "(base %d-%d, wateroff %d-%d)" % (min(bmin), max(bmin), min(wmin), max(wmin)))
for line in lines:
    print(line)
open(os.path.join(d, "verdict.txt"), "w").write("\n".join(lines) + "\n")
MERGEPY
echo "== leave the profile launchable =="
leave_clean | sed 's/^/  /'

echo "evidence: $D/ (probe.log, run*-{base,wateroff}.log, arms.tsv, battery.tsv, provenance.txt)"
echo "WADE ARMS DONE"
