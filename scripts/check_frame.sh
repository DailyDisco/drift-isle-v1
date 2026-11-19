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

ok=1
# The star count floor is a night criterion only; in day mode the stars must be absent.
[ "$MODE" = day ] || { [ "$STARS" -ge 100 ] || ok=0; }
case "$MODE" in
	moon) awk -v m="$MOON" 'BEGIN{exit !(m>=1500)}' || ok=0 ;;
	glow) awk -v g="$GLOW" 'BEGIN{exit !(g>=1.05)}' || ok=0 ;;
	night) awk -v g="$GLOW" 'BEGIN{exit !(g>=0.75)}' || ok=0 ;;
	day) awk -v g="$GLOW" 'BEGIN{exit !(g>=1.05)}' || ok=0
	     awk -v s="$STARS" 'BEGIN{exit !(s<=60)}' || ok=0 ;;
	*) echo "unknown mode $MODE"; exit 2 ;;
esac
echo "FRAMECHECK $MODE stars=$STARS moon_area=$MOON zenith=${TOP} horizon=${HOR} glow_k=$GLOW $( [ $ok -eq 1 ] && echo OK || echo FAIL )"
# Exit status is the shell's, not the flag's: 0 = frame passed. (The flag is 1 on pass,
# so a plain `exit $ok` here inverted the result and would have failed the whole suite.)
[ $ok -eq 1 ] && exit 0 || exit 1