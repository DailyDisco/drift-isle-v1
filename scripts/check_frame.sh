#!/bin/bash
# Objective sky checks on a captured frame, so the night-sky gate in verify_adhoc.sh is a
# number and not an opinion. ImageMagick only; no new dependencies.
#   check_frame.sh moon <png> -> night, sky side: a moon-sized blob and 100+ star blobs
#   check_frame.sh glow <png> -> sky brightens towards the horizon, 100+ star blobs
#   check_frame.sh night <png> -> night sky: 100+ star blobs and the ramp must not invert
#       (horizon band no darker than 0.75x the zenith band). The moon is in frame in these
#       shots and its halo lights the top band, so a strict >1 ratio is not achievable; the
#       pre-sky-shader frames measured 0.33 here, so this still fails the old build hard.
#   check_frame.sh day  <png> -> daytime sky, sampled by SKY GEOMETRY since 2026-11-24: locate the
#       horizon row, then require the sky to brighten toward it (dome_ramp >= 1.00), the star field to
#       stay off in the sky region (<= 60 blobs) and the sky region not to be a white sheet (clip <=
#       15% at or above 95% luminance). A frame whose horizon cannot be found fails outright: no
#       visible horizon line is the defect this gate exists to catch. See the day block below for what
#       each renamed field measures; `surf_over_sky` is reported, never gated.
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
	moon|night) Y=$((H * 5 / 100)); CH=$((H * 57 / 100)) ;;
	*)         Y=$((H * 4 / 100)); CH=$((H * 30 / 100)) ;;
esac
CW=$((W * 62 / 100))
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# -----------------------------------------------------------------------------------------
# DAY MODE, REBUILT (owner decision 2026-11-24): sample by sky geometry, not by a fixed box.
# The old box (y 5%..62%) was frame-relative, so on these downward-pitched capture poses its
# TOP band landed on near-horizon sky and its HOR band landed on sea and land *below* the
# horizon: the labels were misnomers, `glow_k` was really sea-over-sky, and the whole verdict
# moved with FOV (the same palette read 1.02 at FOV 62 and 0.99 at FOV 56 with no palette
# change). It also missed the defect it exists to catch: QUALITY-AUDIT records a day frame
# whose sky box was 94.9% white failing as an "inverted ramp", and `after/harbour/dock-day.jpg`
# still passes the box gate with 47% of its pixels clipped.
#
# Now: find the horizon row, then measure the sky against itself.
#   horizon    the row where the smoothed luminance profile falls off the bright band that sits
#              just above the water line. No such row means no visible horizon line, which IS the
#              audit defect, so an undetected horizon fails rather than falling back to a box.
#   sky_high   sky well above the horizon (0.30H..0.22H above it), blurred: the dome's top value
#   sky_low    sky just above the horizon (0.085H..0.030H above it), blurred: the horizon glow
#   surface    what sits below the horizon (0.035H..0.130H below it), blurred: sea or land
#   dome_ramp  sky_low / sky_high. The quantity the gate always meant: does the sky brighten
#              toward the horizon. Renamed, because the old name `glow_k` measured otherwise.
#   surf_over_sky  surface / sky_low. Reported, never gated: it is a property of what the camera
#              happens to be pointed at, exactly like draw calls and fps min under the amendment.
#   clip       share of the SKY REGION ONLY (frame top to horizon, x 18%..80%) at or above 95%
#              luminance. The old box sampled below the horizon, so a blown dome could hide.
#   stars      small bright blobs in the sky region: daylight may not leak the star field.
# Bands scale with frame height, not with FOV, and they ride the horizon, so the measurement
# follows the camera instead of fighting it. Floor and caps are the old ones (1.00 / 60 / 0.15)
# so this stays the same gate with better eyes, not a softer one.
# -----------------------------------------------------------------------------------------
if [ "$MODE" = day ]; then
	magick "$F" -colorspace Gray -crop ${CW}x${H}+${X}+0 +repage -resize 1x240! -depth 8 \
		-define txt:compliance=SVG txt:- > "$TMP/prof.txt" 2>/dev/null
	# -define txt:compliance=SVG pins the values to 0-255; the aurora block below documents why
	# (a hex "# Signature:" line whose digits were scraped once poisoned a scale factor ~14x).
	read -r HZ HZP FB Y1 HH Y2 HL Y3 SH Y4 CL <<EOF2
