#!/bin/bash
# M14d matched-camera before/after frames: sky cards, thumb cluster, panels and minimap ink,
# rank 5 of docs/GRAPHICS-1.0.md.
#   SIDE=before|after DEST=docs/evidence/m14d/before ./scripts/m14d_frames.sh
# Same shape as scripts/m14c_frames.sh: one script, one pose set, sidecar .args per frame so a
# pair cannot silently be two different scenes (montage_pairs.sh refuses mismatches). The BEFORE
# side is captured on the tree before the M14d edits land (HEAD at 5ca627b+), the AFTER side after.
# Desktop frames through run_desktop.sh SNAPSHOT at 1280x720; the tablet's own captures are the
# device batch's, under docs/evidence/m14d/tablet/.
set -u
cd "$(dirname "$0")/.."
SIDE="${SIDE:?SIDE=before|after}"
DEST="${DEST:-docs/evidence/m14d/$SIDE}"
[ "$SIDE" = before ] || [ "$SIDE" = after ] || { echo "SIDE must be before or after"; exit 2; }
mkdir -p "$DEST"
FAIL=0
# Ran shots, not planned shots: the final check refuses an "ok" with zero frames, which is
# what a want()-guard regression would otherwise ship silently.
SHOTS_RAN=0
# ONLY="a b" captures just those poses (used to re-shoot one frame on one side).
ONLY=${ONLY:-}
want() { if [ -z "$ONLY" ]; then return 0; fi; case " $ONLY " in *" $1 "*) return 0 ;; esac; return 1; }
run_shot() {
	local name="$1" extra="$2"
	want "$name" || return 0
	rm -f "$HOME/Library/Application Support/Godot/app_userdata/Drift Isle/shot.png" \
		"build/godot-user/Drift Isle/shot.png" build/shot.png
	# WAIT must clear WORLD READY (~40 s desktop boot) plus the shotdelay.
	SNAPSHOT=1 WAIT=70 DRIFT_SAVE="m14d$SIDE" EXTRA="--fresh --lane m14d$SIDE --skip-title --shot --shotdelay 12 $extra" \
		./scripts/run_desktop.sh > "build/m14d_$name.log" 2>&1
	if grep -q "SHOT=build/shot.png" "build/m14d_$name.log"; then
		cp build/shot.png "$DEST/$name.png"
		# run_desktop.sh sends the game's stdout to build/run.log; keep it per shot so the
		# engine's own fit lines (JOURNALFIT, ATLAS fit, HUDFIT) are evidence, not memory.
		cp build/run.log "$DEST/$name.log"
		printf '%s\n' "$extra" > "$DEST/$name.args"
		echo "$name|$extra" >> "$DEST/manifest.txt"
		SHOTS_RAN=$((SHOTS_RAN + 1))
		echo "SHOT $name.$SIDE $(md5 -q "$DEST/$name.png")"
	else
		echo "SHOT $name.$SIDE FAILED"; FAIL=1
	fi
}
# Sky, day and dusk, at the harbour pose M14b/M14c already use: the near cloud deck fills
# the upper band, so the card edges and the hour tint are the whole subject.
run_shot sky-day "--hour 12.0 --at 104,98 --face 118,105"
run_shot sky-dusk "--hour 18.9 --at 104,98 --face 118,105"
# Rank 5's three panels (the same poses M14c shot as its transferred before-frames).
run_shot panel-journal "--hour 12.0 --at 104,98 --meetall --journal"
run_shot panel-dialogue "--hour 12.0 --npc 0 --talk"
run_shot panel-minimap "--hour 12.0 --at 104,98 --mapopen"
# The thumb cluster with its prompt disc and first-use pills up (a resident in earshot raises
# TALK), at default text and at the shipped LARGE maximum: the overlap acceptance reads these.
run_shot hud-default "--hour 12.0 --npc 0"
run_shot hud-large "--hour 12.0 --npc 0 --textscale 1.18"
git rev-parse --short HEAD > "$DEST/capture-$SIDE.txt"
echo "side=$SIDE at $(git rev-parse --short HEAD)$(git diff --quiet || echo -dirty) via run_desktop.sh SNAPSHOT (desktop frames, 1280x720)" >> "$DEST/capture-$SIDE.txt"
[ $SHOTS_RAN -gt 0 ] || { echo "M14D FRAMES $SIDE produced zero frames"; exit 1; }
[ $FAIL -eq 0 ] && echo "M14D FRAMES $SIDE ok ($SHOTS_RAN frames)" || { echo "M14D FRAMES $SIDE had failures"; exit 1; }