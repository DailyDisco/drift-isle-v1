#!/bin/bash
# Capture (or refresh) the eight before/after shots into a target directory.
#   SIDE=before|after DEST=docs/style/before-after [SHAPE=--at] ./scripts/board_shots.sh
# BEFORE=756cc41 checks the given commit out (detached), captures, and returns to the
# previous ref even if a run fails. The AFTER side must be run at the FINAL commit.
# Every frame is a desktop capture (run_desktop.sh SNAPSHOT): the board documents the
# look, and the board README must say so - it is not tablet evidence.
set -u
cd "$(dirname "$0")/.."
SIDE="${SIDE:?SIDE=before|after}"
DEST="${DEST:-docs/style/before-after}"
BEFORE="${BEFORE:-}"
mkdir -p "$DEST"
prev_ref=""
if [ "$SIDE" = "before" ]; then
	[ -n "$BEFORE" ] || { echo "before side needs BEFORE=<commit>"; exit 2; }
	# Tracked-clean only: this helper file itself is untracked while checking out the baseline.
	[ -z "$(git status --porcelain --untracked-files=no)" ] || { echo "tracked tree must be clean to check out $BEFORE"; exit 2; }
	prev_ref=$(git symbolic-ref --quiet --short HEAD || git rev-parse HEAD)
	git checkout -q --detach "$BEFORE" || { git checkout -q "$prev_ref"; echo "checkout failed"; exit 2; }
fi
restore() { [ -n "$prev_ref" ] && git checkout -q "$prev_ref"; }
trap restore EXIT
# name | extra args (all runs: fresh isolated lane, shot after the world has built)
run_shot() {
	local name="$1" extra="$2"
	# Purge the app_userdata shot here too: the run_desktop.sh at the BASELINE commit did
	# not, so a failed baseline run would silently re-ship the previous frame.
	rm -f "$HOME/Library/Application Support/Godot/app_userdata/Drift Isle/shot.png"
	SNAPSHOT=1 WAIT=26 DRIFT_SAVE=boardlane EXTRA="--skip-title --shot --shotdelay 10 $extra" \
		./scripts/run_desktop.sh > "build/board_$name.log" 2>&1
	if grep -q "SHOT=build/shot.png" "build/board_$name.log"; then
		cp build/shot.png "$DEST/$name.$SIDE.png"
		echo "SHOT $name.$SIDE $(md5 -q "$DEST/$name.$SIDE.png")"
	else
		echo "SHOT $name.$SIDE FAILED"; FAIL=1
	fi
}
FAIL=0
run_shot harbour-noon   "--fresh --lane boardlane --hour 12.0 --at 104,98 --face 118,105"
run_shot harbour-dusk   "--fresh --lane boardlane --hour 19.3 --at 104,98 --face 118,105"
run_shot night          "--fresh --lane boardlane --hour 23.0 --at 104,98 --face 118,105"
run_shot aerial-day     "--fresh --lane boardlane --hour 12.0 --aerial"
run_shot moor           "--fresh --lane boardlane --hour 17.0 --at 95,-85 --face 105,-40"
run_shot hollow         "--fresh --lane boardlane --hour 17.0 --at -62,66 --face -2,96"
run_shot lake-shore     "--fresh --lane boardlane --hour 18.5 --at 12,110 --face -2,96"
run_shot peak           "--fresh --lane boardlane --hour 12.0 --at -90,-95 --face -80,-70"
# The board is a desktop comparison - say it in the file next to the frames, not just here.
echo "side=$SIDE at $(git rev-parse --short HEAD) via run_desktop.sh SNAPSHOT (desktop frames, 1280x720)" > "$DEST/capture-$SIDE.txt"
[ $FAIL -eq 0 ] && echo "BOARD $SIDE ok" || { echo "BOARD $SIDE had failures"; exit 1; }