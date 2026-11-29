#!/bin/bash
# M13 onboarding measurement: boot timings and the first-five-minutes funnel.
#
# Run it only inside a guarded batch, because it owns the tablet for its whole duration:
#   ~/.local/bin/drift-omp-sequence --with-tablet scripts/onboard_runs.sh
#
# Two phases, because they measure different things:
#   boot     three cold launches into the title, no play. From the ActivityManager process start
#            to `TITLE frame` (first settled title frame) and to `WORLD READY` after a NEW tap.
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
	# write-verify like audit_probe.sh devargs: a silent failure runs the boot on the
	# previous launch's args (wrong lane, wrong fresh state) with no other witness
	local _try _got
	for _try in 1 2 3; do
		adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$args\" > files/dev_args.txt'" >/dev/null 2>&1
		_got=$(adb -s "$S" shell "run-as $PKG cat files/dev_args.txt" 2>/dev/null | tr -d '\r')
		[ "$_got" = "$args" ] && break
		sleep 1
	done
	[ "$_got" = "$args" ] || { echo "onboard ABORT: boot $i could not stage dev_args (got '$_got')"; exit 1; }
	adb -s "$S" logcat -c >/dev/null 2>&1
	( timeout 70 adb -s "$S" logcat -v time -s godot:V ActivityManager:I > "$log" 2>/dev/null ) &
	sleep 1
	# batch 6 boot run 1: the screen had slept since the previous launch and the NEW tap
	# fell on a dark panel (world_ready missing). Wake first, like every other phase does.
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1
	# Android 16 refuses `am start` on the non-exported Godot activity (audit_probe.sh
	# learned this the hard way); the launcher intent is the only channel that works.
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
	# The launch stops on the title (no --skip-title): that is where the first frame is.
	# Wait for it, then enter through NEW at the title's own reported spot so WORLD READY
	# (the empty-lane cold start half of the bar) rides the same process.
	local j np
	for j in $(seq 1 30); do
		np=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -o 'TPOINT .*' | tail -1 | grep -o 'new=[0-9]*,[0-9]*')
		[ -n "$np" ] && break
		sleep 1
	done
	# `adb input tap` wants two space-separated args: tapping the raw "x,y" string is a
	# no-op (the first boot pass printed the title in 1.0 s but never left it).
	np=${np#new=}
	# The tap is fire-and-forget over the radio: batch 11 boot runs 2/3 printed the title
	# and never left it, because the single NEW tap was dropped in transit (no CONFIRM
	# dialog and no WORLD READY ever followed). Re-tap while nothing acks the press: the
	# guard dialog or WORLD READY is the engine's own receipt.
	local _sent
	for _sent in 1 2 3; do
		[ -n "$np" ] && adb -s "$S" shell input tap ${np%,*} ${np#*,} >/dev/null 2>&1
		for _ in 1 2 3 4 5 6; do
			grep -qE 'CONFIRM open=1|WORLD READY' "$log" 2>/dev/null && break
			sleep 1
		done
		grep -qE 'CONFIRM open=1|WORLD READY' "$log" 2>/dev/null && break
		[ "$_sent" -lt 3 ] && echo " boot $i: NEW tap unacked, re-tapping"
	done
	# NEW raises the overwrite-guard dialog when the profile holds the player lane
	# (audit_probe.sh tap_title_new: same answer); poll for it while waiting.
	local cp
	for _ in $(seq 1 45); do grep -q 'WORLD READY' "$log" 2>/dev/null && break; sleep 1
		cp=$(adb -s "$S" logcat -d -s godot:V 2>/dev/null | grep -o 'CONFIRMPOINT keep=[0-9]*,[0-9]* go=[0-9]*,[0-9]*' | tail -1 | grep -o 'go=[0-9]*,[0-9]*')
		[ -n "${cp:-}" ] && { cp=${cp#go=}; adb -s "$S" shell input tap ${cp%,*} ${cp#*,} >/dev/null 2>&1; }
	done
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
    if title is None and 'TITLE frame' in line:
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
	# Every funnel lane shares the harbour, and the soup pot's day state is shared, so
	# the funnel logcat starts clean: an old "RITUAL done" or panel line would poison
	# this run's parser (batch 2). The gate already proved the full-buffer boot lines
	# are recoverable; TPOINT is re-printed by this very launch.
	adb -s "$S" logcat -c >/dev/null 2>&1
	# LOOK=0: walk the spawn heading straight (see audit_probe.sh creep_talky). The
	# arrival beat is a player walking toward the dock; the M12 spin-around walker
	# parks at Pell and never trips a crystal, which measured as a find miss.
	TITLE=0 LOOK=0 LANE="onboard$i" OUT="$dir" SEGS=1 SESSION_MIN="$MINUTES" \
		./scripts/audit_probe.sh session > "$W/funnel-$i.log" 2>&1 \
		|| echo "  WARN audit_probe session exited non-zero (see $W/funnel-$i.log)"
	grep -q "SAVE lane=onboard$i" "$dir/session/engine.log" 2>/dev/null \
		|| die "run $i did not stay in its disposable lane"
	# "No ANR in logcat during any run": the engine.log is godot-tag only, so ask
	# the system tags directly for this package before it rolls out of the buffer.
	adb -s "$S" logcat -d 2>/dev/null | grep -i "ANR in $PKG" > "$dir/anr.txt" || true
	echo "anr lines: $(grep -c . "$dir/anr.txt" 2>/dev/null || echo 0)"
	python3 - "$dir/session/engine.log" "$i" <<'PY'
import re, sys
log, i = sys.argv[1], sys.argv[2]
lines = open(log, errors='replace').read().splitlines()

# The ONBOARD lines carry t from the process-launch clock, which is the clock the
# M13 bar counts on: they are the only source for a time. A missing print is a
# miss; the raw event line is recorded beside it so the miss can be diagnosed.
announced = {}
for line in lines:
    m = re.search(r'ONBOARD (first_find|first_resident|first_ritual)=(\S+) t=([0-9.]+)', line)
    if m:
        announced.setdefault(m.group(1), m.group(3))

events = {}
for key, pat in (('first_find', r'\bFOUND '), ('first_resident', r'NPC met res_'),
                 ('first_ritual', r'\bRITUAL done')):
    events[key] = next((l.strip() for l in lines if re.search(pat, l)), 'none')

out = {'run': i}
for key in ('first_find', 'first_resident', 'first_ritual'):
    out[key] = announced.get(key, 'missing')
    out[key + '_event'] = events[key][:60].replace(',', ';')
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