$(awk -v H="$H" '
		/^[0-9]+,[0-9]+:/ {
			match($0, /\(([^)]*)\)/)
			split(substr($0, RSTART + 1, RLENGTH - 2), c, ",")
			v[n++] = c[1] / 255
		}
		END {
			if (n < 60) { print "-1 0 1 0 8 0 8 0 8 0 8"; exit }
			for (i = 0; i < n; i++) { s = 0; k = 0
				for (j = i - 2; j <= i + 2; j++) if (j >= 0 && j < n) { s += v[j]; k++ }
				sm[i] = s / k }
			lo = int(n * 0.04); hi = int(n * 0.85); if (hi >= n) hi = n - 1
			mx = -1; mn = 2; ib = lo
			for (i = lo; i <= hi; i++) { if (sm[i] > mx) { mx = sm[i]; ib = i }
				if (sm[i] < mn) mn = sm[i] }
			rng = mx - mn; if (rng < 0.05) rng = 0.05
			drop = 0.03 * rng; if (drop < 0.012) drop = 0.012
			th = mx - drop
			hz = -1
			for (i = ib + 2; i < int(n * 0.94); i++) if (sm[i] <= th) { hz = i; break }
			if (hz < 0) { print "-1 0 1 0 8 0 8 0 8 0 8"; exit }
			hzpx = int(hz * H / n)
			y1 = hzpx - int(0.30 * H); hh = int(0.08 * H)
			if (y1 < int(0.02 * H)) { y1 = int(0.02 * H)
				hh = hzpx - y1 - int(0.10 * H); if (hh < 8) hh = 8 }
			y2 = hzpx - int(0.085 * H); hl = int(0.055 * H)
			if (y2 < int(0.02 * H)) { y2 = int(0.02 * H)
				hl = hzpx - y2 - int(0.02 * H); if (hl < 8) hl = 8 }
			y3 = hzpx + int(0.035 * H); sh = int(0.095 * H)
			if (y3 + sh > H) sh = H - y3 - 1; if (sh < 8) sh = 8
			y4 = int(0.02 * H); cl = hzpx - y4; if (cl < 8) cl = 8
			printf "%d %.1f 0 %d %d %d %d %d %d %d %d\n", hzpx, 100 * hz / n, y1, hh, y2, hl, y3, sh, y4, cl
		}' "$TMP/prof.txt")
EOF2
	FB=${FB:-1}
	if [ "$FB" -eq 1 ]; then
		# No horizon line to find: the sky and everything under it are one sheet. That is the
		# pre-756cc41 defect named in QUALITY-AUDIT ("horizon line invisible"), so it fails here
		# instead of being scored against a box that would only guess where the sky ended.
		echo "FRAMECHECK day stars=-1 sky_high=- sky_low=- surface=- dome_ramp=- surf_over_sky=- clip=- horizon_px=-1 horizon_pct=0.0 fallback=1 FAIL"
		exit 1
	fi
	blend() { magick "$F" -colorspace Gray -crop ${CW}x$2+${X}+$1 +repage -blur 0x9 -format "%[fx:mean]" info:; }
	SKY_HI=$(blend "$Y1" "$HH"); SKY_LO=$(blend "$Y2" "$HL"); SURF=$(blend "$Y3" "$SH")
	RAMP=$(awk -v a="${SKY_LO:-0}" -v b="${SKY_HI:-0}" 'BEGIN{if(b<=0.0001)b=0.0001; printf "%.2f", a/b}')
	SOS=$(awk -v a="${SURF:-0}" -v b="${SKY_LO:-0}" 'BEGIN{if(b<=0.0001)b=0.0001; printf "%.2f", a/b}')
	CLIP=$(magick "$F" -colorspace Gray -crop ${CW}x${CL}+${X}+${Y4} +repage -threshold 95% -format "%[fx:mean]" info:)
	magick "$F" -colorspace Gray -crop ${CW}x${CL}+${X}+${Y4} +repage -threshold 58% \
		-define connected-components:area-threshold=3 -define connected-components:verbose=true \
		-connected-components 8 info:- 2>/dev/null | awk '/^ +[0-9]+:/ && $1 != "0:" {print $4}' \
		| awk '$1>=3 && $1<=1200 {n++} END{print n+0}' > "$TMP/stars"
	STARS=$(cat "$TMP/stars")
	dok=1
	awk -v g="$RAMP" 'BEGIN{exit !(g>=1.00)}' || dok=0     # the dome brightens toward its horizon
	awk -v s="$STARS" 'BEGIN{exit !(s<=60)}' || dok=0      # the star field stays off in daylight
	awk -v c="$CLIP" 'BEGIN{exit !(c<=0.15)}' || dok=0     # and is not a white sheet
	echo "FRAMECHECK day stars=$STARS sky_high=$SKY_HI sky_low=$SKY_LO surface=$SURF dome_ramp=$RAMP surf_over_sky=$SOS clip=$CLIP horizon_px=$HZ horizon_pct=$HZP fallback=0 $( [ $dok -eq 1 ] && echo OK || echo FAIL )"
	[ $dok -eq 1 ] && exit 0 || exit 1
fi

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