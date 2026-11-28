#!/bin/bash
# Harbour first-five-minutes capture. ONE protocol, run twice (TAG=before, TAG=after) so the
# two sets are comparable without arguing about how each frame was taken:
#
#   TAG=before ./scripts/harbor_pass.sh all      # on the pre-change build
#   TAG=after  ./scripts/harbor_pass.sh all      # on the changed build
#
# It produces, under docs/evidence/<TAG>/harbour/:
#   first-day / first-dusk    the literal first frame: normal spawn, initial heading, no teleport
#   dock-day  / dock-dusk     the SAME spot, heading pinned by --face, so art changes are isolated
#                             from any change to where the player starts or which way they look
#   fps.csv                   the engine's own PERF samples over one scripted touch walk
#   walk.mp4                  screen recording of walk -> talk -> discover on ordinary controls
#   engine.log                every godot log line the pass produced
#
# Save safety: every run is `--fresh --lane <LANE>`, so it reads no save and writes
# save_<LANE>.json only. The player's own save lane is never opened. The md5 of the player's
# save is recorded before and after and compared, because "we meant to leave it alone" is not
# evidence. Stage: MODE=frames|fps|clip|all (default all).
set -u
cd "$(dirname "$0")/.."
S=${DEVICE:-TABLET_SERIAL}
PKG=${PACKAGE:-com.craftdigital.driftisle}
TAG=${TAG:?set TAG=before or TAG=after}
LANE=${LANE:-harborpass}
MODE=${MODE:-all}
DAY=${DAY:-10.0}
# Dusk has to be a time when the sun is still ABOVE the horizon, and the first two guesses were
# not. Measured with Island.height's own clock (elev = sin(TAU*(hour-6)/24)): hour 18.90 gives
# elev -0.23, hour 18.20 gives -0.05, i.e. already 3 degrees under, where the sun lamp grazes the
# ground and a flat field gets almost nothing - so those frames showed a warm sky sitting on an
# unlit floor, and the reviewer correctly called it muddy. 17.50 gives elev +0.13 (7 degrees up),
# the golden term at 0.73 of full strength, and lamps just starting to come up (energy 0.61):
# a real golden hour with a warm key light and long shadows on the ground.
DUSK=${DUSK:-17.5}
# Heading for the locked pair: the dock, seen from the NORMAL SPAWN, with no teleport at all.
# An earlier version teleported to --at 118,98 first, and that quietly broke the premise: a
# teleported player settles onto the ground over the next few frames, so the before build sampled
# the camera at y 1.649 and the after build at y 1.806 - a 0.16 m difference in a frame the report
# was going to call "the same spot". Spawning where the game spawns you is both honest and exactly
# what the player sees, and --face only ever fixes the heading.
FACE_DOCK="--face 122,96"
OUT=${OUT:-docs/evidence/$TAG/harbour}
W=build/cap-$TAG
mkdir -p "$OUT" "$W"
L="$W/engine-$MODE.log"
fail=0
note() { echo "  $1"; }

adb -s "$S" shell dumpsys package "$PKG" | grep -qE "versionName" || { echo "no $PKG on $S"; exit 1; }
# Device state, because it decides the number before the scene does. Measured on this tablet:
# the same build at the same spot read 42-46 fps in Android power saving and 60 fps flat for
# three minutes with it off, with no change in draw calls or primitives between the two. Android
# turns power saving on by itself under ~50% battery, so a harness that does not pin it is
# measuring the battery saver. Pin it off, and print what it and the battery were.
adb -s "$S" shell settings put global low_power 0 >/dev/null
note "device state: low_power=$(adb -s "$S" shell settings get global low_power | tr -d '\r') battery=$(adb -s "$S" shell dumpsys battery | grep -oE 'level: [0-9]+' | tr -d '\r') charging=$(adb -s "$S" shell dumpsys battery | grep -oE 'USB powered: [a-z]+' | tr -d '\r')"
SAVEDIR=$(adb -s "$S" shell "run-as $PKG ls files" 2>/dev/null | tr -d '\r')
md5_of_player_save() {
	adb -s "$S" shell "run-as $PKG cat files/save_player.json" 2>/dev/null | md5 -q 2>/dev/null
}
P0=$(md5_of_player_save)
note "player save md5 before: ${P0:-none}"
echo "== harbour pass: TAG=$TAG lane=$LANE device=$S mode=$MODE"

