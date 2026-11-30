#!/bin/bash
# Frame-budget attribution for docs/POLISH-BRIEF.md Phase 1.
#
# The brief asks which system the primitives and draw calls actually belong to, and forbids
# guessing at a look change. The engine already carries per-system A/B switches (--skioff,
# --wateroff, --grassoff, --shadowoff, --noadjust) and a scripted walk (--demo), so the honest
# instrument is: same build, same pinned hour, same scripted route, one system hidden per run,
# and take the median of the engine's own PERF lines. Whatever drops when a system goes away is
# what that system was costing.
#
#   ./scripts/prim_ab.sh                 all six configs
#   DUR=120 CONFIGS="base grassoff" ./scripts/prim_ab.sh
#   DUR=60 ROUTE=at CONFIGS="base wateroff noscene" ./scripts/prim_ab.sh
#
# ROUTE=at parks the player on one spot (AT=x,z, looking toward ATFACE=x,z, default Lantern Cove)
# instead of walking the scripted route, and swaps the route guard for a park guard: the engine has to
# print DEVAT and the last PERF position has to still be that spot. Use it to bill a place, because a
# session median hides a local cost - the cove holds 39% of its samples under 55 while the island
# median sits at 60 fps - and a 60 s park run answers in five minutes what a 15 min session only
# answers in the average.
#
# Save-safe by construction: every launch is `--fresh --lane polish`, the run aborts if the
# engine did not report that lane, and the player's own save md5 is checked before and after.
set -u
cd "$(git rev-parse --show-toplevel)"
S=${DEVICE:-TABLET_SERIAL}
PKG=com.craftdigital.driftisle
LANE=${LANE:-polish}
OUT=${OUT:-docs/evidence/polish}
ACTIVITY=$PKG/com.godot.game.GodotAppLauncher
W=${W:-build/ab}   # overridable so a stubbed test run can never share scratch with a live one
DUR=${DUR:-90}
HOUR=${HOUR:-12.0}   # engine clock to pin. The 15-min session runs at hour 10, so reproducing its dips
                     # needs this axis: shadows are short at noon and long at ten.
HOURF=$(printf '%.2f' "$HOUR")   # one value for the args, the guard and the table
CONFIGS=${CONFIGS:-"base skioff wateroff grassoff shadowoff noadjust"}
ROUTE=${ROUTE:-demo}      # demo = walk the scripted route; at = stand still on one spot
# M7 made the app boot into a title screen, and dev_args.txt has to say so or every run here parks on
# the title and the lane guard aborts (measured: a 2026-11-29 probe died with "engine is not in lane
# 'polish'" on a build where the world never assembled). Every route below is world-side, so the skip
# is the default; SKIPTITLE=0 exists for the M13 onboarding arms, which need the title.
SKIP=""
[ "${SKIPTITLE:-1}" = "1" ] && SKIP=" --skip-title"
AT=${AT:--60,120}         # where to stand for ROUTE=at (Lantern Cove, the measured dip spot)
ATFACE=${ATFACE:--60,170} # and which way to look from there (out to sea)
mkdir -p "$W" "$OUT/ab"

# An abort must not leave the game running: a parked instance is the difference between the next
# admitted batch starting and the device guard refusing it ("game still running on tablet"), which
# costs a full idle cycle to clear by hand. One force-stop on every exit path, success or die.
# ...and clear files/dev_args.txt: test flags that outlive their run boot the next normal launch into a
# disposable lane, and to the owner their island then looks gone.
trap 'adb -s "$S" shell am force-stop $PKG >/dev/null 2>&1 </dev/null; adb -s "$S" shell "run-as $PKG rm -f files/dev_args.txt" >/dev/null 2>&1 </dev/null' EXIT
die() { echo "AB ABORT: $1"; exit 1; }
player_md5() { adb -s "$S" exec-out "run-as $PKG cat files/save_player.json" 2>/dev/null | md5 | tr -d ' '; }
wake() {
	adb -s "$S" shell settings put system screen_off_timeout 2147473647 >/dev/null 2>&1
	adb -s "$S" shell input keyevent KEYCODE_WAKEUP >/dev/null 2>&1; sleep 1
	adb -s "$S" shell wm dismiss-keyguard >/dev/null 2>&1; sleep 1
}

