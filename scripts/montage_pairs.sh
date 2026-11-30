#!/bin/bash
# Pair before/after frames into one labelled board per scene.
#
#   ./scripts/montage_pairs.sh docs/evidence/m14c            # before/ + after/ in that folder
#   ./scripts/montage_pairs.sh docs/evidence/m14c M14c       # same, with a title
#
# Why this exists: every graphics milestone has to show "this is what it looked like, this is what
# it looks like now" at the same camera, and hand-assembling that in an editor is the step that
# gets skipped when a session runs long. Pairs are matched by file name, so a scene only appears
# when both halves exist; a before without an after is reported, never silently dropped.
#
# Output: <dir>/board-<scene>.png, plus <dir>/board-index.txt listing every pair and every
# unpaired file. Exit 0 when at least one pair was built and every before has an after.
set -u
cd "$(dirname "$0")/.." || exit 1
DIR=${1:?usage: montage_pairs.sh <evidence-dir> [title]}
TITLE=${2:-$(basename "$DIR")}
B="$DIR/before"
A="$DIR/after"

[ -d "$B" ] || { echo "ABORT: no $B"; exit 2; }
[ -d "$A" ] || { echo "ABORT: no $A"; exit 2; }
command -v magick >/dev/null || { echo "ABORT: ImageMagick (magick) not on PATH"; exit 2; }

INDEX="$DIR/board-index.txt"
: > "$INDEX"
built=0; missing=0

for before in "$B"/*.png; do
	[ -f "$before" ] || continue
	name=$(basename "$before" .png)
	after="$A/$name.png"
	out="$DIR/board-$name.png"
	if [ ! -f "$after" ]; then
		echo "MISSING after: $name" | tee -a "$INDEX"
		missing=$((missing + 1))
		continue
	fi
	# Pose sidecars: a pair is only a comparison if both halves were shot with the same arguments.
	# Without this check the 2026-11-30 run paired a journal panel with a dock and called it a board.
	BA="$B/$name.args"; AA="$A/$name.args"
	if [ -f "$BA" ] && [ -f "$AA" ]; then
		if ! cmp -s "$BA" "$AA"; then
			echo "MISMATCH $name: before='$(cat "$BA")' after='$(cat "$AA")'" | tee -a "$INDEX"
			missing=$((missing + 1))
			continue
		fi
	elif [ -f "$BA" ] || [ -f "$AA" ]; then
		echo "NO-SIDECAR $name: only one side recorded its pose, pairing unverified" | tee -a "$INDEX"
	fi
	# Equal heights, labels underneath, a 12 px gutter, and a hairline between the halves so the
	# seam is obvious when the two builds differ only in small props.
	magick \
		\( "$before" -resize x720 -background '#f4efe4' -gravity center -splice 0x36 \
			-pointsize 22 -fill '#3f3226' -annotate +0+8 'BEFORE' \) \
		\( "$after" -resize x720 -background '#f4efe4' -gravity center -splice 0x36 \
			-pointsize 22 -fill '#3f3226' -annotate +0+8 'AFTER' \) \
		+append "$out"
	if [ -f "$out" ]; then
		echo "PAIR $name -> $(basename "$out")" | tee -a "$INDEX"
		built=$((built + 1))
	fi
done

# After-frames with no before are also worth reporting: they usually mean the capture list drifted.
for after in "$A"/*.png; do
	[ -f "$after" ] || continue
	name=$(basename "$after" .png)
	[ -f "$B/$name.png" ] || echo "MISSING before: $name" | tee -a "$INDEX"
done

echo "$TITLE: $built pair(s) built, $missing before-frame(s) without an after" | tee -a "$INDEX"
[ "$built" -gt 0 ] && [ "$missing" -eq 0 ]