wake() {
	adb -s "$S" shell settings put system screen_off_timeout 2147483647 >/dev/null
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null; sleep 1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null; sleep 1
}
devargs() {
	adb -s "$S" shell am force-stop "$PKG"
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"$1 --devprint\" > files/dev_args.txt'"
	adb -s "$S" logcat -c
	adb -s "$S" shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
	sleep ${WAIT:-20}
}
display_live() {
	# A panel that stopped painting returns the last composited frame: refuse to judge it.
	local tries=0 n
	while [ $tries -lt 3 ]; do
		tries=$((tries+1))
		adb -s "$S" exec-out screencap -p > "$W/live_a.png"
		# A *movement* swipe, not a look swipe. The look half used to be the probe, and the
		# harbour pass halved the look sensitivity (0.0055 to 0.0032 rad/px) to stop the camera
		# whipping on a 2944 px panel - which made the honest probe report a dead panel, because
		# the same drag now moves fewer pixels than the old threshold. Walking always changes the
		# frame, whatever the look sensitivity is set to.
		adb -s "$S" shell input swipe 345 1450 800 1500 900 >/dev/null; sleep 1
		adb -s "$S" exec-out screencap -p > "$W/live_b.png"
		n=$(magick compare -metric AE -fuzz 5% "$W/live_a.png" "$W/live_b.png" null: 2>&1 | awk '{printf "%d\n", $1+0} END{if (NR==0) printf "0\n"}')
		[ "${n:-0}" -gt 5000 ] && return 0
		adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null; sleep 1
		adb -s "$S" shell wm dismiss-keyguard >/dev/null; sleep 3
	done
	return 1
}
shot() { # shot <label> <extra dev args>
	local label=$1; shift
	wake
	devargs "--fresh --lane $LANE $*"
	adb -s "$S" exec-out screencap -p > "$W/$label.png"
	adb -s "$S" logcat -d -s godot:V >> "$L"
	# JPEG into docs/ (a raw tablet PNG is ~1 MB x 8 frames per pass); the PNG stays in build/
	# for pixel comparison, which is gitignored and reproducible anyway.
	magick "$W/$label.png" -quality 92 "$OUT/$label.jpg" >/dev/null 2>&1
	local sz=$(stat -f %z "$W/$label.png")
	local lane_ok=$(grep -c "SAVE lane=$LANE" "$L")
	local pin=$(grep -o "CLOCK pinned hour=[0-9.]*" "$L" | tail -1)
	[ "$sz" -gt 200000 ] && [ "$lane_ok" -gt 0 ] && note "PASS $label ($sz B, lane asserted, ${pin:-no clock line})" \
		|| { note "FAIL $label ($sz B, lane lines=$lane_ok)"; fail=1; }
}

[ -f "$L" ] && rm -f "$L"
[ -f "$W/fps.csv" ] && rm -f "$W/fps.csv"

# ---- safety, before anything can write ----------------------------------------------
# Rescue the play save to the vault first, every time. Not because this harness is expected to
# damage it, but because the harness has done exactly that once: the pre-change baseline build has
# no `--lane` support, so a `--fresh` run of it wrote the player lane and left a 2-find test save
# where 17 finds and 74 days were. The copy that repaired it came out of this directory.
mkdir -p build/save-vault
adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" > "$W/save_player.pre.json" 2>/dev/null
if [ -s "$W/save_player.pre.json" ] && grep -q '"day"' "$W/save_player.pre.json"; then
	cp "$W/save_player.pre.json" "build/save-vault/pre-$TAG-save_player.json"
	note "save rescue: $(wc -c < "$W/save_player.pre.json" | tr -d ' ') bytes, md5 $(md5 -q "$W/save_player.pre.json") -> build/save-vault/pre-$TAG-save_player.json"