MD5_PRE=$(player_md5)
case "$ROUTE" in
	demo) ROUTEFLAGS="--demo" ;;
	at)   ROUTEFLAGS="--at $AT --face $ATFACE" ;;
	wade) ROUTEFLAGS="--at $AT --face $ATFACE --wade" ;;   # park IN the wading band (phase 4 close-out: the floor's dips are wading-state)
	*)    die "unknown ROUTE '$ROUTE' (demo at wade)" ;;
esac
TSV=$OUT/ab/attribution.tsv
# The parked spot belongs in the provenance line for BOTH parked routes. A wade row without its
# coordinates and heading cannot be reproduced, and a wade table that does not say where it stood
# was exactly what the phase-4 close-out had to discard.
SPOT=""
case "$ROUTE" in at|wade) SPOT=" parked at $AT facing $ATFACE";; esac
HDR="# Frame-budget attribution ($S, commit $(git rev-parse --short HEAD)$(git diff --quiet || echo -dirty), hour pinned $HOURF, route $ROUTE$SPOT, ${DUR}s per run, medians of the engine PERF line, one system hidden per run)"
# The provenance line belongs IN the table: it is what tells a reader next month which build, hour and
# route a row came from. It had been computed and quietly dropped, which is why no table in
# docs/evidence/polish/ carries one. Written only when the table is created, so a second invocation
# appending to the same OUT still keeps the rows of the first.
[ -f "$TSV" ] || { printf "%s\n" "$HDR"; printf "config\tflags\tfps_med\tfps_min\tdraw_med\tdraw_max\tprim_med\tprim_max\tvram_med\tsamples\n"; } > "$TSV"

run() {
	local label="$1"; shift
	local flags="$*"
	adb -s "$S" shell am force-stop $PKG >/dev/null 2>&1
	adb -s "$S" shell "run-as $PKG sh -c 'mkdir -p files && echo \"--fresh --lane $LANE --hour $HOURF $ROUTEFLAGS$SKIP --abilities $flags --devprint\" > files/dev_args.txt'" \
		|| die "$label: could not write dev args"
	adb -s "$S" logcat -c >/dev/null 2>&1
	adb -s "$S" shell am start -S -n "$ACTIVITY" >/dev/null 2>&1 || die "$label: launch failed"
	wake
	sleep "$DUR"
	adb -s "$S" logcat -d -s godot:V > "$W/$label.log" 2>/dev/null
	grep -q "SAVE lane=$LANE" "$W/$label.log" || die "$label: engine is not in lane '$LANE'"
	grep -q "CLOCK pinned hour=$HOURF" "$W/$label.log" \
		|| die "$label: clock is not pinned to hour $HOURF"
	# The route prints "DEMO climb start", "DEMO climb y0=", "DEMO glide start", "DEMO DONE"
	# (world.gd:2133-2152) and "DEMOFAIL no cliff found" when it cannot even begin - the marker has
	# a space, not an underscore, which is why the first version of this guard scored zero markers
	# on a route that was running fine. Two markers minimum: a route that starts and then stands
	# still (no gloves, no cloak) would otherwise bill a parked player as a cheap frame budget.
	if [ "$ROUTE" = demo ]; then
		grep -q "DEMOFAIL" "$W/$label.log" && die "$label: the scripted route gave up (DEMOFAIL no cliff found)"
		local nd; nd=$(grep -c "DEMO " "$W/$label.log")
		[ "$nd" -ge 2 ] || die "$label: only $nd DEMO markers, the scripted route never really ran"
		grep "DEMO " "$W/$label.log" > "$W/$label.demo.txt" 2>/dev/null
	else
		# Parked: DEVAT is the engine's own word for "the --at teleport landed" (world.gd:743), and
		# the last PERF position is kept as proof the player was still there when the samples were
		# taken. Without this a run that failed to move off the spawn point would bill the harbour.
		grep -q "DEVAT player=" "$W/$label.log" \
			|| die "$label: no DEVAT line, the parked player never landed at $AT"
		grep "PERF " "$W/$label.log" | tail -1 > "$W/$label.park.txt" 2>/dev/null
		# ROUTE=wade parks IN the wading band, and the engine says whether it managed it:
		# `AB wade=1 depth=` versus `AB wade=0 ... falling back to land`. Without this guard a
		# point that is not actually wading bills dry ground while the table says "route wade",
		# which is the exact failure the phase-4 close-out had to throw a run away for.
		if [ "$ROUTE" = wade ]; then
			grep -q "AB wade=1 depth=" "$W/$label.log" \
				|| die "$label: the --wade park did not land in the wading band ($(grep -o 'AB wade=0[^)]*' "$W/$label.log" | head -1)); a dry park cannot bill the wading state"
		fi
	fi
	local n; n=$(grep -c "PERF " "$W/$label.log")
	[ "$n" -ge 15 ] || die "$label: only $n PERF samples, too few to take a median"
	python3 - "$label" "$flags" "$W/$label.log" "$TSV" <<'PY'
import re, statistics, sys
label, flags, log, tsv = sys.argv[1:5]
fps, draw, prim, vram = [], [], [], []
for ln in open(log, errors="ignore"):
    m = re.search(r"PERF fps=(\d+) draw=(\d+) prim=(\d+) vram=([\d.]+)", ln)
    if m:
        fps.append(int(m.group(1))); draw.append(int(m.group(2)))
        prim.append(int(m.group(3))); vram.append(float(m.group(4)))
# The first samples are the load frame and the route has not started yet; drop the first three
# so a run is compared against the same part of the walk as every other run.
fps, draw, prim, vram = fps[3:], draw[3:], prim[3:], vram[3:]
row = [label, flags or "-", str(int(statistics.median(fps))), str(min(fps)),
       str(int(statistics.median(draw))), str(max(draw)),
       str(int(statistics.median(prim))), str(max(prim)),
       "%.1f" % statistics.median(vram), str(len(fps))]
open(tsv, "a").write("\t".join(row) + "\n")
print("  %-10s fps %s/%s  draw %s/%s  prim %s/%s  vram %s  n=%s" % tuple([label] + row[2:]))
PY
	[ $? -eq 0 ] || die "$label: the PERF parser failed, so this config contributed no row"
	adb -s "$S" shell "run-as $PKG sh -c 'rm -f files/dev_args.txt'" >/dev/null 2>&1
	adb -s "$S" shell am force-stop $PKG >/dev/null 2>&1
}

