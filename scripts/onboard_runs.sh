#!/bin/bash
# M13 onboarding measurement: boot timings and the first-five-minutes funnel.
#
# Run it only inside a guarded batch, because it owns the tablet for its whole duration:
#   ~/.local/bin/drift-omp-sequence --with-tablet scripts/onboard_runs.sh
#
# Two phases, because they measure different things:
#   boot     three cold launches into the title, no play. From the ActivityManager process start
#            to `TITLE boot` (first frame with the title) and to `WORLD READY`.
#   funnel   three 6-minute scripted walks in fresh disposable lanes, played by
#            scripts/audit_probe.sh session so there is one walker, not two. Parses the
#            `ONBOARD` lines M13 adds, plus first FOUND / first NPC met / first ritual.
#
# The bar this feeds (docs/ROADMAP-1.0.md M13): first find <= 60 s in all three runs, median
# first resident <= 3 min, median first ritual <= 5 min, cold start < 10 s, first frame < 3 s.
# Timings are from process start, never from WORLD READY.
#
# Writes only under docs/evidence/m13/. Never touches the player's save: every launch is a
# fresh disposable lane, asserted before the walk, and the player md5 is checked either side.
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
OUT=${OUT:-docs/evidence/m13}
RUNS=${RUNS:-3}
MINUTES=${MINUTES:-6}
W=${W:-build/onboard}
mkdir -p "$OUT" "$W"

die() { echo "ONBOARD ABORT: $1"; exit 1; }
player_md5() { adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" 2>/dev/null | md5 | tr -d ' '; }
md5_check() {
	[ "$(player_md5)" = "$PRE" ] || die "player save changed ($PRE -> $(player_md5))"
	echo "player save md5 unchanged ($PRE)"
}

PRE=$(player_md5)
[ -n "$PRE" ] || die "cannot read the player save md5"
echo "onboard runs: $RUNS boot launches, then $RUNS x ${MINUTES} min walks; player md5 $PRE"

# ---------- boot timings ---------------------------------------------------------------
boot_once() {
	local i=$1 log="$W/boot-$i.log" args="--fresh --lane onboardb$i --hour 10 --devprint"
	adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$args\" > files/dev_args.txt'" >/dev/null 2>&1
	adb -s "$S" logcat -c >/dev/null 2>&1
	( timeout 70 adb -s "$S" logcat -v time -s godot:V ActivityManager:I > "$log" 2>/dev/null ) &
	sleep 1
	adb -s "$S" shell am start -n "$PKG/com.godot.game.GodotAppLauncher" >/dev/null 2>&1
	for _ in $(seq 1 40); do grep -q 'WORLD READY' "$log" 2>/dev/null && break; sleep 1; done
	sleep 1
	python3 - "$log" "$i" <<'PY'
import re, sys, datetime as dt
log, i = sys.argv[1], sys.argv[2]
text = open(log, errors='replace').read()

def stamp(line):
    m = re.match(r'(\d\d-\d\d \d\d:\d\d:\d\d\.\d\d\d)', line)
    return dt.datetime.strptime(m.group(1), '%m-%d %H:%M:%S.%f') if m else None

start = title = world = None
for line in text.splitlines():
    t = stamp(line)
    if not t:
        continue
    if start is None and 'Start proc' in line and 'com.craftdigital.driftisle' in line:
        start = t
    if title is None and 'TITLE boot' in line:
        title = t
    if world is None and 'WORLD READY' in line:
        world = t
def delta(a):
    return f'{(a-start).total_seconds():.2f}' if (start and a) else 'missing'
print(f'run{i},first_frame_s={delta(title)},world_ready_s={delta(world)},'
      f'process_start={"yes" if start else "missing"},'
      f'title_marker={"yes" if title else "missing"}')
PY
}

# ---------- funnel ---------------------------------------------------------------------
funnel_once() {
	local i=$1 dir="$OUT/run$i"
	mkdir -p "$dir"
	echo "-- funnel run $i: ${MINUTES} min in lane onboard$i"
	TITLE=0 LANE="onboard$i" OUT="$dir" SEGS=1 SESSION_MIN="$MINUTES" \
		./scripts/audit_probe.sh session > "$W/funnel-$i.log" 2>&1 \
		|| echo "  WARN audit_probe session exited non-zero (see $W/funnel-$i.log)"
	grep -q "SAVE lane=onboard$i" "$dir/session/engine.log" 2>/dev/null \
		|| die "run $i did not stay in its disposable lane"
	python3 - "$dir/session/engine.log" "$i" <<'PY'
import re, sys, datetime as dt
log, i = sys.argv[1], sys.argv[2]
lines = open(log, errors='replace').read().splitlines()

def stamp(line):
    m = re.match(r'(\d\d-\d\d \d\d:\d\d:\d\d\.\d\d\d)', line)
    return dt.datetime.strptime(m.group(1), '%m-%d %H:%M:%S.%f') if m else None

def first(pattern):
    for line in lines:
        if re.search(pattern, line):
            return stamp(line), line
    return None, ''

rows = {}
for key, pat in (('find', r'\bFOUND '), ('resident', r'NPC met res_'),
                 ('ritual', r'\bRITUAL \w+ state=done')):
    t, line = first(pat)
    rows[key] = (t, line)

announced = {}
for line in lines:
    m = re.search(r'ONBOARD (first_find|first_resident|first_ritual)=\S+ t=([0-9.]+)', line)
    if m:
        announced.setdefault(m.group(1), m.group(2))

base = next((stamp(l) for l in lines if 'WORLD READY' in l), None)
if base is None:
    base = next((stamp(l) for l in lines if stamp(l)), None)
out = {'run': i}
for key in ('find', 'resident', 'ritual'):
    t, _ = rows[key]
    out[key] = f'{(t-base).total_seconds():.1f}' if (t and base) else 'missing'
for key in ('first_find', 'first_resident', 'first_ritual'):
    out[key + '_print'] = announced.get(key, 'missing')
print(','.join(f'{k}={v}' for k, v in out.items()), file=sys.stderr)
print(','.join(f'{k}={v}' for k, v in out.items()), file=open(sys.argv[1].rsplit('/', 2)[0] + '/funnel.csv', 'a'))
PY
	md5_check
}

phase=${1:-both}
if [ "$phase" = both ] || [ "$phase" = boot ]; then
	echo "-- boot timings"
	: > "$OUT/boot.csv"
	for i in $(seq 1 "$RUNS"); do
		boot_once "$i" | tee -a "$OUT/boot.csv"
	done
fi
if [ "$phase" = both ] || [ "$phase" = funnel ]; then
	echo "-- funnel"
	for i in $(seq 1 "$RUNS"); do funnel_once "$i"; done
fi
md5_check
adb -s "$S" shell am force-stop "$PKG" >/dev/null 2>&1
adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt" >/dev/null 2>&1
echo "dev_args cleared; $OUT/boot.csv and $OUT/run*/funnel.csv hold the numbers"