else
	note "note: no readable save_player.json to rescue (fresh profile?)"
fi
# Then ask the build, once, whether it can even be isolated - and believe the answer.
# The probe deliberately launches WITHOUT --fresh. If the build turns out to ignore --lane, that
# launch lands in the player lane, and a --fresh run there starts a virgin save and writes it over
# the player's - which is the exact accident this guard exists to stop. Without --fresh the same
# launch merely opens the real save and puts it back, and the rescue copy below is the backstop.
probe() { wake; devargs "--lane $LANE --hour $DAY"; adb -s "$S" logcat -d -s godot:V > "$W/probe.log"; }
probe
if ! grep -q "SAVE lane=$LANE" "$W/probe.log"; then
	adb -s "$S" shell am force-stop "$PKG"
	if [ -s "$W/save_player.pre.json" ]; then
		adb -s "$S" push "$W/save_player.pre.json" /data/local/tmp/sv.json >/dev/null 2>&1
		adb -s "$S" shell "run-as $PKG sh -c 'cp /data/local/tmp/sv.json files/save_player.json'" >/dev/null 2>&1
		adb -s "$S" shell rm /data/local/tmp/sv.json >/dev/null 2>&1
		note "the play save was put back exactly as rescued after the probe"
	fi
	echo "ABORT: this build ignores --lane (no 'SAVE lane=$LANE' line), so every one of its runs is the"
	echo "       PLAYER lane, and --fresh in that lane overwrites the real save. Baseline builds must"
	echo "       carry the --lane/--face scaffolding; do not capture a baseline without it."
	exit 1
fi
note "PASS lane probe: this build honours --lane, so no run below can reach the play save"

if [ "$MODE" = all ] || [ "$MODE" = frames ]; then
	echo "[frames] same spot, day and dusk, fresh save each launch"
	# EXTRA appends engine dev switches (EXTRA="--tonemap aces") so several look candidates can be
	# photographed from ONE build, which is the only way the comparison is honest: a rebuild per
	# candidate would move the battery and the temperature between every pair of frames. It is part
	# of every shot below, because a "same spot" set that differs in more than the spot is not one.
	shot first-day  "--hour $DAY${EXTRA:+ $EXTRA}"
	shot first-dusk "--hour $DUSK${EXTRA:+ $EXTRA}"
	shot dock-day   "--hour $DAY $FACE_DOCK${EXTRA:+ $EXTRA}"
	shot dock-dusk  "--hour $DUSK $FACE_DOCK${EXTRA:+ $EXTRA}"
	wake
	if display_live; then note "PASS panel is live (a drag moved the frame)"; else note "FAIL panel not updating"; fail=1; fi
fi

