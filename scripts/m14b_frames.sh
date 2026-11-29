#!/bin/bash
# M14b matched-camera before/after frames: water and ground, ranks 1 and 2 of docs/GRAPHICS-1.0.md.
#   SIDE=before|after DEST=docs/evidence/m14b/before ./scripts/m14b_frames.sh
# Unlike board_shots.sh this never checks a commit out: the BEFORE side is captured on the working
# tree before the graphics edits land, the AFTER side after them, on one script and one pose set, so
# every pair shares camera position, heading, hour and FOV by construction. Desktop frames through
# run_desktop.sh SNAPSHOT; the tablet evidence for the milestone is the gate's own screenshots.
set -u
cd "$(dirname "$0")/.."
SIDE="${SIDE:?SIDE=before|after}"
DEST="${DEST:-docs/evidence/m14b/$SIDE}"
[ "$SIDE" = before ] || [ "$SIDE" = after ] || { echo "SIDE must be before or after"; exit 2; }
mkdir -p "$DEST"
FAIL=0
run_shot() {
	local name="$1" extra="$2"
	rm -f "$HOME/Library/Application Support/Godot/app_userdata/Drift Isle/shot.png" \
		"build/godot-user/Drift Isle/shot.png" build/shot.png
	# WAIT must clear WORLD READY (~40 s desktop boot) plus the shotdelay: the shot countdown only
	# ticks once the world assembles, and a WAIT shorter than that ships SHOT=none for every frame.
	SNAPSHOT=1 WAIT=70 DRIFT_SAVE="m14b$SIDE" EXTRA="--fresh --lane m14b$SIDE --skip-title --shot --shotdelay 12 $extra" \
		./scripts/run_desktop.sh > "build/m14b_$name.log" 2>&1
	if grep -q "SHOT=build/shot.png" "build/m14b_$name.log"; then
		cp build/shot.png "$DEST/$name.png"
		echo "SHOT $name.$SIDE $(md5 -q "$DEST/$name.png")"
	else
		echo "SHOT $name.$SIDE FAILED"; FAIL=1
	fi
}
# Harbour noon/dusk/night, hollow noon, moor noon. Poses copied from board_shots.sh so the
# board and this milestone's pairs look at the same framings.
run_shot harbour-noon "--hour 12.0 --at 104,98 --face 118,105"
run_shot harbour-dusk "--hour 19.3 --at 104,98 --face 118,105"
run_shot harbour-night "--hour 23.0 --at 104,98 --face 118,105"
run_shot hollow-noon "--hour 12.0 --at -62,66 --face -2,96"
# The board's moor pose (95,-85) parks the camera INSIDE the round tower's drum - the frame is
# one cream wall. M14b wants the heather table, so the camera stands 14 m south of the tower
# and looks north through it: foreground heather and grounded rocks, tower, then the far rim.
run_shot moor-noon "--hour 12.0 --at 95,-71 --face 95,-95"
git rev-parse --short HEAD > "$DEST/capture-$SIDE.txt"
echo "side=$SIDE at $(git rev-parse --short HEAD)$(git diff --quiet || echo -dirty) via run_desktop.sh SNAPSHOT (desktop frames, 1280x720)" > "$DEST/capture-$SIDE.txt"
[ $FAIL -eq 0 ] && echo "M14B FRAMES $SIDE ok" || { echo "M14B FRAMES $SIDE had failures"; exit 1; }