echo "== prim/draw attribution, lane $LANE, ${DUR}s per config =="
for c in $CONFIGS; do
	case "$c" in
		base)      run base "" ;;
		skioff)    run skioff "--skioff" ;;
		wateroff)  run wateroff "--wateroff" ;;
		grassoff)  run grassoff "--grassoff" ;;
		shadowoff) run shadowoff "--shadowoff" ;;
		noadjust)  run noadjust "--noadjust" ;;
		norim)     run norim "--norim" ;;
		novig)     run novig "--novig" ;;
		fov)       run fov "--fov 56" ;;   # owner decision 2: the shipped look at review FOV 56
		terwrap)   run terwrap "--terwrap" ;;   # phase 2 row 4: wrap diffuse on the terrain family
		propwrap)  run propwrap "--propwrap" ;; # phase 2 row 4: wrap diffuse on the cached prop materials
		folgrad)   run folgrad "--folgrad" ;;   # phase 2 row 4: canopy vertical gradient
		foljit)    run foljit "--foljit" ;;     # phase 2 row 4: canopy per-instance value break
		tergrad)   run tergrad "--tergrad" ;;   # phase 2 row 4: terrain vertex-colour gradient (CPU side)
		row3look)  run row3look "--nowrap --nofolgrad --nofoljit --notergrad" ;;  # row 4 kept -> this is the pre-row-4 look, same build
		seamerge)  run seamerge "--seamerge" ;;   # phase 2 row 5: ease the sea-line instead of snapping it
		noseamerge) run noseamerge "--noseamerge" ;;  # row 5 shipped the merge; this A/Bs back to the snap
		foamcell)  run foamcell "--foamcell" ;;    # phase 2 row 5: foam phase + depth dither off the world grid
		oldfoam)   run oldfoam "--oldfoam" ;;      # M14b rank 1 shipped the seamless noise tile; this A/Bs back to the pre-M14b world-cell hashes (the square lattice)
		nosea)     run nosea "--nosea" ;;          # M14b rank 1: authored cream noon fog back, prices the teal sea/sky separation
		seacol)    run seacol "--seacol" ;;        # M14b rank 1: full-strength fog pull, the look-read extreme
		nowetband) run nowetband "--nowetband" ;;  # M14b rank 1 shipped the wet-sand vertex band; this A/Bs back to dry sand to the waterline
		nocontact) run nocontact "--nocontact" ;;    # M14b rank 2 shipped the batched contact layer; this removes it to price the layer
		wetband)   run wetband "--wetband" ;;      # phase 2 row 5: wet sand band, baked into terrain vertices
		row5look)  run row5look "--seamerge --foamcell --wetband" ;;  # all three row-5 changes together, same build
		hudpass)   die "arm 'hudpass' is shipped default since row 1; use notouchfix to A/B it back" ;;
		mouseguard) die "arm 'mouseguard' is shipped default since row 1; use notouchfix to A/B it back" ;;
		two_finger_fix) die "arm 'two_finger_fix' is shipped default since row 1; use notouchfix" ;;
		notouchfix) run notouchfix "--nohudpass --nomouseguard" ;;  # phase 3 row 1 shipped the fix; this A/Bs back
		feel)      die "arm 'feel' is shipped default since row 2; use nofeel to A/B it back" ;;
		nofeel)    run nofeel "--nofeel" ;;  # phase 3 row 2 shipped feel; this A/Bs the old numbers back
		pad)       die "arm 'pad' is shipped default since row 3; use nopad to A/B it back" ;;
		nopad)     run nopad "--nopad" ;;  # phase 3 row 3 shipped the pad maps; this A/Bs them back
		vramrep)   run vramrep "--vramreport" ;;  # phase 4 item 1 instrument: video-memory census pass inside a normal session
		ritwalk)   run ritwalk "--ritwalk" ;;  # M11 staging arm: pot-side hold; frame-bills the daily layer's props with the prompt up
		schedtest) run schedtest "--schedtest" ;;  # M12 staging arm: the scripted schedule walk on device
		ob)        run ob "--ob --fresh --lane onboardo" ;;  # M13 staging arm: arrival beats with the hint clock running
		obdemo)    run obdemo "--obdemo --fresh --lane onboardo" ;;  # M13 staging arm: ONBOARD line self-test on device
		glyph)     die "arm 'glyph' is shipped default since row 4; use noglyph to A/B it back" ;;
		noglyph)   run noglyph "--noglyph" ;;  # phase 3 row 4 shipped device-following prompts; this pins them to touch
		hudclassic) run hudclassic "--hudclassic" ;;  # phase 4 item 2 shipped round icon buttons + stamina ring; this restores the old pills+band to price them
		hudfit)    run hudfit "--hudfit" ;;  # M14d overlap/offscreen audit (frame-neutral: it prints HUDFIT lines, it changes no pixels)
		mapclassic) run mapclassic "--mapclassic" ;;  # phase 4 item 3 shipped parchment atlas + ink contours; this restores the old relief bake to price it
		nofog)     run nofog "--nofog" ;;
		ramp)      run ramp "--ramp 0.32" ;;
		zenith)    run zenith "--zenith 0.6" ;;
		nohud)     run nohud "--nohud" ;;
		noscene)   run noscene "--noscene" ;;
		*)         die "unknown config '$c' (base skioff wateroff grassoff shadowoff noadjust norim novig fov nofog ramp zenith nohud noscene terwrap propwrap folgrad foljit tergrad row3look seamerge noseamerge foamcell wetband nowetband nocontact oldfoam nosea seacol row5look notouchfix nofeel nopad)" ;;
	esac
done

MD5_POST=$(player_md5)
echo "player save md5 pre=$MD5_PRE post=$MD5_POST"
[ "$MD5_PRE" = "$MD5_POST" ] || die "player save changed during attribution ($MD5_PRE -> $MD5_POST)"
echo "table: $TSV"
echo "AB DONE"