if [ "$MODE" = all ] || [ "$MODE" = fps ]; then
	echo "[fps] one scripted touch walk from the normal spawn, engine PERF samples"
	# Ordinary touch controls: a swipe on the movement half is a thumb on the floating stick,
	# a swipe on the look half turns the camera. Same swipe program every run, in order, so the
	# two passes get the same input; PERF pos= records where that input actually went.
	wake
	# The heading is pinned toward the dock head, and the swipes are identical, so the two builds
	# walk the same metres of island. Without the pin the walk is only as comparable as the spawn
	# heading is, and the whole point of this pass was to change that heading: the before build
	# wandered to pos=79,0,120 and the after build to pos=104,1,112, which is not one walk but two,
	# and comparing their medians would have been arithmetic about different scenery.
	# No look swipes here for the same reason: --face re-pins the heading every frame anyway.
	# FPSARGS exists so a single harness run can be A/B'd against one switch (it is how the grade
	# pass was priced: FPSARGS=--noadjust on the same route, minutes apart).
	devargs "--fresh --lane $LANE --hour $DAY --face 122,96 ${FPSARGS:-}"
	adb -s "$S" logcat -c
	# The stick is screen-relative (player.gd: `Basis(UP, cam_yaw) * Vector3(v.x, 0, v.y)`), so a
	# HORIZONTAL swipe is a strafe, which is what the first versions of this walk used: the two
	# builds slid sideways along different scenery and their "same walk" medians described different
	# places. Dragging the stick UP walks along the pinned heading, so the line is now literally the
	# same on both builds - measured: spawn 104,2,88 to the dock head 122,0,96 and back.
	# Four legs out, two back: about 25 s, 12+ PERF samples, because a median over seven numbers is
	# not a measurement anyone should have to defend.
	# Out and back along the dock, alternating every 3 s leg. Four legs straight out was tried first
	# and the walk ended up standing IN the sea at pos=123,-1,102, where the camera sits at water
	# level and the frame time doubles (46-52 fps at draw=377 against 60 fps on the planks). That is
	# worth knowing on its own - the harbour invites you to the water - but it is not "the harbour
	# walk", and a median that mixes planks and wading describes neither build honestly. A 3 s leg is
	# about 14 m and the dock head is 19 m away, so the walk paces the spawn-to-dock line, which is
	# the first minute of the game, and never swims.
	for move in F B F B F B; do
		[ "$move" = F ] && xy="345 1500 345 1260" || xy="345 1260 345 1500"
		adb -s "$S" shell input swipe $xy 3000 >/dev/null
		sleep 2
	done
	sleep 3
	adb -s "$S" logcat -d -s godot:V > "$W/fps.log"
	cat "$W/fps.log" >> "$L"
	grep -oE 'PERF fps=[0-9]+ draw=[0-9]+ prim=[0-9]+ vram=[0-9.]+ found=[0-9]+ pos=[-0-9,]+' "$W/fps.log" \
		| sed -E 's/PERF //; s/ /,/g' > "$W/fps.csv"
	# The first seconds are world streaming; the walk number is what the contract names, so
	# drop the warm-up samples and say how many were dropped.
	awk -F, 'NR>4 {print $1}' "$W/fps.csv" | sed 's/fps=//' | sort -n > "$W/fps.sorted"
	N=$(wc -l < "$W/fps.sorted" | tr -d ' ')
	MED=$(awk -v n="$N" '{a[NR]=$1} END{if(n==0){print "none"} else if(n%2){print a[(n+1)/2]} else {printf "%.1f",(a[n/2]+a[n/2+1])/2}}' "$W/fps.sorted")
	MIN=$(head -1 "$W/fps.sorted")
	MAX=$(tail -1 "$W/fps.sorted")
	START=$(head -1 "$W/fps.csv" | grep -o 'pos=.*')
	END=$(tail -1 "$W/fps.csv" | grep -o 'pos=.*')
	FND=$(grep -o 'found=[0-9]*' "$W/fps.csv" | tail -1)
	note "walk samples=$N (first 4 streaming samples excluded) median=$MED min=$MIN max=$MAX"
	note "route $START -> $END  $FND"
	cp "$W/fps.csv" "$OUT/fps.csv"
	awk -v m="${MED:-0}" 'BEGIN{exit !(m>=55)}' && note "PASS median ${MED} fps is at or over the 55 gate" \
		|| { note "FAIL median ${MED} fps is under 55"; fail=1; }
fi

