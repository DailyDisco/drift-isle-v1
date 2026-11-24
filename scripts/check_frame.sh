#!/bin/bash
# Objective sky checks on a captured frame, so the night-sky gate in verify_adhoc.sh is a
# number and not an opinion. ImageMagick only; no new dependencies.
#   check_frame.sh moon <png> -> night, sky side: a moon-sized blob and 100+ star blobs
#   check_frame.sh glow <png> -> sky brightens towards the horizon, 100+ star blobs
#   check_frame.sh night <png> -> night sky: 100+ star blobs and the ramp must not invert
#       (horizon band no darker than 0.75x the zenith band). The moon is in frame in these
#       shots and its halo lights the top band, so a strict >1 ratio is not achievable; the
#       pre-sky-shader frames measured 0.33 here, so this still fails the old build hard.
#   check_frame.sh day  <png> -> daytime sky: brightens towards the horizon AND the star
#       field is provably off (<= DAY_MAX star blobs). This is the no-regression half of
#       the night work: it fails if the stars leak into daylight or the sky goes flat.
#   check_frame.sh aurora <png> -> the ending sky: a green-dominant light feature of real
#       size in the upper sky (>= AUR_MIN px of 4x4 blocks), NOT a full-frame wash. The
#       share cap is what separates a curtain from fog: a sky gone pastel everywhere has
#       the count and not the feature.
# Sample box is x 18%..80%, y 5%..62% of the frame: that is sky and it is out of reach of
# the clock (top-left), the minimap (top-right) and the touch buttons (bottom).
set -u
MODE=${1:-glow}; F=${2:?usage: check_frame.sh moon|glow <png>}
[ -f "$F" ] || { echo "FRAMECHECK FAIL missing $F"; exit 1; }
command -v magick >/dev/null || { echo "FRAMECHECK FAIL ImageMagick missing"; exit 1; }
# Sample box: x 18%..80% keeps clear of the clock (top-left) and the minimap (top-right).
# The moon frame is nearly all sky, so it can be sampled tall; the horizon frame is sampled
# only near the top because the touch camera looks slightly down and the ground is not sky.
W=$(magick identify -format "%w" "$F"); H=$(magick identify -format "%h" "$F")
X=$((W * 18 / 100))
case "$MODE" in
	moon|day|night) Y=$((H * 5 / 100)); CH=$((H * 57 / 100)) ;;
	*)         Y=$((H * 4 / 100)); CH=$((H * 30 / 100)) ;;
esac
CW=$((W * 62 / 100))
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
magick "$F" -crop ${CW}x${CH}+${X}+${Y} +repage -colorspace Gray "$TMP/sky.png"

# Stars are small bright blobs; the moon is the one big blob, counted apart from them.
AREAS=$(magick "$TMP/sky.png" -threshold 58% \
	-define connected-components:area-threshold=3 -define connected-components:verbose=true \
	-connected-components 8 info:- 2>/dev/null \
	| awk '/^ +[0-9]+:/ && $1 != "0:" {print $4}' | sort -n)
STARS=$(echo "$AREAS" | awk '$1>=3 && $1<=1200 {n++} END{print n+0}')
MOON=$(echo "$AREAS" | tail -1); MOON=${MOON:-0}

# Readable night ramp: after a heavy blur (stars, puffs and noise wash out) the band near
# the horizon must be brighter than the band near the zenith.
BAND=$((CH / 6)); [ "$BAND" -lt 8 ] && BAND=8
magick "$TMP/sky.png" -blur 0x35 "$TMP/blur.png"
TOP=$(magick "$TMP/blur.png" -crop ${CW}x${BAND}+0+0 +repage -format "%[fx:mean]" info:)
HOR=$(magick "$TMP/blur.png" -gravity South -crop ${CW}x${BAND}+0+0 +repage -format "%[fx:mean]" info:)
GLOW=$(awk -v a="${HOR:-0}" -v b="${TOP:-0}" 'BEGIN{if(b<=0.0001)b=0.0001; printf "%.2f", a/b}')

# Clipping: the share of the UNBLURRED sky box sitting at or above 95% luminance. The ramp
# ratio can be satisfied by a frame whose sky is simply blown out - a day frame with both bands
# pinned at white still reports ~1.00 - so the ratio alone let a 95%-clipped noon frame through
# the door (docs/QUALITY-AUDIT.md). This is the metric that actually measures what a player sees.
CLIP=$(magick "$F" -crop ${CW}x${CH}+${X}+${Y} +repage -colorspace Gray -threshold 95% -format "%[fx:mean]" info:)

