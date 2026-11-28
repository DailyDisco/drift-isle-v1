#!/bin/bash
# M10 pose evidence: capture the seven shipped poses at gameplay distance plus one
# character close-up, through the shipped camera rig (the --pose dev rig pins yaw,
# pitch and distance so every frame shares one viewpoint; pose names go through the
# SAME _animate path play uses). Desktop frames, not tablet evidence.
#   DEST=docs/evidence/m10 ./scripts/pose_shots.sh
# Every run is a fresh isolated lane and purges the previous shot first, so a failed
# run can never re-ship the previous pose's pixels.
set -u
cd "$(dirname "$0")/.."
DEST="${DEST:-docs/evidence/m10}"
mkdir -p "$DEST"
FAIL=0
capture() {
	local name="$1" extra="$2"
	rm -f "$HOME/Library/Application Support/Godot/app_userdata/Drift Isle/shot.png" \
		"build/godot-user/Drift Isle/shot.png" "build/godot-user/shot.png" build/shot.png
	SNAPSHOT=1 WAIT=24 DRIFT_SAVE="m10p$name" EXTRA="--fresh --lane m10p$name --skip-title --shot --shotdelay 10 $extra" \
		./scripts/run_desktop.sh > "build/pose_$name.log" 2>&1
	if grep -q "SHOT=build/shot.png" "build/pose_$name.log" && grep -q "POSE armed=" "build/run.log"; then
		cp build/shot.png "$DEST/$name.png"
		# Persist the self-verifying boot line next to the frame: build/run.log is
		# overwritten by the next capture, so the claim must not live only there.
		grep -m1 "POSE armed" build/run.log | sed "s|^|$name: |" >> "$DEST/pose-armed.txt"
		echo "SHOT $name $(md5 -q "$DEST/$name.png")"
	else
		echo "SHOT $name FAILED"; FAIL=1
	fi
}
: > "$DEST/pose-armed.txt"
for p in idle walk run jump climb glide talk; do
	capture "pose_$p" "--hour 12.0 --pose $p"
done
capture "closeup" "--hour 12.0 --pose idle --posecloseup"
echo "poses at $(git rev-parse --short HEAD) via run_desktop.sh SNAPSHOT (desktop frames, 1280x720)" > "$DEST/pose-capture.txt"
[ $FAIL -eq 0 ] && echo "POSES ok" || { echo "POSES had failures"; exit 1; }