if [ "$MODE" = all ] || [ "$MODE" = clip ]; then
	echo "[clip] walk up to a resident, talk, follow the clue, make a discovery"
	# Recorded on the panel itself, driven only by touch inject - no dev teleport: this is the
	# footage a human judges the feel from, so it has to be the real control path.
	#
	# The route is a spiral creep, not a fixed swipe, and that is deliberate. A fixed swipe encodes
	# "I already know where the person is": it worked only if the build under test happened to put a
	# resident down the barrel of the spawn heading, and it silently reported "resident NOT met"
	# whenever it did not. Creeping forward while turning the view is what a player who is finding
	# their bearings actually does, it needs no positional knowledge, and it works on both the old
	# layout and the new one. TALKPOINT and "NPC open"/"NPC met" come from the engine, so the beats
	# are read from the game, not assumed from a timer.
	wake
	devargs "--fresh --lane $LANE --hour $DAY"
	adb -s "$S" logcat -c
	adb -s "$S" shell "screenrecord --time-limit ${CLIPLEN:-80} --bit-rate 6000000 /sdcard/harbour-$TAG.mp4" >/dev/null 2>&1 &
	rec=$!
	sleep 2
	MET=""
	OPENED=""
	for round in 1 2 3 4 5 6; do
		# ~0.8 s of forward stick, then ~30 degrees of view: covers about 3 m per round while
		# sweeping the whole horizon. logcat is re-read every round because the button position is
		# only known once the game draws it.
		# The stick drags UP, not sideways: the stick is screen-relative, so a horizontal swipe is a
		# strafe and the creep was sliding along a line instead of walking one.
		adb -s "$S" shell input swipe 345 1500 345 1320 800 >/dev/null; sleep 0.6
		adb -s "$S" shell input swipe 2300 900 2050 900 400 >/dev/null; sleep 0.6
		CL=$(adb -s "$S" logcat -d -s godot:V)
		echo "$CL" > "$W/clip-round$round.log"
		TP=$(echo "$CL" | grep -o 'TALKPOINT [0-9]* [0-9]*' | tail -1)
		TX=$(echo "$TP" | awk '{print $2}'); TY=$(echo "$TP" | awk '{print $3}')
		[ -z "${TX:-}" ] && continue
		# A resident is in earshot: tap the button the engine reported, then keep tapping to run
		# the dialogue lines until the meeting is recorded, same recipe verify_adhoc.sh proves.
		for i in 1 2 3 4 5 6; do
			adb -s "$S" shell input tap $TX $TY >/dev/null; sleep 1.3
			CL=$(adb -s "$S" logcat -d -s godot:V)
			OPENED=$(echo "$CL" | grep -o 'NPC open res_[a-z_]*' | tail -1)
			MET=$(echo "$CL" | grep -o 'NPC met res_[a-z_]* total=[0-9]*/[0-9]*' | tail -1)
			[ -n "$MET" ] && break
		done
		[ -n "$MET" ] && break
	done
	# Then the second beat: keep finding things, by walking. Same forward creep, wider and longer -
	# ~5 m and ~25 degrees per round, so ten rounds sweep most of the horizon over half a minute and
	# the route crosses the ground a discovery actually lives on, instead of being told which crystal
	# to walk to. It is slower than a scripted line to the nearest marker on purpose: the clip exists
	# to show what the harbour does to a player who does not know where anything is, and a route that
	# only a build-known coordinate could produce would prove nothing about that.
	for round in 7 8 9 10 11 12 13 14 15 16; do
		# Out for four rounds, back for the next ones, turning all the while. Walking only outward was
		# tried first and the clip ended with nothing found: the creep left the harbour pocket and
		# strolled into the fields, and a 13 m discovery radius does not follow you there. Staying in
		# the pocket - the ground a newly-woken player would actually pace - is what makes the beat a
		# test of the harbour rather than of the random walk.
		if [ "$round" -le 10 ]; then
			adb -s "$S" shell input swipe 345 1500 345 1300 1100 >/dev/null
		else
			adb -s "$S" shell input swipe 345 1300 345 1500 1100 >/dev/null
		fi
		sleep 0.5
		adb -s "$S" shell input swipe 2300 900 2050 900 500 >/dev/null; sleep 0.5
		# The discovery can land while creeping, and the meeting can still be outstanding if the
		# resident was found late, so the talk button is checked here too.
		CL=$(adb -s "$S" logcat -d -s godot:V)
		echo "$CL" > "$W/clip-round$round.log"
		# A meeting can still happen on the way - the creep passes open ground, and the resident may
		# have been the one who moved. Reading the same two lines again costs one logcat and keeps the
		# gate honest about whichever beat happened last.
		OPENED=$(echo "$CL" | grep -o 'NPC open res_[a-z_]*' | tail -1)
		MET=$(echo "$CL" | grep -o 'NPC met res_[a-z_]* total=[0-9]*/[0-9]*' | tail -1)
	done
	sleep 2
	wait $rec 2>/dev/null
	adb -s "$S" pull /sdcard/harbour-$TAG.mp4 "$OUT/walk.mp4" >/dev/null 2>&1
	adb -s "$S" shell rm /sdcard/harbour-$TAG.mp4 >/dev/null 2>&1
	adb -s "$S" logcat -d -s godot:V > "$W/clip.log"; cat "$W/clip.log" >> "$L"
	TPSZ=$(stat -f %z "$OUT/walk.mp4" 2>/dev/null || echo 0)
	[ "$TPSZ" -gt 100000 ] && note "PASS clip recorded ($TPSZ B)" || { note "FAIL clip not recorded"; fail=1; }
	# Beat 1: a resident was actually met, by touch, in this clip.
	if [ -n "$MET" ]; then note "PASS resident met by touch: $MET (tap proof: ${OPENED:-no NPC open line})"
	else note "FAIL no 'NPC met' in the clip window: the walk never reached a resident (${OPENED:-dialogue never opened either})"; fail=1; fi
	# Beat 2: a discovery actually happened. Prefer the FOUND line; a build without it (the before
	# baseline) is judged on the engine's own found= counter rising, so the two builds are held to
	# the same outcome rather than to a log line that only one of them prints.
	FLINE=$(grep -o 'FOUND [a-z_0-9]* total=[0-9]*/[0-9]*' "$W/clip.log" | tail -1)
	F0=$(grep -o 'found=[0-9]*' "$W/clip.log" | head -1 | cut -d= -f2)
	F1=$(grep -o 'found=[0-9]*' "$W/clip.log" | tail -1 | cut -d= -f2)
	if [ -n "$FLINE" ]; then note "PASS discovery: $FLINE"
	elif [ "${F1:-0}" -gt "${F0:-0}" ]; then note "PASS discovery: found counter rose ${F0:-0} -> ${F1:-0} (no FOUND log line on this build)"
	else note "FAIL no discovery in the clip window (found= stayed at ${F1:-0})"; fail=1; fi
	note "clip beats: resident=${MET:-none}; discovery=${FLINE:-counter ${F0:-0} -> ${F1:-0}}"
