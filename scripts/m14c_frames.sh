#!/bin/bash
# M14c matched-camera before/after frames: landmarks, people, sky and UI, ranks 3 to 5 of
# docs/GRAPHICS-1.0.md.
#   SIDE=before|after DEST=docs/evidence/m14c/before ./scripts/m14c_frames.sh
# Same shape as scripts/m14b_frames.sh: one script and one pose set for both sides, so every pair
# shares camera position, heading, hour and FOV by construction. The BEFORE side is captured on the
# working tree before the M14c edits land, the AFTER side after them. Desktop frames through
# run_desktop.sh SNAPSHOT at 1280x720; the tablet's own captures are the device gate's.
#
# The three panels are captured through shipped dev entry points, not mocks: --journal opens the
# Field Journal, --npc 0 --talk runs the real on_talk_pressed path, --mapopen opens the atlas.
set -u
cd "$(dirname "$0")/.."
SIDE="${SIDE:?SIDE=before|after}"
DEST="${DEST:-docs/evidence/m14c/$SIDE}"
[ "$SIDE" = before ] || [ "$SIDE" = after ] || { echo "SIDE must be before or after"; exit 2; }
mkdir -p "$DEST"
FAIL=0
# ONLY="a b" captures just those poses (used to add a pose to one side that has already run).
ONLY=${ONLY:-}
want() { [ -z "$ONLY" ] || case " $ONLY " in *" $1 "*) return 0 ;; esac; return 1; }
run_shot() {
	local name="$1" extra="$2"
	want "$name" || return 0
	rm -f "$HOME/Library/Application Support/Godot/app_userdata/Drift Isle/shot.png" \
		"build/godot-user/Drift Isle/shot.png" build/shot.png
	# WAIT must clear WORLD READY (~40 s desktop boot) plus the shotdelay: the shot countdown only
	# ticks once the world assembles, and a WAIT shorter than that ships SHOT=none for every frame.
	SNAPSHOT=1 WAIT=70 DRIFT_SAVE="m14c$SIDE" EXTRA="--fresh --lane m14c$SIDE --skip-title --shot --shotdelay 12 $extra" \
		./scripts/run_desktop.sh > "build/m14c_$name.log" 2>&1
	if grep -q "SHOT=build/shot.png" "build/m14c_$name.log"; then
		cp build/shot.png "$DEST/$name.png"
		# Sidecar: the pose this frame was actually shot at. The 2026-11-30 review found the
		# before set named from a newer list than it was captured from, so a pair can look right
		# and be two different scenes. montage_pairs.sh compares these and refuses a mismatch.
		printf '%s\n' "$extra" > "$DEST/$name.args"
		echo "$name|$extra" >> "$DEST/manifest.txt"
		echo "SHOT $name.$SIDE $(md5 -q "$DEST/$name.png")"
	else
		echo "SHOT $name.$SIDE FAILED"; FAIL=1
	fi
}
# Harbour noon/dusk/night, hollow noon, moor noon. Poses copied from scripts/m14b_frames.sh so the
# two milestones' pairs look at the same framings.
run_shot harbour-noon "--hour 12.0 --at 104,98 --face 118,105"
run_shot harbour-dusk "--hour 19.3 --at 104,98 --face 118,105"
run_shot harbour-night "--hour 23.0 --at 104,98 --face 118,105"
run_shot hollow-noon "--hour 12.0 --at -62,66 --face -2,96"
run_shot moor-noon "--hour 12.0 --at 95,-71 --face 95,-95"
# Rank 3's hero silhouettes need their own framings: the wide region poses are M14b's ground
# poses and point away from the buildings they now have to prove.
# The road pose (-76.4,47.5) sits inside the sage clumps in BOTH builds (measured 2026-11-30:
# before/1041ee5 shows the same canopy wall), so it proves nothing about the mill. The tarn-side
# clearing shows the mill's road face and its wheel in the pre-art build, so the pair there
# compares the mill, not the shrubs.
run_shot hollow-mill "--hour 12.0 --at -73.0,66.0 --face -76.8,60.0"
run_shot moor-lighthouse "--hour 12.0 --at -25.0,-73.0 --face -25.0,-92.0"
run_shot harbour-dock "--hour 12.0 --at 121.0,110.0 --face 122.0,96.0"
# Rank 4 wants a face you can read: the player stands in Maren's earshot and the camera rig holds
# the gameplay framing, so this is what a player sees when they walk up to a resident.
run_shot resident-noon "--hour 12.0 --npc 0"
# ...and the close-up itself: --posecloseup pulls the same gameplay rig to portrait distance, so
# the pair proves the face, scarf and hat up close rather than at conversational range.
run_shot resident-closeup "--hour 12.0 --npc 0 --posecloseup"
# Rank 5's three panels.
run_shot panel-journal "--hour 12.0 --at 104,98 --meetall --journal"
run_shot panel-dialogue "--hour 12.0 --npc 0 --talk"
run_shot panel-minimap "--hour 12.0 --at 104,98 --mapopen"
git rev-parse --short HEAD > "$DEST/capture-$SIDE.txt"
echo "side=$SIDE at $(git rev-parse --short HEAD)$(git diff --quiet || echo -dirty) via run_desktop.sh SNAPSHOT (desktop frames, 1280x720)" >> "$DEST/capture-$SIDE.txt"
[ $FAIL -eq 0 ] && echo "M14C FRAMES $SIDE ok" || { echo "M14C FRAMES $SIDE had failures"; exit 1; }