# Aurora: a green-dominant feature counted off raw RGB, every 4th pixel of a 4x4 box
# average. Text export, not a histogram: the criterion is per-pixel channel order.
AUR=-1; AUR_SHARE=-1
if [ "$MODE" = aurora ]; then
	magick "$F" -colorspace sRGB -crop ${CW}x$((H * 62 / 100))+${X}+${Y} +repage -scale 25% -depth 8 -define txt:compliance=SVG txt:- 2>/dev/null \
	> "$TMP/rgb.txt"
	read -r AUR AUR_SHARE <<EOF2
$(awk '
	/^# Colorspace:/ { next }
	/^# Channel depth:/ { next }
	/^# Channel geometry:/ { next }
	/^# Properties:/ { next }
	/^# Comments:/ { next }
	/^# / { next }            # SVG compliance pins values to 0-255; never sniff scale: a
	                          # "# Signature: 456..." hex line once poisoned SCALE to 456 and
	                          # a real tablet aurora frame scored green=0.
	/^[0-9]+,[0-9]+:/ {
		match($0, /\(([^)]*)\)/)
		split(substr($0, RSTART + 1, RLENGTH - 2), c, ",")
		r = c[1] / 255; g = c[2] / 255; b = c[3] / 255
		n++
		if (g > r + 0.06 && g > b + 0.03 && g > 0.16) k++
	}
	END { printf "%d %d", k + 0, n ? int(100 * k / n) : -1 }' "$TMP/rgb.txt")
EOF2
fi

ok=1
# The star count floor is a night criterion only; in day mode the stars must be absent,
# and in aurora mode the sky glow legitimately drowns them - aurora carries its own
# criteria below and deliberately does not read STARS.
[ "$MODE" = day ] || [ "$MODE" = aurora ] || { [ "$STARS" -ge 100 ] || ok=0; }
case "$MODE" in
	moon) awk -v m="$MOON" 'BEGIN{exit !(m>=1500)}' || ok=0 ;;
	glow) awk -v g="$GLOW" 'BEGIN{exit !(g>=1.05)}' || ok=0 ;;
	night) awk -v g="$GLOW" 'BEGIN{exit !(g>=0.75)}' || ok=0 ;;
	day) # Daytime sky: bright toward the horizon, no star leakage. Measured history of the
	     # ramp ratio: pre-Item9 device 1.05 / desktop 1.07; with authored trees the canopies
	     # brighten the top band - device 1.01 / desktop 1.02. Night frames sit at 0.87, so
	     # the 1.00 floor keeps the day/night separation with the new art in frame.
	     awk -v g="$GLOW" 'BEGIN{exit !(g>=1.00)}' || ok=0
	     awk -v s="$STARS" 'BEGIN{exit !(s<=60)}' || ok=0
	     # A daytime sky may not be a white sheet: at most 15% of the sky box may clip.
	     awk -v c="$CLIP" 'BEGIN{exit !(c<=0.15)}' || ok=0 ;;
	aurora) # A real feature, not a wash. Frames measured at TRUE 0-255 scale (SVG txt
		        # compliance - an earlier scale-sniffing bug inflated these numbers ~14x on
		        # frames whose Signature line began with digits): no-aurora night sky 0 px;
		        # desktop held ending view 32; desktop mid-fade 8; TABLET held ending view
		        # 1572 (2944x1840, denser curtain). Floor 20 separates real aurora from the
		        # 0-px control; cap 55% share so
		        # a pastel fog still fails while a low, partially-occluded curtain passes.
		      awk -v a="$AUR" 'BEGIN{exit !(a>=20)}' || ok=0
		      awk -v s="$AUR_SHARE" 'BEGIN{exit !(s>=0 && s<=55)}' || ok=0 ;;
	*) echo "unknown mode $MODE"; exit 2 ;;
esac
echo "FRAMECHECK $MODE stars=$STARS moon_area=$MOON zenith=${TOP} horizon=${HOR} glow_k=$GLOW clip=${CLIP} aur_px=$AUR aur_share=$AUR_SHARE $( [ $ok -eq 1 ] && echo OK || echo FAIL )"
# Exit status is the shell's, not the flag's: 0 = frame passed. (The flag is 1 on pass,
# so a plain `exit $ok` here inverted the result and would have failed the whole suite.)
[ $ok -eq 1 ] && exit 0 || exit 1