fi

adb -s "$S" shell am force-stop "$PKG"
adb -s "$S" shell "run-as $PKG sh -c 'rm -f files/dev_args.txt'" >/dev/null 2>&1
P1=$(md5_of_player_save)
note "player save md5 after:  ${P1:-none}"
[ "${P0:-none}" = "${P1:-none}" ] && note "PASS player save untouched (md5 matches)" \
	|| { note "FAIL player save changed"; fail=1; }
# A match between the start and the end of ONE pass is not the guarantee that was asked for: it
# only proves nothing changed while we were watching, and a lane leak on an earlier day would sail
# straight through it. So the file is also compared against the vault copy taken before this whole
# pass existed, progress included, and any difference is a named FAIL rather than a footnote.
VAULT=${VAULT_SAVE:-build/save-vault/before-save_player.json}
if [ -f "$VAULT" ]; then
	adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" > "$W/player-after.json" 2>/dev/null
	SUM=$(python3 - "$VAULT" "$W/player-after.json" <<'PY'
import json, sys
try:
    a = json.load(open(sys.argv[1])); b = json.load(open(sys.argv[2]))
except Exception as e:
    print("unreadable %s" % e); sys.exit(0)
def n(d, k):
    v = d.get(k)
    return len(v) if isinstance(v, (list, dict)) else 0
diff = [k for k in sorted(set(a) | set(b)) if a.get(k) != b.get(k) and k != "fog"]
print("same" if not diff else "differs in: " + ", ".join(
    "%s(%d->%d)" % (k, n(a, k), n(b, k)) if isinstance(a.get(k), (list, dict)) or isinstance(b.get(k), (list, dict)) else k
    for k in diff))
PY
)
	VMD=$(md5 -q "$VAULT"); DMD=$(md5 -q "$W/player-after.json")
	if [ "$VMD" = "$DMD" ]; then note "PASS player save identical to the vault copy ($VAULT)"
	else
		# Different is not automatically damaged. A save legitimately grows when a human plays it,
		# so the hard failure here is the one that is actually a loss: fewer finds, fewer residents
		# met, or less story progress than the copy taken before this pass started. Everything else
		# is reported for a human to read, because "the file changed" without numbers is noise.
		LOSS=$(python3 - "$VAULT" "$W/player-after.json" <<'PY'
import json, sys
a = json.load(open(sys.argv[1])); b = json.load(open(sys.argv[2]))
lost = []
for k in ("found", "met", "quest", "abil", "flags"):
    va, vb = len(a.get(k) or {}), len(b.get(k) or {})
    if vb < va:
        lost.append("%s %d->%d" % (k, va, vb))
print(", ".join(lost))
PY
)
		note "NOTE player save differs from the vault copy: $SUM (it may simply have been played since the copy was taken)"
		if [ -n "$LOSS" ]; then note "FAIL player progress LOST against the vault copy: $LOSS"; fail=1
			# Undo loss, never undo growth. If a run reached the player lane, the rescued copy goes
			# straight back. If the save only grew (the owner played on the tablet, or a relaunch
			# settled a scene), restoring would delete real progress, so it is left alone and reported.
			if [ -s "$W/save_player.pre.json" ]; then
				adb -s "$S" shell am force-stop "$PKG"
				adb -s "$S" push "$W/save_player.pre.json" /data/local/tmp/sv.json >/dev/null 2>&1
				adb -s "$S" shell "run-as $PKG sh -c 'cp /data/local/tmp/sv.json files/save_player.json'" >/dev/null 2>&1
				adb -s "$S" shell rm /data/local/tmp/sv.json >/dev/null 2>&1
				RR="$(md5_of_player_save)"
				if [ "$RR" = "$(md5 -q "$W/save_player.pre.json")" ]; then
					note "RESTORED the play save to its pre-run state (md5 $RR); copy kept at build/save-vault/pre-$TAG-save_player.json"
				else
					note "restore attempted but md5 differs (pre $P0, now $RR) - repair by hand from build/save-vault/pre-$TAG-save_player.json"
				fi
			fi
		else note "PASS no player progress lost against the vault copy (found/met/quest/abil/flags all at or above it)"; fi
	fi
else
	note "note: no vault copy at $VAULT, so only in-pass stability was checked"
fi
LANEW=$(adb -s "$S" shell "run-as $PKG ls files" 2>/dev/null | tr -d '\r' | grep -c "save_$LANE.json")
note "test lane save present on device: save_$LANE.json x$LANEW (disposable, not the player's)"
echo "== frames: $OUT"; ls -1 "$OUT"
[ $fail -eq 0 ] && echo "HARBOUR PASS OK" || echo "HARBOUR PASS FAILED"
exit $fail