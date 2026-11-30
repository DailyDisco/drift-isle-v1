extends Node3D
## Drift Isle: the whole island is assembled procedurally at load from a fixed
## seed, so saves only need: found ids, fog mask, player position, clock.

const BROAD_CAP := 64      # capacity guards, not placement: terrain rules pick the spots
const FIR_CAP := 50
const WIL_CAP := 16
const MOOR_FIR_MAX := 8    # the moor is heather upland: nearly treeless, a few on the rim
const ROCK_COUNT := 90
const TUFT_COUNT := 420
# M14b rank 2: the sage-shrub layer. The bush mesh is 24 triangles, so 140 instances add 3,360
# tris and one draw: a fifth of the tuft layer's footprint, enough to break the lawn's flatness.
const SHRUB_COUNT := 140
const FLOWER_COUNT := 150
const STAR_COUNT := 2200

## Leaves and grass breathe. Per-instance phase comes from MultiMesh custom data,
## so a whole forest costs one draw call and still does not move in lockstep.
const FOLIAGE_SHADER := "
shader_type spatial;
// M14b rank 2: grass tufts are blade meshes seen from every side, so backfaces must render.
// Closed canopies are unaffected except at silhouette edges.
render_mode cull_disabled;
uniform vec3 leaf = vec3(0.2, 0.42, 0.22);
uniform float amp = 0.10;
uniform float emis = 0.04;
// Phase 2 row 4 (storybook material, canopy family). Both terms ship at 1.0 now, on the look read, not on
// the attribution table - the table only proved all five row-4 terms are free (docs/evidence/polish/
// p2row4ab/ab/attribution.tsv). What decided this is the equal-geometry crop read in docs/POLISH-REPORT.md:
// the canopy gradient and the per-canopy value break were the two terms that improved the picture at both
// noon and dusk, while the two ground terms and the prop wrap did not (see that row's look-read tables for
// the measured luminance, chroma-spread and RMSE numbers behind each verdict).
// 0.0 remains exactly inert: at grad_k = 0 and jit_k = 0 the two multipliers below evaluate to 1.0, so
// ALBEDO is `leaf` to the last bit. That is what `--nofolgrad` / `--nofoljit` use to price the shipped look
// against the pre-row-4 image on ONE build, and it is why the off direction is kept rather than deleted.
//   grad_k - the canopy base sits in its own shade and the top catches the key, which is what makes a
//            stacked blob read as one round form instead of a cloud of facets.
//   jit_k  - a per-canopy value break, so a stand of them is not one flat mass. It rides the sway phase
//            already in INSTANCE_CUSTOM.r (unique per instance, deterministic, free to read).
// Neither needs a light() function, which matters: writing light() here would take over every light on
// the material, including the harbour lamps that light the trees at night.
uniform float grad_k = 1.0;
uniform float jit_k = 1.0;
// M14b rank 2: ground cover got real meshes, so a shrub or tuft layer also wants a per-instance
// VALUE break from the custom-data green channel (r is already the sway phase). jit_g = 0.0, the
// default, is inert: every pre-M14b layer passes no green data and the multiplier below is 1.0.
uniform float jit_g = 0.0;
varying float v_y;
varying float v_jit;
void vertex() {
	float ph = INSTANCE_CUSTOM.r * 6.2831 + TIME * 1.35;
	float k = smoothstep(0.0, 2.0, VERTEX.y) * amp;
	VERTEX.x += sin(ph) * k;
	VERTEX.z += cos(ph * 0.8) * k * 0.7;
	v_y = VERTEX.y;
	// INSTANCE_CUSTOM only exists in the vertex stage, so the jitter is evaluated here and carried down;
	// validate.sh's world-boot stage is what found that (it fails the build on SHADER ERROR).
	v_jit = (1.0 + jit_k * (INSTANCE_CUSTOM.r - 0.5) * 0.30) * (1.0 + jit_g * (INSTANCE_CUSTOM.g - 0.5) * 0.5);
}
void fragment() {
	float gy = 1.0 - grad_k * (1.0 - smoothstep(-0.10, 1.70, v_y)) * 0.42;
	ALBEDO = leaf * gy * v_jit;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
	EMISSION = leaf * emis;
}
"

const WATER_SHADER := "
shader_type spatial;
render_mode blend_mix, cull_back;
uniform float t = 0.0;
uniform float day_k = 1.0;
// Phase 2 row 5: seam_k and foam_k. foam_k is 0.0, which leaves the authored build exactly as row 3
// seam_k merges the sea-line and SHIPS ON since row 5 (the authored snap drew a straight line across
// the horizon at the Lantern Cove park); foam_k takes the shoreline checkerboard off the world grid and
// is still experimental, defaulting off. --noseamerge / --foamcell are the A/B arms.
uniform float seam_k = 1.0;
// foam_k: the row-5 experiment, kept only for the --foamcell A/B arm inside the old_k branch.
// The M14b seamless tile (below) is the shipped path, so foam_k no longer reaches it.
uniform float foam_k = 0.0;
// M14b rank 1: the foam phase, the crest glint and the depth dither read ONE seamless,
// tileable 128x128 value-noise texture (generated once at build) instead of floor()-quantised
// world-cell hashes. A world-cell hash draws squares at a grazing angle no matter how small the
// cell: that is the square lattice of blurred bright cells the GRAPHICS-1.0 review leads with.
// One texture fetch is also cheaper on the Mali-G615 than the nested procedural trig it replaces.
// old_k = 1.0 restores the pre-M14b hashes byte for byte (--oldfoam, arm in scripts/prim_ab.sh)
// so the look stays A/B-able on one build.
uniform float old_k = 0.0;
uniform sampler2D wave_noise : repeat_enable, filter_linear;
uniform sampler2D hmap : filter_linear;
uniform vec3 shallow = vec3(0.22, 0.62, 0.58);
uniform vec3 deep = vec3(0.03, 0.15, 0.30);
uniform vec3 sky_col = vec3(0.60, 0.78, 0.92);
varying vec3 wpos;
void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	// Long swells only: the near sea mesh is 37 m per quad, so anything shorter than
	// about 150 m aliases into a checkerboard. Fine ripple lives in the normals.
	VERTEX.y += sin((wp.x + t * 1.3) * 0.043) * 0.18 + cos((wp.z - t) * 0.036) * 0.15;
	VERTEX.y += sin((wp.x * 0.6 - wp.z * 0.4) * 0.029 + t * 0.9) * 0.09;
	wpos = wp.xyz;
}
void fragment() {
	// Depth comes from the island height map: bright translucent shallows, dark glassy
	// open water, and a broken foam line that breathes along the shoreline.
	float dist = length(VERTEX);
	// Past ~110 m a calm sea is a mirror: keeping the ripple normals any finer than that
	// just aliases into a lattice of sparkle dots.
	float detail = 1.0 - smoothstep(25.0, 110.0, dist);
	vec2 muv = (wpos.xz + 170.0) / 340.0;
	float th = texture(hmap, clamp(muv, vec2(0.002), vec2(0.998))).r * 40.0 - 8.0;
	float inside = step(0.0, muv.x) * step(muv.x, 1.0) * step(0.0, muv.y) * step(muv.y, 1.0);
	// The height map covers only the island's 340 m box, so outside it the seabed is declared a flat
	// -8 m. The island's own rim floor is about -5 m (island.gd: h = -5.0 + shore * (...), and shore
	// is 0 at the box edge), so that snap is a 3 m step across an axis-aligned straight line - and wd
	// drives the colour ramp AND the alpha, so the last 90 m of sea and the open ocean change value in
	// one frame. That is the straight, foamless line the row-5 crop caught at y~470, 50 m south of the
	// Lantern Cove park. seam_k keeps both depths and spends ~90 m of open sea easing between them,
	// which is what a submarine beach does anyway.
	float th_snap = mix(-8.0, th, inside);
	vec2 beyond = max(max(-muv, muv - vec2(1.0)), vec2(0.0));
	float th_ease = mix(th, -8.0, smoothstep(0.0, 0.26, length(beyond)));
	th = mix(th_snap, th_ease, seam_k);
	float wd = max(0.0, -th);
	// The height map is 8-bit, so the depth ramp would poster into contour bands; a sub-pixel hash
	// dither keeps the shallows gradient smooth. The pre-M14b build dithered on a 0.25 m WORLD grid
	// - and a world-cell hash draws squares at a grazing angle no matter how small the cell, which is
	// the lattice the review crop caught. M14b reads the dither from the wave noise texture instead:
	// continuous, seamless, and one bilinear fetch replaces the sin/dot/fract chain.
	// Close-out fix 1 (kept): mix() evaluates BOTH arms, so the branch below stays - the old hashes
	// are only computed when old_k selects them. Wading-shore park priced the water fragment at ~10 fps.
	float dith = fract(sin(dot(floor(wpos.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
	if (foam_k >= 0.5)
	{
		dith = fract(sin(dot(floor(SCREEN_UV * vec2(1024.0, 640.0)), vec2(12.9898, 78.233))) * 43758.5453);
	}
	// Two fetches of the one seamless tile carry every animated term below: F1 is the 22 m swell
	// noise (foam phase + broad glint mask), F2 a 2.9 m fine grain (depth dither + crest sparkle).
	// Both scroll on unequal vectors, so no beat pattern ever closes on itself.
	vec2 nuv_s = wpos.xz * 0.045 + vec2(0.011, 0.008) * t;
	vec2 nuv_f = wpos.xz * 0.34 - vec2(0.023, 0.017) * t;
	vec4 F1 = texture(wave_noise, nuv_s);
	vec4 F2 = texture(wave_noise, nuv_f);
	if (old_k < 0.5)
	{
		dith = F2.b;
	}
	wd += (dith - 0.5) * 0.4;
	wd = max(0.0, wd);
	float shore = 1.0 - smoothstep(0.0, 1.7, wd);
	// Past ~110 m the ripple is invisible (detail reaches 0), so skip its four transcendentals.
	// The branch is pixel-coherent and NORMAL is multiplied by detail anyway. Water's fragment
	// was priced at ~10 fps at the wading-shore park, so this is the same term the M14 corner
	// A/B showed costing 3-4 fps when water was removed outright.
	float n1 = 0.0;
	float n2 = 0.0;
	if (detail > 0.02)
	{
		n1 = sin(wpos.x * 0.55 + t * 1.9) * cos(wpos.z * 0.50 - t * 1.5);
		n2 = sin(wpos.x * 1.70 - t * 2.6) * cos(wpos.z * 1.90 + t * 2.1);
	}
	NORMAL = normalize(vec3((n1 * 0.055 + n2 * 0.012) * detail, 1.0, (n2 * 0.055 + n1 * 0.012) * detail));
	vec3 base = mix(shallow, deep, smoothstep(0.5, 13.0, wd));
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(base, sky_col, fres * 0.5);
	// The foam phase rode a 1.4 m world-cell hash, so the breaking line was built out of squares
	// and the waterline read scalloped instead of as a foam contour. M14b hands the phase to the
	// seamless swell tile F1 (already drifting, so the break travels with the noise instead of
	// flickering on a hash), keeping the wave-normal term that made the line dance. The crest
	// sparkle comes off the fine grain F2. old_k restores the hashes for the A/B.
	float fnoise = clamp(F1.r + n2 * 0.18, 0.0, 1.0);
	float crest = smoothstep(0.62, 1.0, F2.g * 0.72 + (n1 * 0.5 + 0.5) * 0.28);
	if (old_k >= 0.5)
	{
		float hsh = fract(sin(dot(floor(wpos.xz * 0.7), vec2(12.9898, 78.233))) * 43758.5453);
		if (foam_k >= 0.5)
		{
			hsh = 0.5 + 0.5 * sin(wpos.x * 0.52 + t * 0.43) * cos(wpos.z * 0.70 - t * 0.31);
		}
		fnoise = sin((wpos.x + wpos.z) * 1.5 + t * 2.3 + n2 * 3.2 + hsh * 6.2831) * 0.5 + 0.5;
		crest = smoothstep(0.78, 1.0, n1 * 0.5 + 0.5);
	}
	// The crest term is the sparkle: it must fade with distance or it tiles the whole sea
	// with a periodic dot lattice. The shoreline foam is geometry-bound, so it can stay.
	float foam = shore * smoothstep(0.30, 0.85, fnoise);
	foam += crest * (1.0 - shore) * 0.22 * detail;
	foam = clamp(foam, 0.0, 0.85);
	col = mix(col, vec3(0.93, 0.97, 0.97), foam);
	// M14b wet sand, shader half: the FIRST metre of water over the beach is a film, not a
	// sheet, so it carries the sand's own darkened tone back into the colour ramp. The band is
	// read from the existing height texture (0..1.25 m of water) - the heightmap itself is
	// untouched. The terrain half of the band is the vertex tint shipped by wet_band, which the
	// M14 pass measured as about two grey levels of headroom; this film is the half that reads.
	// It goes AFTER the foam on purpose: the shipped order painted a wet band and then mixed
	// foam white over the same pixels at the waterline, which is why the first M14b frames showed
	// a clean foam line and no damp sand at all.
	float damp = 1.0 - smoothstep(0.03, 1.25, wd);
	col = mix(col, vec3(0.74, 0.65, 0.50), damp * 0.55);
	col *= mix(vec3(0.20, 0.26, 0.40), vec3(1.0), day_k);
	ALBEDO = col;
	// Keep the glints coarse: tight specular on a big flat plane sparkles into dots.
	ROUGHNESS = mix(0.20, 0.46, clamp(wd / 8.0, 0.0, 1.0));
	SPECULAR = 0.18;
	METALLIC = 0.0;
	ALPHA = clamp(mix(0.52, 0.92, smoothstep(0.2, 6.0, wd)) + foam * 0.35, 0.0, 1.0);
	EMISSION = sky_col * 0.05 * (1.0 - shore) * day_k;
}
"

## Fire reads at night because it ignores light and fog, and licks sideways on the wind.
const FIRE_SHADER := "
shader_type spatial;
render_mode unshaded, fog_disabled;
uniform vec3 flame = vec3(1.0, 0.62, 0.18);
void vertex() {
	float ph = TIME * 6.0;
	float k = smoothstep(0.0, 0.9, VERTEX.y) * 0.18;
	VERTEX.x += sin(ph + VERTEX.y * 4.0) * k;
	VERTEX.z += cos(ph * 1.3) * k;
	VERTEX.y *= 0.9 + 0.15 * sin(ph * 1.7);
}
void fragment() {
	float tip = smoothstep(-0.8, 0.9, VERTEX.y);
	ALBEDO = mix(vec3(1.0, 0.93, 0.55), flame, tip);
	EMISSION = ALBEDO * 1.4;
}
"

## Distant water is only ever a fog-tinted flat sheet, so it gets a near-free shader and
## an opaque pass. The detailed layer stays small and local.
const WATER_FAR_SHADER := "
shader_type spatial;
render_mode cull_back, unshaded;
uniform vec3 deep = vec3(0.03, 0.15, 0.30);
uniform vec3 sky_col = vec3(0.60, 0.78, 0.92);
uniform float day_k = 1.0;
void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep, sky_col, fres * 0.6);
	col *= mix(vec3(0.20, 0.26, 0.40), vec3(1.0), day_k);
	// Unshaded on purpose. This is a 9 km flat diffuse board: lit, its cream albedo times the
	// noon sun (1.35) plus sky fill (0.72) reaches about 2.0 linear, and the filmic curve turns
	// that into a white sheet all the way to the horizon (measured: 95% of the gate's day-frame
	// sky box at or above 95% luminance, horizon legibility gone). Drawn straight from the sky
	// colour it keeps the palette and the dusk ramp, and stops tracking the sun's own exposure.
	col = min(col, vec3(0.72));
	ALBEDO = col;
	// No specular here: a single huge flat quad turns sun specular into a sparkle lattice.
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
"

## Clouds are puffs of light, not white rocks. A ray through a sphere is thickest across
## the middle of its silhouette and grazes nothing at the rim, so alpha = 1 - exp(-k*mu)
## falls to nothing exactly where the old hard edge used to be. The noise term breaks the
## perfect circle up so a cluster reads as one soft mass instead of eight billiard balls.
const CLOUD_SHADER := "
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded, fog_disabled;
uniform float time = 0.0;
uniform float day_k = 1.0;
uniform float alpha_k = 0.95;
uniform float sunset_k = 0.0;
uniform vec3 day_tint = vec3(0.80, 0.88, 0.98);  // pale blue, not white: a white deck veils the noon sky into one flat sheet
uniform vec3 night_tint = vec3(0.30, 0.36, 0.56);
uniform vec3 sun_tint = vec3(1.0, 0.84, 0.62);
uniform vec3 sun_v = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_v = vec3(0.0, 1.0, 0.0);
uniform float moon_k = 0.0;
uniform float moon_hole = 0.0;
varying vec2 qv;
varying vec3 tint;
varying float seed;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x);
	float b = mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x);
	return mix(a, b, f.y);
}
void vertex() {
	// M14c rank 5: faceted puff clusters -> one soft card per cloud. The billboarding is
	// the star field's proven manual one (INV_VIEW_MATRIX axes), but Y-only: the card's
	// local X follows screen-right and its Y stays world-up, so cards never bank; the
	// instance scale rides the column lengths. (4.7.2's render_mode billboard has no
	// Y-only flavour - probed - so the trick lives here, as it does for the stars.)
	qv = UV * 2.0 - vec2(1.0);
	seed = INSTANCE_CUSTOM.r;
	tint = COLOR.rgb;   // MultiMesh instance colours arrive through COLOR
	vec3 center = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	vec3 right = (INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	VERTEX = center + right * (VERTEX.x * sx) + vec3(0.0, 1.0, 0.0) * (VERTEX.y * sy);
}
void fragment() {
	float n = vnoise2(qv * vec2(2.2, 3.4) + vec2(seed * 9.0, time * 0.02)) * 0.62
		  + vnoise2(qv * vec2(4.6, 7.0) - vec2(seed * 5.0, time * 0.035)) * 0.38;
	// A circular mask in card space pushed about by the noise; the card's 2.2:1 flatness
	// comes from the drift code's own y squash, so the puff reads as a wide cloud. The
	// base radius (1.3) exceeds fade_end + max noise displacement (1.02 + 0.26) at every
	// quad border point, so the mask is zero before the geometry edge: the boundary is a
	// fade, never a straight line, and the noise can never reopen it at the border.
	float ex = length(qv * 1.3) - n * 0.26;
	float a = (1.0 - smoothstep(0.62, 1.02, ex)) * alpha_k;
	// A clear lane towards the moon: cards fade out inside roughly the same cone the old
	// puffs carved, measured properly in view space now (-VIEW is the camera-to-fragment
	// ray). Without the lane the moon hides behind the deck all night and reads as a
	// shapeless glow instead of a moon. Daytime is untouched: moon_hole is driven by the
	// same factor that raises the moon.
	a *= 1.0 - moon_hole * smoothstep(0.955, 0.990, dot(-VIEW, normalize(moon_v)));
	// Key light: the sun while it is up, the moon after it. A card with no light source in
	// the sky next to it reads as fog, so the face tilts toward whichever is out, and the
	// belly stays cooler than the crown - the same read the shaded puffs gave. The card
	// faces the camera, so its normal is the view +Z nudged by the screen offset.
	vec3 nrm = normalize(vec3(qv.x * 0.35, qv.y * 0.6, 1.0));
	float lam = max(dot(nrm, normalize(sun_v)), 0.0) * day_k
			+ max(dot(nrm, normalize(moon_v)), 0.0) * moon_k;
	float up = smoothstep(-0.9, 0.9, qv.y);
	vec3 lit = mix(night_tint, day_tint, day_k);
	vec3 col = tint * lit * mix(0.58, 1.0, up) * (0.66 + 0.56 * lam);
	col += tint * sun_tint * pow(1.0 - clamp(ex, 0.0, 1.0), 3.0) * (0.10 + 0.50 * lam) * (0.25 + sunset_k);
	col = mix(col, tint * sun_tint, sunset_k * (0.18 + 0.40 * up));
	ALBEDO = col;
	ALPHA = a;
}
"

## Stars are point lights, so they get round soft billboards instead of tiny faceted
## rocks. One mesh, one draw call, additive, so they never need sorting.
const STAR_SHADER := "
shader_type spatial;
render_mode blend_add, cull_disabled, depth_draw_never, unshaded, fog_disabled;
uniform float star_alpha = 1.0;
uniform float time = 0.0;
varying vec2 qv;
varying float tw;
void vertex() {
	qv = UV;
	float rad = COLOR.r;
	vec3 right = (INV_VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz;
	vec3 up = (INV_VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	VERTEX = VERTEX + (right * UV.x + up * UV.y) * rad;
	tw = 0.74 + 0.26 * sin(time * 1.9 + COLOR.g * 62.0);
	tw = clamp(tw, 0.0, 1.0);
}
void fragment() {
	float d = length(qv);
	float a = pow(max(0.0, 1.0 - d), 1.75 + 1.1 * COLOR.g);
	float b = COLOR.a;
	vec3 col = vec3(0.86, 0.90, 1.0) + vec3(0.14, 0.05, -0.10) * COLOR.b;
	// Bright stars punch harder as well as covering more pixels, otherwise the whole
	// field sits at one magnitude and reads as dust instead of a sky.
	ALBEDO = col * (1.25 + 2.1 * b);
	// Cubic in magnitude: the faint tail has to disappear or the sky looks like film
	// grain instead of a few hundred distinct points.
	ALPHA = a * star_alpha * tw * (0.10 + 0.90 * b * b * b);
}
"

## The sky is written by hand because ProceduralSkyMaterial only offers a top colour and a
## horizon colour: no band, no moon halo, no milk way, which is precisely the difference
## between 'dark blue' and 'night'. Everything stays on the existing day palette.
const SKY_SHADER := "
shader_type sky;
render_mode use_debanding;
uniform vec3 top_col = vec3(0.33, 0.56, 0.85);
uniform vec3 horiz_col = vec3(0.82, 0.88, 0.94);
uniform vec3 ground_col = vec3(0.25, 0.30, 0.36);
uniform vec3 sun_col = vec3(1.0, 0.95, 0.85);
uniform vec3 glow_col = vec3(0.16, 0.24, 0.40);
uniform vec3 mw_col = vec3(0.26, 0.30, 0.46);
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 moon_dir = vec3(0.0, 1.0, 0.0);
uniform float day_k = 1.0;
uniform float moon_k = 0.0;
uniform float glow_k = 0.0;
uniform float mw_k = 0.0;
uniform float aurora_k = 0.0;
uniform float aurora_t = 0.0;
uniform float sky_ramp_exp = 0.45;   // how fast the dome turns from horizon cream to zenith blue
float h21(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x),
	           mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void sky() {
	vec3 dir = EYEDIR;
	float y = dir.y;
	// The ramp: horiz_col at the horizon, top_col at the zenith, and pow() shapes how fast the
	// warm haze gives way to the sky above it. 0.45 is a measured value, not taste - at pinned
	// noon on the TB373FU the day frame sat at 0.867 overhead against 0.904 at the horizon, which
	// is the direction the day gate wants. An earlier 0.18 pulled the blue down so far the dome
	// read as one sheet, and the 94.9% clipping that gate caught was the palette, not this curve.
	vec3 col = mix(horiz_col, top_col, pow(clamp(y, 0.0, 1.0), sky_ramp_exp));
	col = mix(col, ground_col, clamp(-y * 2.4, 0.0, 1.0));
	// A band of light sitting right on the horizon: at night this is what makes the
	// ramp readable instead of one flat navy sheet.
	col += glow_col * glow_k * exp(-max(y, 0.0) * mix(3.2, 7.0, day_k));
	float sdot = max(dot(dir, sun_dir), 0.0);
	col += sun_col * (pow(sdot, 1500.0) * 0.85 + pow(sdot, 26.0) * 0.075) * day_k;
	float mdot = max(dot(dir, moon_dir), 0.0);
	col += vec3(0.88, 0.93, 1.0) * (pow(mdot, 2100.0) * 1.35 + pow(mdot, 40.0) * 0.30
		 + pow(mdot, 6.0) * 0.06) * moon_k;
	vec3 mwn = normalize(vec3(0.42, 0.55, -0.72));
	float b = dot(dir, mwn);
	float along = atan(dir.z, dir.x) * 2.0 + b * 1.5;
	float n = n2(vec2(along * 1.6, b * 3.0)) * 0.62 + n2(vec2(along * 4.3, b * 7.0)) * 0.38;
	col += mw_col * exp(-b * b * 3.5) * (0.35 + 0.65 * smoothstep(0.16, 0.52, n)) * mw_k;
	// The aurora: a slow curtain high in the north, and it only exists for a player who walked the
	// summit. Drawn from the same value noise as the milky way, so it is a few more mixes per
	// pixel instead of another piece of geometry in a scene that is already paying for grass.
	if (aurora_k > 0.001) {
		// A curtain, not a wash: one low bright band with a real fall-off, structure that
		// comes from a tight threshold, and a gain that keeps the sky readable behind it.
		// The first build drew the whole sky as one pastel flood and the count could not
		// tell a spectacle from fog.
		float band = smoothstep(0.10, 0.30, y) * (1.0 - smoothstep(0.42, 0.72, y));
		float az = atan(dir.z, dir.x);
		float c1 = n2(vec2(az * 2.4 + aurora_t * 0.05, y * 5.0 - aurora_t * 0.03));
		float c2 = n2(vec2(az * 5.1 - aurora_t * 0.07, y * 9.0));
		float curtain = smoothstep(0.42, 0.82, c1 * 0.7 + c2 * 0.5);
		float ray = 0.65 + 0.35 * n2(vec2(az * 14.0, 3.7));   // the vertical striation
		vec3 a = mix(vec3(0.22, 0.95, 0.55), vec3(0.52, 0.34, 0.92),
			smoothstep(0.5, 1.0, y + c2 * 0.4));
		col += a * curtain * band * aurora_k * ray * 0.75;
	}
	col += (h21(dir.xy * 311.0 + dir.z * 57.0) - 0.5) * 0.008;
	col = max(col, vec3(0.0));
	COLOR = col;
}
"

# Which finds need which ability, and what to say when the player is not ready. The hint is the
# teaching: it names the missing thing in the island's language, not in mechanics.
const NEEDED_HINTS := {
	"swim": "hint.swim",
	"lantern": "hint.lantern",
	"climb": "hint.climb",
	"glide": "hint.glide",
	"night": "hint.night",
	"survey": "hint.survey",
}
const GEAR_IDS := ["gloves", "cloak", "snorkel", "lantern"]
const SUMMIT_SURVEY := 0.6     # every region's atlas must pass this line before the peak opens
const TABLE_NEAR := 3.0       # stand this close to a found map table and the chart offers to carry you
const HARBOUR_LAMP := Vector2(113.0, 90.0)   # Maren's lamp, on the path down to the dock head
const HARBOUR_LOOK_YAW := 4.294   # spawn heading: the bearing from the spawn to the dock head
const SHAFT_NEAR := 46.0   # a find's light pillar stands this close to you, and no further

var _deep_hint := 0.0
# M13 onboarding. Three things live here: the funnel clock, the three funnel
# flags, and the diegetic hint engine below. The clock is Godot's own tick
# clock, which starts when the process starts: that is the clock the M13 bar
# and docs/ONBOARDING-1.0.md count from, so no boot anchor is needed.
# The engine fires on the ABSENCE of progress (nothing found, nobody met, no
# ritual kept) - which is what separates it, in code, from the NEEDED_HINTS
# engine above that answers a blocked affordance. One hint is on screen at a
# time, it never blocks movement, the next one may not start before the last
# one faded on its own, and each fires at most once per island.
var _ob_find := false
var _ob_res := false
var _ob_rit := false
var _ob_fresh_lane := false                     # lane held no progress at boot
const ONBOARD_BEATS := ["walk", "talk", "pot"]  # the arrival beat, in order
const ONBOARD_KEYS := {                          # the beat's one line, from the shipped catalog
	"walk": "hint.onboard_walk",
	"talk": "hint.onboard_talk",
	"pot": "hint.onboard_pot",
}
var _ob_beat := 0                               # the next beat to consider
var _ob_beat_seen := {}                         # beat -> t when it fired
var _ob_cooldown := 0.0                         # seconds before the next beat may fire
var _dev_ob := false                            # --ob: fast beats for the desktop proof
var _dev_obdemo := false                        # --obdemo: drive the real funnel call sites
var _obdemo_i := 0                              # next demo event (0 find, 1 resident, 2 ritual)
var _obdemo_fade := {}                          # beat -> its hint was on screen (faded on the event)
var _aurora_k := 0.0
var _aurora_target := 0.0
## Phase 2 row 3: the noon dome is one sheet. On a harbour day frame the top band measures 79 against
## the low sky's 89 - ten points of sRGB for the whole height of the sky, with the far sea inside that
## same band - so "three distinct values at noon" is not met by palette alone. Two knobs, each priced
## against frames on one build rather than asserted: `sky_ramp_exp` pulls the zenith colour down the
## dome, `zenith_deepen` darkens the noon zenith itself. Both act through day_k, so the dusk and night
## ramps that the night gate is tuned on come through untouched.
var sky_ramp_exp := 0.45
var zenith_deepen := 0.0
var _aurora_shot := 0.0
var _ending_view_t := 0.0        # seconds the ending still holds the view on the aurora
var _ending_dir := Vector3.ZERO
var _need_hint := {}
var player: CharacterBody3D
var rig: Node3D
var ui: CanvasLayer
var sun: DirectionalLight3D
var sky_mat: ShaderMaterial
var env: Environment
var water_mat: ShaderMaterial
var water_node: MeshInstance3D
var water_far_mat: ShaderMaterial
var blades: Node3D
var fireflies: GPUParticles3D
var beam_pivot: Node3D
var beam: SpotLight3D
var anchors := {}
var crystals := {}
var shafts := {}	# each find's pillar, shown only when you are near it
var _collects: Array = []	# finds currently playing their collect beat
var spinners := []
var lamps := []
var creature_nodes := []
var chime_player: AudioStreamPlayer
# M9 audio director wiring: three music beds crossfaded by hour, an ocean-vs-forest
# ambience balance, surface footsteps, proximity one-shots. All state lives here; the
# autoload (AudioDir) owns only buses, the persisted mix, ducking and the shared taps.
var _mus := {}                 # "day"/"dusk"/"night" -> AudioStreamPlayer (loop, Music bus)
var _mus_cur := ""             # the bed currently named in the last AUDMUS line
var _mus_age := 0.0            # seconds since the last target change (handoff plateau clock)
const MUSIC_LAG := 0.167       # 3 dB down at 18 dB/s: when the incoming bed may start
const MUSIC_HOLD := 3.167      # -60 to -3 dB at 18 dB/s: when the outgoing is released
var _amb_ocean: Array = []     # the three shipped loops, re-bussed to Ambience
var _amb_region: AudioStreamPlayer   # forest bed, gain by region
var _foot_last := -100.0       # last stride start (seconds, Time.get_ticks_msec()/1000)
var _foot_half := 0.0          # last stride half (for the release thump)
var _foot_played := {}         # surface kind -> footfalls logged so far (log <=2 per kind)
var _foot_cache := {}          # path -> AudioStream (loaded once, warned once)
var _cue_cd := {}              # cue id -> last fired seconds (per-cue cooldown)
var _cue_seen := {}            # selftest: which AUDCUE ids have proven
var _amb_base := []            # base dB of the three loops, parallel to _amb_ocean
var _aud_dev := false          # --audio-selftest: cue radius widened for a scripted walk
var _aud_forced := {}          # selftest: cue ids whose proximity check is bypassed
var _aud_on := false           # --audio-selftest armed
var _aud_ph := -1              # selftest phase
var _aud_t := 0.0              # selftest phase clock
const _AUD_SURFS := ["wood", "sand", "water", "grass", "rock"]
var _aud_fi := 0               # selftest: footstep surface index
var _aud_spot := ""            # selftest: surface the current walk phase stands on
var _aud_spot_dir := Vector2(0.0, 1.0)   # selftest: world XZ walk direction for it
var _aud_rock_pos := Vector3.INF   # selftest: the steep spot the rock legs re-anchor to
var _aud_rleg := 0                 # selftest: rock leg counter (one per 0.9 s snap)
var _aud_tries := 0            # selftest: talk-phase tick counter (give-up bound)
var _aud_duck_seen := false    # selftest: the duck line has been printed
var _aud_quit := -1.0          # selftest: quit countdown after the done line
var world_time := 0.0
var day := 1

var _rng := RandomNumberGenerator.new()
var _stamp_t := 0.0
var _prev_frac := 0.0
var _perf_t := 0.0
var _shot_at := -1.0
var _done := false
var _shot_done := false
var clouds_a: MultiMeshInstance3D
var cloud_mats := []
var clouds_b: MultiMeshInstance3D
var stars: MeshInstance3D
var star_mat: ShaderMaterial
var moon_dir := Vector3.UP
var sun_dir_v := Vector3.UP
var _dev_aim_moon := false
var _dev_npc := -1
var _dev_tp := 0.0
var _dev_face := Vector3(INF, 0.0, INF)   # --face x,z: pinned camera heading for matched frames
var _dev_deep := 0.0
var _dev_at_anchor := ""  # dev teleport onto a discoverable's own crystal
var _dev_meet_all := false
var _dev_journal := false
var _dev_footprints := false   # --footprints: print the loaded player point against the hero footprints
var _dev_wade := false     # --wade: park at the --at point IN the wading band (see teleport block)
var _dev_talk := false
# M10 evidence rig (dev-only): force one shipped pose and photograph it the way a
# player sees it. POSES is the same set the roadmap names; an unknown name warns and
# does nothing, so a typo can never pass as a pose.
const POSES := ["idle", "walk", "run", "jump", "climb", "glide", "talk"]
var _dev_pose := ""
var _dev_closeup := false
# Harbor residents: {node, res, y0, phase, mark}. talk_res is whoever is in earshot,
# talk_line is the line currently on screen.
var residents: Array = []
var talk_res = null
var talk_line := 0
var talk_lines: PackedStringArray = PackedStringArray()
var talk_key := ""              # the story step this conversation is settling, if any
var talk_step := {}
var talk_finish := false
var hut_shelf: Node3D = null
var _keepsakes := 0
var _keepsake_rows := []            # M12b shelf sheet rows: {name, prov} catalog keys
var hut_node: Node3D = null         # M12b: the hut, so letters can find its door
var _door_letters := {}             # M12b: delivered letter res id -> envelope Node3D at the door
var _warm_rows := {}                # M12b: id -> built warmth spot {def, node, pos}
var _act_id := ""                   # M12b: the spot (or "shelf") the prompt points at now
var _act_reported := {}             # M12b: ids whose ACTPROMPT line was already printed
var _warm_line := false             # M12b: a warmth line is the dialogue currently on screen
var _letter_open := ""              # M12b: the letter whose text is on screen ("" = none)
var _dev_warmth_target := ""        # --warmthspot id: which spot to park at
var _dev_warmth_tp := 0.0           # --warmthspot: hold the player there while it settles
var _warm_test := false             # --warmthtest: the scripted micro-interaction walk
var _warm_test_i := -1              # harness step cursor (-1 seed, >=0 row)
var _warm_test_t := 0.0             # harness beat timer
var _warm_test_bad := 0             # harness failure count
var _letter_test := false           # --lettertest: finish all stories, deliver all letters
var _letter_test_phase := 0         # harness pass counter
var _letter_test_t := 0.0           # harness beat timer
var _bell_swing := {}               # M12b: spot id -> seconds of ring animation left
var gull: Node3D = null             # M12b: the harbour gull; follows, never blocks
var _gull_wing_l: Node3D = null
var _gull_wing_r: Node3D = null
var _gull_panel_l: MeshInstance3D = null   # M14e: the fold animates the panels themselves
var _gull_panel_r: MeshInstance3D = null
var _gull_tip_l: MeshInstance3D = null
var _gull_tip_r: MeshInstance3D = null
var _gull_t := 0.0
var _gull_rest := 0.0          # M14e: 0 = keeps company in the air, 1 = folded wings on the sand
var _gull_still := 0.0         # how long the player has stood within reach of the gull
var _gull_last_pp := Vector3.INF
var _talk_guard := -999999
# M11 (docs/SLICE-OF-LIFE.md): the daily layer. The pot's node set, the session-local
# step inside an available day's panel (choose|stir|ladle), and the dev switches. The
# persistent truth (last_day, count) lives ONLY in SaveService.rituals; nothing here
# may decide availability on its own.
var _dev_rit_tp := 0.0       # --ritwalk: hold the player at the pot (device gate taps there)
var _dev_dayjump := 0        # --dayjump N: boot on day+N, the persistence-legal day roll
var _rit_test := ""          # --ritualtest <mode>: the scripted desktop walk
var rit_pot: Node3D = null
var _rit_pot_pos := Vector3(INF, 0.0, INF)
var _rit_near := false
var _rit_phase := "choose"
var _rit_stir := 0
var _rit_bowl: Node3D = null       # today's object: only visible on a shared day
var _rit_glow: OmniLight3D = null  # the same evening-warm the camp lamp family uses
var _rit_worn: Node3D = null       # the done_before habit mark (count > 0)
var _rit_line_open := false        # the ritual's one line of dialogue is on screen
var _rit_walk_ab := false          # --ritwalk's self-verdict already printed (either way)
var _rit_park_dir := Vector3(0.0, 0.0, 1.0)   # away from Pell: the --ritwalk park side
var _rit_test_ready := false
var _rit_test_steps: PackedStringArray = PackedStringArray()
var _rit_test_i := 0
var _rit_test_t := 0.0
# M12: the four new rituals ride a generic press path on shared data, so the soup
# machine above stays untouched. One entry per id: {node, pos, glow, marks, today};
# the press count for a day mid-flight lives here, never in SaveService (the service
# still owns availability).
var _rit5_stands := {}                       # id -> stand dictionary (no soup: it owns rit_pot)
var _rit5_press := {}                        # id -> presses done THIS day before the write
var _near_rit_id := ""                       # whichever of the five the player stands next to
var _rit5_prompt_keys := {}                  # id -> "day:state" already reported (RITPROMPT)
var _dev_rit_target := Rituals.SOUP_ID       # --ritwalk [id]: which stand to park at
# M12 resident schedules: the live day bucket, a harness override (-1 = the real clock),
# and the scripted --schedtest walk.
var _bucket_cur := ""
var _sched_force := -1
var _sched_test := false
var _sched_test_ready := false
var _sched_test_steps: PackedStringArray = PackedStringArray()
var _sched_test_i := 0
var _sched_test_t := 0.0
var _schedtest_home := {}                    # id -> Vector2 at the last bucket force (movement bar)
var _schedtest_bad := 0                      # failed checks; the verdict must find none
var near_id := ""
# 1.0 normally, 0.0 in reduced-motion mode: every ambient loop multiplies through it, so the
# world stops drifting without any behaviour or physics changing.
var motion_k := 1.0
var region_now := ""     # region the player is standing in, for entry toasts
var bird_t := 0.0      # bird clock: frozen while reduced motion is on
var _dev_settings := false
var _dev_shot := false   # M6: --shot was passed; the padtest may borrow it for its own frame
var _pq_t := -1.0        # M7: --pausequit countdown (open pause, then quit to title)
var _pq_opened := false
var _dev_hour := 0.0
var _dev_clock_shown := false
var _table_ids := PackedStringArray()
var _dev_find := PackedStringArray()
var _dev_travel_dest := ""
var _dev_travel_t := 0.0
var _dev_travel_done := false
var _dev_atlas := false
var _dev_atlas_t := 0.0
var _dev_atlas_phase := 0
var _dev_atlas_f := 0
var sun_disc: MeshInstance3D
var moon_disc: MeshInstance3D
var moon_light: DirectionalLight3D
var _star_dirs := PackedVector3Array()
var _star_alpha := 0.0
var birds: MultiMeshInstance3D
var bird_paths := []
var camp_flame: MeshInstance3D
var camp_light: OmniLight3D
var day_k := 1.0
var glow_mats := []
var _foliage_cache := {}
var _demo_t := -1.0
var _demo_on := false
var _mm_inst_sum := 0      # instances across every MultiMesh layer, counted at build (dev census)
var _mm_shadow_inst := 0   # of those, the ones the sun's shadow pass draws a second time
var _demo_phase := 0
var _demo_y0 := 0.0
var _demo_hold := 0.0


func _ready() -> void:
	Art.init_vc()
	# --tergrad changes vertex colours that are written once while the terrain mesh is built, so it cannot
	# live in the dev-switch block below, which runs after _build_terrain and can only change live state
	# (that is fine for --terwrap and --propwrap, which are material properties). Read here instead, and
	# print the same self-verifying line the other switches print.
	if _dev_args().has("--tergrad"):
		ter_grad = true
		print("AB tergrad")
	if _dev_args().has("--nocontact"):
		# Early read, like --tergrad: the contact layer is built once inside _ready's build
		# pass, so the post-build switch block could not undo it. Self-verifies: the build
		# itself prints "AB nocontact layer=0" or "CONTACT discs=N" (see _build_contact_layer).
		_contact_off = true
	if _dev_args().has("--notergrad"):
		# The off direction, needed the same early reason: the colours are baked at build, so an
		# after-build switch could not undo them.
		ter_grad = false
		print("AB notergrad")
	if _dev_args().has("--wetband") or _dev_args().has("--wetbold"):
		# Row 5's wet sand: same early read as --tergrad, because the shore colour is baked into
		# vertices while the terrain builds. The arithmetic weight printed 0.99 while the sand stayed
		# dry, so it is not proof: this run also reports the height and slope the park it was cropped
		# at really has (the band's window needs h<1.9 and s<0.60), and after the build it reports
		# where the tint actually landed.
		wet_band = true
		var wa := _dev_args()
		var wai := wa.find("--at")
		if wai >= 0 and wai + 1 < wa.size():
			var wp := wa[wai + 1].split(",")
			if wp.size() >= 2:
				wet_probe = Vector3(float(wp[0]), 0.0, float(wp[1]))
				print("AB wetband probe=(%.0f,%.0f) h=%.2f s=%.2f (band tints h<1.9, gate s<0.60)"
					  % [wet_probe.x, wet_probe.z, Island.height(wet_probe.x, wet_probe.z),
						 Island.slope(wet_probe.x, wet_probe.z)])
		else:
			print("AB wetband no --at probe: the tinted bounding box is all this run can localise")
	if _dev_args().has("--nowetband"):
		wet_band = false
		print("AB nowetband wet_k=0.00 (the shipped shore, dry sand to the waterline)")
	if _dev_args().has("--oldfoam"):
		# M14b rank 1 A/B: restores the pre-M14b floor()-hash foam/dither on the SAME build.
		# Read early because _build_water pushes it onto the material once, at build; the
		# self-verifying AB line prints from the material in _build_water itself.
		_old_foam = true
	if _dev_args().has("--nosea") or _dev_args().has("--seacol"):
		# M14b rank 1 fog A/B: --nosea = 0.0 (authored cream fog, sea washes into sky at noon),
		# --seacol forces the full pull for the look read. Default lives on sea_sep.
		sea_sep = 0.0 if _dev_args().has("--nosea") else 1.0
		print("AB sea_sep=%.2f (noon fog pull toward teal)" % sea_sep)
	if _dev_args().has("--wetbold"):
		# A probe, not a look. Two matched captures at the same park - camera standing on the tinted
		# vertex itself - moved the ground under the camera by 0.19 grey levels on average, with zero
		# 6x6 blocks over 2, while the animated sea in the same pair differed by up to 61. So either
		# the tint is too timid to survive the exposure (the sand renders at 86-93% pixel value, well
		# up the tone-map shoulder, and the authored target only takes albedo 0.90 to 0.77), or the
		# vertex colour is not reaching the screen at all. This arm forces the band to full weight on
		# full weight on the authored target - albedo 0.90 straight down to 0.44, roughly half dry sand.
		# If the pixels still do not move, the mechanism is dead and the wet sand has to be drawn by
		# something other than the terrain's vertex colours, and that answer is worth one launch.
		wet_bold = true
		wet_band = true
		print("AB wetbold band forced to wet=1.0, albedo 0.90 -> 0.44 (mechanism probe, not a look)")
	_rng.seed = Island.SEED
	Atlas.ensure()
	# The map's tables: the forgotten survey stake in the isle plus that region's survey posts.
	# Deriving the list from the content at boot (rather than a hardcoded roster) means a new
	# post_* entry added later is a travel door without any further plumbing.
	for e in Island.DISCOVERABLES:
		var tid := String(e.id)
		if tid == "survey" or tid.begins_with("post_"):
			_table_ids.append(tid)
	_build_env()
	_build_content()
	# The path mask reads the anchors, which _build_content creates; it must run before the
	# terrain mesh bakes its vertex colours.
	_build_paths()
	wet_in_build = true
	_build_terrain()
	wet_in_build = false
	if wet_band:
		var wb := "AB wetband mesh %d/%d vertices tinted | all colour calls %d/%d at build time" % [wet_mesh_tinted, wet_mesh, wet_tinted, wet_calls]
		wb += " | tinted vertex bbox x[%.0f..%.0f] z[%.0f..%.0f]" % [wet_min.x, wet_max.x, wet_min.z, wet_max.z]
		if is_inf(wet_nearest):
			wb += " | probe: none"
		else:
			wb += " | within 40 m of probe: %d, nearest tinted vertex %.0f m at (%.0f, %.1f, %.0f) h=%.2f colour=(%.2f,%.2f,%.2f)" % [
				wet_near, wet_nearest, wet_at.x, wet_at.y, wet_at.z, wet_at.y, wet_col.r, wet_col.g, wet_col.b]
		print(wb)
	_build_water()
	_build_structures()
	_build_foliage()
	# Every collector above (rocks, shrubs, heather, bracken) has handed its spots to the
	# contact list; this draws them as ONE batched unlit layer, after _build_foliage so
	# _build_details' props are included too.
	_build_contact_layer()
	_build_sky()
	_build_birds()
	_build_campfire()
	_build_fireflies()
	_build_creatures()
	_build_player()
	_build_ui()
	_build_audio()
	SaveService.game = self
	# Parsed before the save, not after it: --fresh has to be known before anything is read
	# from disk, and one parse feeding every branch is what keeps the boot report and the
	# dev switches honest about the same launch.
	var ua := _dev_args()
	# M10b: the per-frame frame-counter prints (STARS / MARK / PERF) are harness traffic,
	# not game traffic - a release APK was printing them every second. --devprint puts them
	# back for every script that greps them (verify_adhoc [11], audit_probe, prim_ab).
	_dev_print = ua.has("--devprint")
	var fresh := ua.has("--fresh") or SaveService.fresh_from_title
	if SaveService.fresh_from_title:
		# M7: NEW was confirmed on the title screen. The old save stays on disk untouched
		# until this run first writes, the same rule --fresh follows, which is also what
		# keeps a declined confirm from ever touching bytes.
		SaveService.fresh_from_title = false
		print("NEW new game from title lane=%s (the old save stays on disk until this run first writes)" % SaveService.lane())
	var li := ua.find("--lane")
	if li >= 0 and li + 1 < ua.size():
		# Android has no way to set DRIFT_SAVE before Godot starts, so on a tablet every run
		# would otherwise be the player lane, test runs included. This is the only channel
		# that reaches the save path before it is opened: `--fresh --lane harbor` writes
		# save_harbor.json and the player's own file is never touched.
		SaveService.lane_override = String(ua[li + 1]).strip_edges()
		print("SAVE lane=%s" % SaveService.lane())
	if fresh:
		print("FRESH save ignored by --fresh: this run cannot read the player's progress")
	var loaded := false if fresh else SaveService.load_game()
	# M13: read the funnel flags from the loaded save BEFORE anything else runs
	# (dev finds, --meetall, the first frame), so a relaunch on a used lane prints
	# nothing new (its events live in the save) and the onboarding hints stay
	# silent for anyone not living their first five minutes.
	_onboard_seed()
	if loaded:
		for id in SaveService.found:
			if crystals.has(id):
				crystals[id].visible = false
			player.grant(String(id))
		# Gear is restored from its own key as well as from discoveries: a snorkel or a lantern
		# handed over by a resident at the end of their story was never a discoverable, so the
		# found list alone would leave the player back at the shore without it.
		for id in SaveService.abil:
			player.grant(String(id))
		if SaveService.found_count() > 0:
			ui.show_toast(tr("ui.toast.welcome_back"))
	ui.set_base_map(_make_base_map())
	ui.set_fog(Atlas.texture)
	# Test-only view hooks for the item 3 evidence shots (atlas ink, player dot, journal page).
	if ua.has("--revealall"):
		# radius in METRES: cover the island diagonal, not a 5 m puddle around (0,0,0)
		Atlas.reveal_world(0.0, 0.0, Island.SIZE * 1.5)
		Atlas.register_landmark("revealall", 14.0, 10.0, "Survey Cairn", "shell")
		Atlas.stamp_landmark(14.0, 10.0, Color(0.72, 0.24, 0.18))
		var fimg := Atlas.texture.get_image()
		var vis := 0
		for py in Island.MAP_SIZE:
			for px in Island.MAP_SIZE:
				if fimg.get_pixel(px, py).a < 0.1:
					vis += 1
		print("DEBUG revealall=1 fog_clear=%d" % vis)
	if ua.has("--journal"):
		# Do NOT toggle here. The gate reads the journal's met-count report, and a toggle at
		# snapshot position would print it before --meetall has run (and pre-open the panel so
		# the _dev_journal hook below no-ops). One flag, one open, after meets are applied.
		_dev_journal = true
		print("DEBUG journal=1")
	if ua.has("--mapopen"):
		ui.open_atlas()
		print("DEBUG mapopen=1")
	if ua.has("--footprints"):
		# M14c: the carried-save coordinate probe. A loaded save's position must stay
		# outside every remodeled building's footprint - collision footprints were the
		# milestone's stated invariant, so this proves it from the shipped bounds instead
		# of from a screenshot. One greppable line, run after the player is placed.
		_dev_footprints = true
	if ua.has("--savenow"):
		# M7 harness: one full save on demand, so a title-screen test can start against a
		# lane that really has bytes on disk without replaying a discovery.
		SaveService.save_now()
		print("SAVE forced=1 lane=%s" % SaveService.lane())
	if ua.has("--pauseopen"):
		# M7: the pause evidence frame, without a thumb on the HUD. The panel's real open
		# path runs (save + mute included), so the frame shows the shipped pause, not a mock.
		ui.open_pause()
	if ua.has("--pausequit"):
		# M7 acceptance walk: let the world settle 6 s, pause for real (which saves), then
		# take the panel's Quit-to-title. The title's CONTINUE lane proves resume position.
		_pq_t = 6.0
	var tsi := ua.find("--textscale")
	if tsi >= 0 and tsi + 1 < ua.size():
		# Dev capture only, the same class as --journal/--shot (not an A/B arm): prove the
		# ES panels at a text scale beyond the shipped 1.18 maximum (M3 work item 4)
		# without a tap dance. Self-verifying: prints applied AND stored value.
		var tscale := float(ua[tsi + 1])
		SaveService.set_setting("text", tscale)
		ui.apply_settings()
		ui.rescale_text(tscale)
		print("DEBUG textscale=%.2f setting=%.2f" % [tscale, float(SaveService.setting("text"))])
	if ua.has("--runtoggle"):
		# M8: arm the latch run without a settings walk. Self-verifying like --textscale:
		# the SETTINGS set line the store prints is the proof, and the RUNTOGGLE lines a
		# harness greps appear with the very first stick push past the run threshold.
		SaveService.set_setting("run_mode", "toggle")
		if ui != null:
			ui.apply_settings()
	if ua.has("--runwalk"):
		# M8: the latch proof itself, scripted and desktop-portable (the tablet gate
		# taps the row; this proves the STATE MACHINE). With run_mode=toggle armed, push
		# the virtual stick past the run threshold, hold, pull back, push again:
		# RUNNING lines must read run=1, run=0 across the two pushes and RUNTOGGLE
		# latched=1/0 must appear twice. Without --runtoggle the same walk proves the
		# shipped hold rule still holds the line (run=1 while pushed, run=0 after).
		_runwalk_on = true
		print("AB runwalk=1 mode=%s" % str(SaveService.setting("run_mode")))
	if ua.has("--captions"):
		# M8: captions on at boot, so a desktop frame or a tablet run can show the caption
		# panel and the CAPTION lines without the eleven-row tap dance.
		SaveService.set_setting("captions", true)
		if ui != null:
			ui.apply_settings()
	if ua.has("--markershapes"):
		# M8: shape-coded atlas marks on at boot (the Map marks row). Combine with
		# --revealall --mapopen for a frame that shows the shapes over the red stamps.
		SaveService.set_setting("markers", "shapes")
		if ui != null:
			ui.apply_settings()
	if ua.has("--motionreduced"):
		# M8: arm reduced motion without the settings walk (dev capture class, like
		# --captions). Self-verifying: apply_settings prints MOTION reduced=true k=...
		SaveService.set_setting("reduced_motion", true)
		if ui != null:
			ui.apply_settings()
	if ua.has("--audio-selftest"):
		# M9: one scripted run walks the four runtime contracts the acceptance names
		# (music crossfade, surface footsteps, dialogue duck/restore, region cues) plus
		# the six persisted audio settings. Self-verifying the --textscale way: AUDSELF
		# begin, the phase lines and AUDSELF done print ONLY from the phases themselves,
		# and every asserted level is read back from the live audio server, so a dead
		# mixer or an unwired call site shows up as a missing line, not a false pass.
		_aud_on = true
		_aud_dev = true
		print("AB audio_selftest=1")
	var lgi := ua.find("--lang")
	if lgi >= 0 and lgi + 1 < ua.size() and ["en", "es", "system"].has(String(ua[lgi + 1])):
		# M8 dev capture class (same as --textscale): seed or show a locale without the
		# settings tap dance; the SETTINGS set line the store prints is the proof.
		SaveService.set_setting("language", String(ua[lgi + 1]))
	ui.set_counter(SaveService.found_count(), SaveService.total_count())
	# The shelf is furnished before the first frame, from the save, not from what happens next.
	_restore_keepsakes()
	# M12b: the same rule for the letters: delivered ones hang back up (at the door if
	# unread, on the shelf once read) before the first frame, from the save alone.
	_restore_letters()
	# A player who has already seen the ending keeps it: on the next dark night the curtain comes
	# back without being re-earned, because the flag is in the save, not in the moment.
	if SaveService.flag_on("ending_seen"):
		_aurora_target = 1.0
		_aurora_shot = 4.0
	# After the save: this is the honest state of the run, and the ending gate reads the same
	# numbers a moment later.
	progression_report()
	if ua.has("--shot"):
		_shot_at = 6.0
		_dev_shot = true
		var sd := ua.find("--shotdelay")
		if sd >= 0 and sd + 1 < ua.size():
			# The ending holds its staged view for six seconds from a moment the fixed
			# six-second shot cannot predict on slow boots. Let the harness aim the shot
			# inside that window instead of racing it with screencap.
			_shot_at = maxf(0.5, float(ua[sd + 1]))
			print("SHOTDELAY at=%.1f" % _shot_at)
	var gi := ua.find("--gear")
	if gi >= 0 and gi + 1 < ua.size():
		# Dev only: hand the player gear so the *systems* (deep water, dark caves, the summit
		# gate) can be tested without replaying the island. It never proves a route is findable -
		# the route checks in the gate do that by walking it with normal controls.
		for g in String(ua[gi + 1]).split(","):
			if g.strip_edges() != "":
				SaveService.grant_ability(g.strip_edges())
				player.grant(g.strip_edges())
	var hi := ua.find("--hour")
	if hi >= 0 and hi + 1 < ua.size():
		_dev_hour = float(ua[hi + 1])
		if world_time < 0.0:
			world_time += Island.DAY_SECONDS
	# Accept both "--at 122,96" and "--at 122 96". Parsed here, applied at the end: the save
	# restores its own position, and a teleport that runs before the load is not a teleport -
	# an earlier pass asked for the observatory and spent the whole run at the harbour because
	# the loaded position quietly won.
	var at_x := INF
	var at_z := INF
	var ai := ua.find("--at")
	if ai >= 0 and ai + 2 < ua.size():
		var parts := String(ua[ai + 1]).split(",")
		at_x = float(parts[0])
		at_z = float(parts[1]) if parts.size() > 1 else float(ua[ai + 2])
	# --face x,z: pin the camera heading toward a world point. A matched before/after frame
	# needs the same ground AND the same heading, and on a tablet the gameplay rig is the only
	# camera there is, so the heading has to come from the game rather than from a thumb.
	var ffi := ua.find("--face")
	var psi := ua.find("--pose")
	if psi >= 0 and psi + 1 < ua.size():
		# Dev only: force one of the seven shipped poses for the M10 evidence frames.
		# The pose feeds the SAME _animate path play uses; this only pins its name.
		_dev_pose = String(ua[psi + 1])
	if ua.has("--posecloseup"):
		# Dev only: pull the gameplay rig to portrait distance so the character
		# close-up (face, scarf, hat, rim light) is shot through the shipped camera.
		_dev_closeup = true
	if _dev_pose != "" and not POSES.has(_dev_pose):
		push_warning("POSE unknown name=%s known=%s" % [_dev_pose, ",".join(POSES)])
		_dev_pose = ""
	if _dev_pose != "":
		player.pose = _dev_pose
		print("POSE armed=%s closeup=%d" % [_dev_pose, 1 if _dev_closeup else 0])
	if ua.find("--wade") >= 0:
		# The parked-route instrument could never reach the wading state: snap_to_land always slides
		# onto dry standing ground, and the frame dips that the floor clause counts live almost only
		# in that state (measured: under-55 share wading 29-61%, dry 5-9%). --wade parks at the raw
		# --at point instead, and self-verifies with Island.depth that the spot really is in the
		# wading band. The teleport block honours it; unset, nothing anywhere else changes.
		_dev_wade = true
	if ffi >= 0 and ffi + 1 < ua.size():
		var fp := String(ua[ffi + 1]).split(",")
		if fp.size() > 1:
			_dev_face = Vector3(float(fp[0]), 0.0, float(fp[1]))
	var si := ua.find("--survey")
	if si >= 0 and si + 1 < ua.size():
		# Dev only, and never passed by the device gate: walk the atlas to a given percentage the
		# same way walking does it (Atlas.reveal_world, the real reveal), so the summit gate can be
		# tested from both sides - locked with one region short, open with every region over the
		# line. It changes nothing about the rule itself.
		var pct := clampf(float(ua[si + 1]), 0.0, 100.0)
		var only := ""
		var oi := ua.find("--surveyonly")
		if oi >= 0 and oi + 1 < ua.size():
			only = String(ua[oi + 1])
		for r in Island.REGIONS:
			var rid := String(r.id)
			if only != "" and only != rid:
				continue
			var d: Dictionary = Island.region_disc(rid)
			Atlas.reveal_world(float(d.x), float(d.z), float(d.r) * sqrtf_safe(pct / 100.0))
		print("SURVEY pct=%.0f only=%s" % [pct, only if only != "" else "all"])
	if ua.has("--deep"):
		# Dev only: stand the player in open water, at a depth no shore snap would allow, so the
		# wade/swim/turn-back rule can be exercised on its own before any lake exists to swim in.
		_dev_deep = 0.9
	# A/B switches for benchmarking the art pass: --skioff, --wateroff, --grassoff
	# Tablets render at 2944x1840; a slightly softer 3D buffer buys frame headroom
	# that matters more than crisp edges in a flat-shaded world.
	if OS.has_feature("mobile") and not ua.has("--fullres"):
		var vp := get_viewport()
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = 0.70
		print("SCALING fsr 0.70")
	if ua.has("--cullback"):
		Art.vc_mat().cull_mode = BaseMaterial3D.CULL_BACK
		print("AB cullback")
	if ua.has("--noadjust"):
		# The grade (contrast + saturation) is a fullscreen adjustment pass. It is the cheapest
		# thing in the pass to remove and the most expensive to guess about, so it gets a switch:
		# the same instrument --glow and --shadowoff are, used once to put a number on the look.
		env.adjustment_enabled = false
		print("AB adjustoff")
	if ua.has("--norim"):
		# Phase 2 row 1 (POLISH-BRIEF). The rim light is per-pixel work on every prop, tree and the
		# character, so it is priced like everything else in this repo: one build, this switch, the
		# attribution table. Art.set_rim walks the material cache, so it works after the build.
		Art.set_rim(false)
		print("AB norim rimmed=%d" % Art._mats.size())
	if ua.has("--nowrap"):
		# Once row 4's wrap is shipped (Art.wrap_terrain / Art.wrap_props default to true), this is the
		# switch that prices it: the same build, the row-3 diffuse, no rebuild. --terwrap and --propwrap
		# stay in for reproducibility of the attribution table that measured the way in, and are simply
		# no-ops on a build that ships the wrap.
		Art.set_wrap_terrain(false)
		Art.set_wrap_props(false)
		print("AB nowrap diffuse=%d" % Art.vc_mat().diffuse_mode)
	if ua.has("--nofolgrad") or ua.has("--nofoljit"):
		# The off direction for the two canopy terms, for the same reason: session A/B of a kept look has
		# to happen on one build, and a rebuild would put a second variable in the window.
		for m in _foliage_cache.values():
			if ua.has("--nofolgrad"):
				m.set_shader_parameter("grad_k", 0.0)
			if ua.has("--nofoljit"):
				m.set_shader_parameter("jit_k", 0.0)
		print("AB nofolgrad=%s nofoljit=%s canopies=%d" % [
			"1" if ua.has("--nofolgrad") else "0",
			"1" if ua.has("--nofoljit") else "0", _foliage_cache.size()])
	if ua.has("--terwrap"):
		# Phase 2 row 4 (POLISH-BRIEF: "a storybook material: wrap lighting ... on terrain"). The engine's
		# wrap diffuse is a material property, not a shader, so this costs no draws and no extra pass - but
		# the terrain is the largest surface in frame, which is why the brief rates this row the highest
		# floor risk of Phase 2 and why it is priced per family instead of assumed free.
		Art.set_wrap_terrain(true)
		print("AB terwrap diffuse=%d" % Art.vc_mat().diffuse_mode)
	if ua.has("--propwrap"):
		# The same property on the hand-placed prop family (the cached Art.mat set: every building, post,
		# crate, boat, trunk and rock). Emissive props are skipped, as with the rim.
		Art.set_wrap_props(true)
		var wrapped := 0
		for m in Art._mats.values():
			if m.diffuse_mode == Art.WRAP_DIFFUSE:
				wrapped += 1
		print("AB propwrap cached=%d wrapped=%d" % [Art._mats.size(), wrapped])
	if ua.has("--folgrad") or ua.has("--foljit"):
		# Canopy family: both are ALBEDO multipliers in FOLIAGE_SHADER, set on the cache after the island
		# is built. Two switches, one walk, so the table can price them apart.
		for m in _foliage_cache.values():
			if ua.has("--folgrad"):
				m.set_shader_parameter("grad_k", 1.0)
			if ua.has("--foljit"):
				m.set_shader_parameter("jit_k", 1.0)
		print("AB folgrad=%s foljit=%s canopies=%d" % [
			"1" if ua.has("--folgrad") else "0",
			"1" if ua.has("--foljit") else "0", _foliage_cache.size()])
	if ua.has("--novig"):
		# Phase 2 row 2. The vignette is one full-resolution blended quad, which is fill, which is the
		# one quantity PERF does not report - so it gets the same treatment as the rim: hide it on the
		# same build and read the difference.
		if ui != null and ui.vignette != null:
			ui.vignette.visible = false
			print("AB novig")
		else:
			print("AB novig vignette absent (VIGNETTE_ENABLED is false, so this build already ships none)")
	var fovi := ua.find("--fov")
	if fovi >= 0 and fovi + 1 < ua.size():
		# Framing has to be comparable without a rebuild, the same reason --tonemap exists: two frames
		# from two builds differ by more than the framing. Camera3D.fov is vertical.
		if rig != null and rig.cam != null:
			rig.cam.fov = float(ua[fovi + 1])
			print("AB fov=%.1f" % rig.cam.fov)
		else:
			print("AB fov rig IS NULL - toggle ran too early")
	var rampi := ua.find("--ramp")
	if rampi >= 0 and rampi + 1 < ua.size():
		# Row 3's first lever: the exponent on the horizon-to-zenith ramp. Lower reaches the blue lower
		# in the dome, which is where the day gate's own zenith box and the noon eye both sit.
		sky_ramp_exp = float(ua[rampi + 1])
		print("AB ramp exponent=%.3f (authored 0.450)" % sky_ramp_exp)
	var vari := ua.find("--zenith")
	if vari >= 0 and vari + 1 < ua.size():
		# Row 3's second lever: deepen the noon zenith itself rather than move the ramp.
		zenith_deepen = float(ua[vari + 1])
		print("AB zenith deepen=%.2f (0 = authored)" % zenith_deepen)
	if ua.has("--nofog"):
		# Phase 2 row 2's third item, and it is a price rather than a feature: the depth haze already
		# exists and the harbour pass tuned it (fog_sky_affect 0 so the sky keeps its own ramp, density
		# lerped by day_k, colour keyed to the horizon). So this row's duty is to record what that haze
		# costs on the floor, the same service `--skioff` is for row 3, and to leave the tuning alone
		# unless a frame says otherwise.
		env.fog_enabled = false
		print("AB nofog fog_enabled=%s" % str(env.fog_enabled))
	var tmi := ua.find("--tonemap")
	if tmi >= 0 and tmi + 1 < ua.size():
		# The day frame clips at the sea and the horizon (docs/evidence/polish/p2before), and the
		# tonemapping curve is the lever that decides how hard highlights roll off. Three candidate
		# curves from ONE build beats three builds: the ints are the engine's TonemapMode order, read
		# off the `tonemap_mode` property hint_string on 4.7.2 ("Linear,Reinhard,Filmic,ACES,AgX";
		# there is no Neutral in this engine, guessing it aborts _ready).
		var modes := {"linear": 0, "reinhard": 1, "filmic": 2, "aces": 3, "agx": 4}
		var key := String(ua[tmi + 1]).to_lower()
		if modes.has(key):
			var was := int(env.tonemap_mode)
			env.tonemap_mode = modes[key]
			print("AB tonemap=%s was=%d now=%d" % [key, was, int(env.tonemap_mode)])
		else:
			print("AB tonemap UNKNOWN '%s' (linear reinhard filmic aces agx)" % key)
	if ua.has("--shadowoff"):
		sun.shadow_enabled = false
		print("AB shadowoff")
	if ua.has("--skioff"):
		for n in [clouds_a, clouds_b, stars, sun_disc, moon_disc, birds]:
			if n != null:
				n.visible = false
		print("AB skioff")
	if ua.has("--wateroff") and water_node != null:
		water_node.visible = false
		water_far_mat.render_priority = -50
		print("AB wateroff")
	if ua.has("--noseamerge") and water_mat != null:
		# The sea-line merge is the shipped path now (row 5): --seamerge was measured on the Lantern
		# Cove crop, where the authored snap left a 2.46 grey-level step across one row, 8.4x the
		# frame's typical row step, and the eye agreed the frame had a crisp straight boundary there
		# that the merged build does not. Cost moved nothing: five arms, one APK, 60 s each, every
		# counter identical (60 59 43 43 84476 84476 219.2). This arm exists so the next session can
		# A/B the shipped look back to the old one, and prints the value read out of the material.
		water_mat.set_shader_parameter("seam_k", 0.0)
		print("AB noseamerge seam_k=%s (the pre-row-5 authored snap restored)"
				% str(water_mat.get_shader_parameter("seam_k")))
	if ua.has("--seamerge") and water_mat != null:
		# Kept so the old attribution arms still mean what they say; it is now the default.
		water_mat.set_shader_parameter("seam_k", 1.0)
		print("AB seamerge seam_k=%s (depth eases over ~90 m past the 340 m box instead of snapping -8 m)"
				% str(water_mat.get_shader_parameter("seam_k")))
	if ua.has("--foamcell") and water_mat != null:
		water_mat.set_shader_parameter("foam_k", 1.0)
		print("AB foamcell foam_k=%s (foam phase and depth dither move off the world grid)"
				% str(water_mat.get_shader_parameter("foam_k")))
	if ua.has("--grassoff"):
		for c in get_children():
			if c is MultiMeshInstance3D and c.multimesh.instance_count < 500:
				c.visible = false
		print("AB grassoff")
	if ua.has("--nohud"):
		# Draw-call attribution (POLISH-BRIEF Phase 1). The main pass reports 158 draw calls with the
		# shadow pass off, and 28 instanced layers plus six MeshInstance3D nodes do not add up to that,
		# so the remainder is either the code-built HUD (every Control is its own canvas draw) or the
		# 3D scene. This switch buys the first half of that answer: whatever survives is the HUD.
		if ui != null:
			ui.visible = false
			print("AB nohud hud_hidden=1")
		else:
			print("AB nohud ui IS NULL - toggle ran too early, the number below means nothing")
	if ua.has("--noscene"):
		# ...and this buys the other half: everything standing in the world goes away, the player stays
		# so the camera and the HUD still behave normally. base minus noscene is what the scenery costs
		# in draw calls; what is left is the HUD plus the ground plane plus the water.
		var hidden := 0
		for c in get_children():
			if c is Node3D and c != player and c.name != "terrain" and c != water_node:
				c.visible = false
				hidden += 1
		print("AB noscene hidden=%d of children=%d" % [hidden, get_child_count()])
	if ua.has("--abilities"):
		player.grant("gloves")
		player.grant("cloak")
		print("ABILITIES granted climb=%s glide=%s" % [str(player.can_climb), str(player.can_glide)])
	if ua.has("--demo"):
		_demo_t = 2.5
		_demo_on = true
	if ua.has("--aerial"):
		var c := Camera3D.new()
		add_child(c)
		c.global_position = Vector3(180.0, 190.0, 230.0)
		c.look_at(Vector3(0.0, 6.0, 0.0), Vector3.UP)
		c.fov = 60.0
		c.current = true
	# Sky-check camera: a fixed, repeatable view of the sky above the harbor so a
	# night frame can be captured headless instead of waiting out the 480 s cycle.
	if ua.has("--skyshot"):
		var c2 := Camera3D.new()
		add_child(c2)
		c2.global_position = Vector3(60.0, 12.0, 60.0)
		var az := deg_to_rad(215.0)
		var el := deg_to_rad(34.0)
		var look := Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))
		c2.look_at(c2.global_position + look, Vector3.UP)
		c2.fov = 62.0
		c2.current = true
	if ua.has("--athollow"):
		# Stand on the hollow's mill crystal: the gate uses the content's own anchor rather than a
		# hand-typed coordinate, so a moved discovery cannot leave the check testing empty ground.
		_dev_at_anchor = "hollow_pool"  # the tarn shore: the frame has to show the water
		_dev_tp = 0.9
	if ua.has("--atmoor"):
		# Stand exactly on the moor round tower's crystal: the gate has to prove that arriving at
		# a moor discovery discovers it, and a hand-typed coordinate would be a second,
		# drift-prone copy of where the content actually is.
		_dev_at_anchor = "moor_tower"
		_dev_tp = 0.9
	if ua.has("--glow"):
		# The bloom question in docs/ITEM9-SPEC.md is a measurement, not an opinion, and the only
		# honest measurement is the game's own fps self-report with glow on. Off unless asked for,
		# so the shipped look and the gate's numbers are untouched by this flag existing. Threshold
		# 1.0 keeps it to things that already emit above 1.0 (lamps, the moon) instead of letting it
		# milk the pale terrain and the sea.
		env.glow_enabled = true
		env.glow_normalized = true
		env.glow_intensity = 0.35
		env.glow_strength = 0.55
		env.glow_bloom = 0.3
		env.glow_hdr_threshold = 1.0
		env.glow_hdr_scale = 0.6
		env.glow_levels[0] = 0.6
		env.glow_levels[1] = 0.3
		print("GLOW enabled=1 intensity=0.35 strength=0.55 bloom=0.30 threshold=1.00")
	if ua.has("--settingsreset"):
		# The device gate leaves the tablet in a normal state for the next run and for a
		# human, and proves the reset path works.
		SaveService.reset_settings()
	if ua.has("--settings"):
		# Opens the settings panel at boot: a frame can show it without a walk
		# to the thumb cluster, and a desktop run can screenshot it.
		_dev_settings = true
	if ua.has("--meetall"):
		# Drives every resident through the same meet path the touch button uses, so the
		# device gate can prove all five have dialogue and persist, without five walks.
		_dev_meet_all = true
	if ua.has("--journal"):
		_dev_journal = true
	if ua.has("--talk"):
		# Opens a conversation and leaves it up, so a still frame can show the panel.
		_dev_talk = true
	var fi := ua.find("--find")
	if fi >= 0 and fi + 1 < ua.size():
		# Dev only: record finds without walking to them, so the atlas's travel and inspect
		# paths can be tested from a fresh save without replaying the island.
		for t in String(ua[fi + 1]).split(","):
			if t.strip_edges() != "":
				_dev_find.append(t.strip_edges())
	var ti := ua.find("--travel")
	if ti >= 0 and ti + 1 < ua.size():
		# Dev only: stand the player at a found table and press the atlas's travel button the
		# way a thumb would; the gate reads TRAVEL and ATPOS off the log.
		_dev_travel_dest = String(ua[ti + 1])
		_dev_travel_t = 1.4
		_dev_travel_done = false
	if ua.has("--atlas"):
		# Dev only: drive the atlas's touch model headless - pinch-zoom, drag-pan, tap a
		# stamped mark - and print ATLASACT with the real numbers so a gate can read them.
		_dev_atlas = true
		_dev_atlas_t = 1.2
		_dev_atlas_phase = 0
		_dev_atlas_f = 0
		if _dev_find.is_empty():
			_dev_find.append("survey")   # a stamp must exist for the inspect to tap
	# Applied here, after every arg that can yet add a find has said its piece: the stamps
	# live in the saved fog image, but the names and regions have to be re-learned from the
	# found list for the atlas to read them on a tap.
	for id in SaveService.found:
		_register_landmark(String(id))
	for id in _dev_find:
		_dev_find_id(String(id))
	var ni := ua.find("--npc")
	if ni >= 0 and ua.size() > ni + 1:
		# Drop the player within earshot of resident N: the talk button is only reachable
		# by walking to someone, and the gate must not depend on pathfinding.
		_dev_npc = int(ua[ni + 1])
		_dev_tp = 0.8
	if ua.has("--twotalk"):
		# M5: the two-pointer Talk case (roadmap 1.0). Same staging as --npc 0, then two
		# synthesized fingers drive the SHIPPED routing: stick held on pointer 0, press and
		# release on pointer 1 over the real TALK Button. See _tt_step for the verdict lines.
		_dev_npc = 0
		_dev_tp = 0.8
		_tt_on = true
		print("AB twotalk=1 stage=npc0 pointers=0=stick 1=talk verdict=dialogue_state")
	if ua.has("--ritwalk"):
		# M11: stand the player at Pell's pot, the way --npc stands them at an earshot.
		# The ritual prompt only exists within reach, and the device gate must tap it
		# without a walk. Self-verifying the honest way: "AB ritwalk" is printed by
		# _update_ritual only once the hold has landed AND the prompt is on screen
		# (RITPROMPT then proves the button for the gate's tap); a stage that never
		# shows prints a FAIL line the gate cannot mistake for the verdict.
		# M12: an optional ritual id parks at any of the five stands; a bare --ritwalk
		# keeps meaning the pot, so the M11 gate rows stay byte-identical.
		_dev_rit_tp = 1.0
		var rwi := ua.find("--ritwalk")
		if rwi + 1 < ua.size() and String(ua[rwi + 1]) in Rituals.all_ids():
			_dev_rit_target = String(ua[rwi + 1])
	if ua.has("--schedtest"):
		# M12: the scripted schedule walk. Forces the day bucket, measures that the
		# residents really walked to their new posts, proves the bucket line leads a
		# conversation at dusk/night and the story line leads by day, then reads the
		# journal's Today page. Self-verifying: every step prints SCHEDULEDTEST, and
		# the last line carries the combined verdict.
		_sched_test = true
		var sti := ua.find("--schedtest")
		# A bare --schedtest (the device harness form) must never eat the flag that
		# follows it: devargs appends --skip-title, and steps are comma lists, never
		# dashed.
		if sti + 1 < ua.size() and not String(ua[sti + 1]).begins_with("--"):
			for s in String(ua[sti + 1]).split(","):
				if String(s).length() > 0:
					_sched_test_steps.append(String(s))
	var dji := ua.find("--dayjump")
	if dji >= 0 and dji + 1 < ua.size():
		# Dev only: roll the clock forward N days without waiting out the day cycle.
		# Persistence semantics match a real dawn: the new day rides the next autosave,
		# so a same-lane relaunch after a dayjump boots ON the jumped day.
		_dev_dayjump = int(String(ua[dji + 1]))
	var wsi := ua.find("--warmthspot")
	if wsi >= 0 and wsi + 1 < ua.size():
		# M12b dev only: park at one warmth spot the way --ritwalk parks at the pot, so
		# the device gate can tap the prompt without a walk. AB warmth=1 is printed by
		# _update_warmth only once the prompt is actually on screen; a park that never
		# raises it prints FAIL instead, so a silent stage can never read as a pass.
		_dev_warmth_target = String(ua[wsi + 1])
		_dev_warmth_tp = 1.0
	if ua.has("--warmthtest"):
		# M12b desktop harness: fire all fifteen micro-interactions, the shelf sheet and
		# every letter through the SHIPPED handlers (the same Buttons a thumb presses),
		# then flush the save. Self-verifying: every step prints WARMTHTEST, the last
		# carries the verdict, and the run quits on that line.
		_warm_test = true
		print("AB warmthtest=1 verdict=done_line")
	if ua.has("--lettertest"):
		# M12b desktop/device harness: finish every original resident's story through the
		# real conversation engine (recording the finds and standing at the night posts
		# dev-style), which delivers all ten letters through the same _complete_step a
		# player triggers, then flushes. LETTERS done is the verdict line.
		_letter_test = true
		print("AB lettertest=1 verdict=done_line")
	var rti := ua.find("--ritualtest")
	if rti >= 0 and rti + 1 < ua.size():
		# Desktop harness: a scripted walk of the shipped handlers (the very Buttons the
		# panel builds, emitting their pressed signal) across a whole ritual, then the
		# journal and a save flush, then quit. Device gates use REAL taps instead; this
		# exists so the state machine can be proven headless, where nothing taps.
		_rit_test = String(ua[rti + 1])
		print("AB ritualtest=1 mode=%s verdict=done_line" % _rit_test)
	if ua.has("--lookmoon"):
		# Aim the real gameplay camera at the moon: the night check needs a device frame
		# that actually contains it, and on device the only camera is this rig.
		_dev_aim_moon = true
	if ua.has("--ob"):
		# M13 desktop proof: the onboarding beats arm at 2/4/6 s instead of 12/40/100,
		# so one headless boot can print OBNOTE lines and prove the engine end to end.
		# The shipped beats are what the three device runs experience.
		_dev_ob = true
		print("AB ob=1 beats=2/4/6 verdict=obnote_lines")
	if ua.has("--obdemo"):
		# M13 desktop proof: drives the very call sites the touch paths use (a walk-up
		# find, Maren's finish, today's soup) so one headless boot prints the three
		# ONBOARD lines and retires each beat hint on its event. Same shape as --meetall
		# and --ritualtest: exercise the shipped path, print a verdict, quit.
		_dev_ob = true
		_dev_obdemo = true
		print("AB obdemo=1 verdict=onboard_lines")
	if ua.has("--ending"):
		# Dev only: fire the ending state on demand so the aurora frame can be tested from
		# any camera, not only after a full summit walk.
		_ending()
	ui.apply_settings()
	if _dev_settings and ui != null:
		ui.toggle_settings()
	_build_residents()
	if _dev_meet_all:
		_meet_all()
	# M11: the daily layer stands up after the residents (the pot leans on Pell's post)
	# and before the first frame's prompt pass. A dayjump lands BEFORE the boot state
	# line, so the day the log names is the day the gate plays on.
	if _dev_dayjump != 0:
		day = maxi(1, day + _dev_dayjump)
		print("DAYJUMP day=%d jumped=%d" % [day, _dev_dayjump])
		SaveService.request_save()
	_build_rituals()
	_rit_boot_report()
	_rit5_boot_report()
	if not is_inf(at_x):
		var tp := Island.snap_to_land(at_x, at_z, 1.6, 26.0)
		if _dev_wade:
			# Park in the wading band at the raw point. Depth is the player's own rule
			# (player.gd: depth>0 wades, >WADE_DEPTH 0.85 stops a walk cold), so the parked
			# spot is provably in the state every dip sample carried.
			var dpt := Island.depth(at_x, at_z)
			if dpt > 0.0 and dpt <= 0.85:
				player.global_position = Vector3(at_x, Island.height(at_x, at_z) + 0.4, at_z)
				print("AB wade=1 depth=%.2f pos=%s (parked IN the wading band)" % [dpt, str(player.global_position)])
				print("DEVAT player=%s" % str(player.global_position))
			else:
				print("AB wade=0 depth=%.2f --at point is not a wading spot; falling back to land" % dpt)
				if not is_inf(tp.x):
					player.global_position = tp + Vector3(0, 0.4, 0)
		elif not is_inf(tp.x):
			player.global_position = tp + Vector3(0, 0.4, 0)
			print("DEVAT player=%s" % str(player.global_position))
	if _dev_journal:
		ui.open_journal()
	print("WORLD READY found=%d total=%d met=%d loaded=%s hour=%.2f player=%s" % [SaveService.found_count(), SaveService.total_count(), SaveService.met_count(), str(loaded), _hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS), str(player.global_position)])
	if _dev_footprints:
		# The carried-save proof in one line: where the save put the player, what the
		# ground there measures, and which (if any) hero building's wall rectangle
		# encloses the point. The rectangles are the shipped collision envelopes at
		# walk height plus the capsule's half-body (the mill wall 5.4 x 4.0, the hut box
		# 6.0 x 4.6 turned by its own 0.6 rad, the windmill tower and the lighthouse
		# plinth as circles r 2.0/5.2): M14c kept every one of them byte-identical, so a
		# save coordinate that stood on open ground against the old build still does, and
		# this line proves the loaded point really is outside instead of trusting that.
		var pp: Vector3 = player.global_position
		var inside := "none"
		for fb in [["hollow_mill", 2.7 + 0.35, 2.0 + 0.35, 0.0], ["hut", 3.0 + 0.35, 2.3 + 0.35, 0.6]]:
			if not anchors.has(fb[0]):
				continue
			var d := Vector2(pp.x, pp.z) - Vector2(anchors[fb[0]].x, anchors[fb[0]].z)
			d = d.rotated(-float(fb[3]))
			if absf(d.x) < float(fb[1]) and absf(d.y) < float(fb[2]):
				inside = String(fb[0])
		for fb in [["windmill", 2.0 + 0.35], ["lighthouse", 5.2 + 0.35]]:
			if anchors.has(fb[0]) and Vector2(pp.x, pp.z).distance_to(
					Vector2(anchors[fb[0]].x, anchors[fb[0]].z)) < float(fb[1]):
				inside = String(fb[0])
		print("FOOTPRINT player=%s terrain=%.2f inside=%s" % [str(pp), Island.height(pp.x, pp.z), inside])
	var terr := get_node_or_null("terrain")
	if terr != null:
		print("TERRAIN aabb=%s surf=%d" % [str(terr.mesh.get_aabb()), terr.mesh.get_surface_count()])


# ---------------------------------------------------------------- env

func _build_env() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var sky_sh := Shader.new()
	sky_sh.code = SKY_SHADER
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = sky_sh
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_BG
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# A touch of grade, on purpose, and it is not a filter: filmic alone desaturates the pastel
	# sky toward white, which is why the day frames read washed out and the horizon disappears.
	# Contrast and saturation put the storybook palette back. This is a screen-space pass, not
	# glow: bloom stays off, because glow was measured at -7 fps and 881 stars to 94
	# (docs/ITEM9-SPEC.md). These are the only adjustment properties Godot 4.7 has -
	# adjustment_enabled/brightness/contrast/saturation/color_correction. There is no
	# adjustment_white_point: guessing it aborted _build_env before the sun existed, and one
	# error here costs 1044 errors a run down the line.
	env.adjustment_enabled = true
	# Grade-level exposure, not palette-level: the day frame's near-horizon band sums its cream
	# albedo and the sun's horizon glow to about 0.86 linear, and the last stretch of the filmic
	# curve flattens that into white. Measured on the TB373FU at pinned noon: 17.5% of the sky box
	# sat at or above 95% luminance with no gain, and the day gate's new clip cap (<=15%) is right
	# to call that a sheet. A 5% pull at the grade brings the fraction down without touching the
	# palette or the hue of the ramp the pass authored.
	env.adjustment_brightness = 0.95
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.14
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	# 5 degrees is the real sun's angular size, and on a stylized island it costs the very thing
	# the pass is for: a frame review of the harbour called the shadows "smudges rather than
	# form-defining shapes". A smaller disc is physically wrong by 3 degrees and reads as drawn
	# light, which is what a storybook wants. Same cost, one line.
	sun.light_angular_distance = 2.0
	# Frame budget, Phase 1 (POLISH-BRIEF). The engine defaults the shadow range to 100 m spread over
	# four cascades, which is wider than half the island, so nearly everything on screen is drawn a
	# second time into the shadow map. The measured A/B prices that pass on its own: 212,274 of the
	# 329,582 primitives in frame and 100 of 258 draw calls (shadowoff row,
	# docs/evidence/polish/ab/attribution.tsv - 329,582 -> 117,308 prim, 258 -> 158 draw). Halving the
	# range takes every caster past 50 m out of all four cascades, and because the same atlas now
	# covers half the distance what survives is *sharper*, not softer: the range was making the
	# smudges, not the light disc. fade_start keeps the last 30% a soft fade so nothing pops at the
	# edge of the range, and blend_splits stays off because blending costs a pass to hide a seam that
	# the fade already covers.
	sun.directional_shadow_max_distance = 50.0
	sun.directional_shadow_fade_start = 0.7
	# Tried and reverted (docs/POLISH-REPORT.md, cut 3): PSSM 2 splits instead of the default 4. The
	# reasoning was that each caster is drawn once per cascade, so fewer cascades means fewer draw calls.
	# Measured on the tablet it did the opposite: primitives fell 159,706 -> 137,842 but draw calls ROSE
	# 187 -> 196. The split fractions are 0.1/0.2/0.5 of max_distance, so the near cascades cover 5 m and
	# 10 m and cull most of the scene; drop to two splits and a single cascade now spans 10 m to 50 m,
	# which every tree and prop falls inside. Cascade count is not what billed the draws - coverage is.
	# Primitives were already inside budget, draws were not, so the default four splits stays.
	add_child(sun)


# ---------------------------------------------------------------- terrain

# Phase 2 row 4, terrain family: the storybook vertex-colour gradient. M14b rank 2 SHIPS it -
# "low-frequency ground tone variation" is exactly what ter_grad bakes (warm highlight on
# flattish high ground, cool green on flattish low ground, a hue-broken third mottle band).
# --notergrad A/Bs back to the flatter row-3 colouring.
var ter_grad := true

# Phase 2 row 5: wet sand. M14b rank 1 SHIPS it: the GRAPHICS-1.0 acceptance demands a visible
# wet-sand band, so the tuned window (full weight below h 0.6, gone by 1.9, low-slope gate) is now
# the default path and --nowetband A/Bs back to the dry shore. --wetband keeps its probe prints.
var wet_band := true
# The switch has to prove the mesh consumed it. The arithmetic of the band means nothing: an
# earlier version of this switch printed wet_k=0.99 while the rendered sand did not move by so much
# as a grey level, because the band's height window had never been checked against the heights the
# shore actually has. These two counters are read out at the end of the terrain build.
var wet_calls := 0
var wet_tinted := 0
var wet_probe := Vector3(INF, 0.0, INF)   # --at park, so the count can be read at the framing cropped
var wet_min := Vector3(INF, 0.0, INF)
var wet_max := Vector3(-INF, 0.0, -INF)
var wet_near := 0
var wet_nearest := INF
var wet_at := Vector3(INF, INF, INF)   # position and height of the tinted vertex nearest the probe
var wet_col := Color(1, 1, 1)          # the colour that vertex was given, after the wet lerp
var wet_mesh := 0            # shore colour calls made by the terrain mesh build
var wet_mesh_tinted := 0     # ... of those, the ones actually tinted: this is the visible number
var wet_in_build := false    # set only around _build_terrain(), to separate mesh from map pixels
var wet_bold := false        # --wetbold: forces the band to full weight, to test if it reaches the screen


# M14b rank 1: --oldfoam sets this before _build_water; the dev-switch block below pushes it
# onto the material so the arm self-verifies from the parameter the shader actually holds.
var _old_foam := false

# M14b rank 1: sea/sky separation at noon. The horizon haze colour rides env.fog_light_color,
# and at noon that cream is what the distant sea fogs toward, so the sea washes into the sky.
# sea_sep pulls the fog colour toward a cool teal that is still inside the palette (no post,
# no sky change); the far sea keeps tracking the horizon colour itself. 0.0 = authored.
var sea_sep := 0.55

# M14b rank 2: the path mask. Straight trails between the island's own anchor pairs, drawn into
# the terrain vertex colours as a worn sandy band ~2.4 m wide: the review's "no paths" complaint.
# Built after _build_content (the anchors exist before the terrain mesh does), gated to gentle,
# dry vertices inside _terrain_color, so trails fade out at cliffs, shore and summit on their own.
var _path_segs: PackedVector2Array = []


func _build_paths() -> void:
	var edges := [
		["hut", "dock"], ["hut", "windmill"], ["windmill", "stones"],
		["stones", "lighthouse"], ["windmill", "peak"], ["cove", "dock"],
		["moor_tower", "moor_bothy"], ["moor_bothy", "moor_causeway"],
		["hollow_mill", "hollow_bridge"],
	]
	for e in edges:
		if not anchors.has(e[0]) or not anchors.has(e[1]):
			push_warning("PATH edge skipped, missing anchor %s/%s" % [e[0], e[1]])
			continue
		var a: Vector3 = anchors[e[0]]
		var b: Vector3 = anchors[e[1]]
		_path_segs.append(Vector2(a.x, a.z))
		_path_segs.append(Vector2(b.x, b.z))
	print("PATH edges=%d width=2.4m" % (_path_segs.size() / 2))


## Squared distance from (x,z) to the nearest path segment; INF when there are no paths.
func _path_dist2(x: float, z: float) -> float:
	var best := INF
	var p := Vector2(x, z)
	var i := 0
	while i + 1 < _path_segs.size():
		var a: Vector2 = _path_segs[i]
		var b: Vector2 = _path_segs[i + 1]
		var ab := b - a
		var t := clampf(p.dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, p.distance_squared_to(a + ab * t))
		i += 2
	return best


func _terrain_color(h: float, s: float, x: float = 0.0, z: float = 0.0) -> Color:
	if h < -0.4:
		return Color(0.16, 0.33, 0.40)          # sand below the waterline
	# The grass was 0.36/0.55/0.28: blue-dominant, which under a cool ambient rendered as mint and
	# fought the warm sky in every dusk frame (ART-DIRECTION pillar 1 wants sage). The target is the
	# specified 0.40/0.53/0.25: greener red, less blue, a hair less luminance, so the ground takes
	# the warm key instead of reflecting the blue sky back at it.
	var grass := Color(0.40, 0.53, 0.25).lerp(Color(0.22, 0.40, 0.22), clampf((h - 1.5) / 14.0, 0.0, 1.0))
	var c := Color(0.90, 0.82, 0.60).lerp(grass, smoothstep(0.9, 2.7, h))
	c = c.lerp(Color(0.50, 0.47, 0.45), smoothstep(0.55, 0.95, s))          # cliffs go rocky
	c = c.lerp(Color(0.30, 0.34, 0.31), smoothstep(13.0, 19.5, h) * (1.0 - smoothstep(0.75, 1.05, s)))
	# M14e defect 2: the snowline was height-only, so the near-vertical flank of the peak
	# carried the full weight of the same (0.93, 0.95, 0.97) as the walkable plateau. At
	# dusk the low sun lit that flank edge-on from the lake and it read as a vertical
	# white pillar standing in the sky (ray-march: the streak column hits the flank at
	# 213-225 m, slope 0.67-0.96; hiding the directional light in a probe run removed it).
	# Snow now sits where snow sits:
	# the weight fades out over cliff slope, so the flanks stay the dusk-toned rock of
	# the line above and the plateau keeps its cap. The gate is the same cliff ramp the
	# rock lerp uses, so the two never fight over a face.
	c = c.lerp(Color(0.93, 0.95, 0.97),
		smoothstep(20.0, 24.5, h) * (1.0 - smoothstep(0.55, 0.95, s)))      # snow sits on the peak's flats
	# Phase 2 row 5: the wet band, a height band because this colour is baked per vertex and the
	# terrain mesh steps 3.09 m (res 110 over 340 m) - a band thinner than one step samples a single
	# vertex and scallops instead of lining. The window is measured, not guessed. It started at
	# smoothstep(0.15, 1.15, h) and that band cannot be seen: the tinted vertex 7 m in front of the
	# crop's camera sits at h=0.81, where that curve leaves only 0.17 of weight, so the vertex was
	# handed colour (0.88, 0.81, 0.59) - dry sand is (0.90, 0.82, 0.60) - and the whole cropped beach
	# moved by at most 0.83 grey levels. Everything below h~0.5 that the old band tinted hardest is
	# under the water sheet anyway. The authored sand-to-grass ramp starts at h=0.9, so the visible
	# dry strip is roughly h 0..0.9 and the window is now centred on it: full weight below 0.6, gone
	# by 1.9. The low-slope gate stays, to keep it off the cliff faces.
	if wet_band:
		wet_calls += 1
		if wet_in_build:
			wet_mesh += 1
		# M14b: the slope gate was 0.30 and that is steeper than the harbour beach the camera stands on
		# (the wading park at -66,131 probes s=0.33), so the band shipped, tinted 2,310 vertices and
		# left the beach in every gameplay frame untouched: the nearest tinted vertex carried 0.02 of
		# its weight. A beach is a slope; 0.60 keeps the band off cliff faces and still covers the sand
		# the player walks on. Proven on the same build through the --wetband probe line.
		var wet := (1.0 - smoothstep(0.6, 1.9, h)) * (1.0 - clampf(s / 0.60, 0.0, 1.0))
		if wet > 0.05:
			wet_tinted += 1
			if wet_in_build:
				# Where, not just how many. The first version printed a global count and that count was
				# worthless: it said 984 calls tinted while the cropped beach stayed dry to within 0.83
				# grey levels, and a number with no coordinate cannot tell whether the band missed the
				# shore or the shore the camera sees is drawn by something this function does not touch.
				wet_mesh_tinted += 1
				wet_min = Vector3(minf(wet_min.x, x), 0.0, minf(wet_min.z, z))
				wet_max = Vector3(maxf(wet_max.x, x), 0.0, maxf(wet_max.z, z))
				if not is_inf(wet_probe.x):
					var d := Vector2(x - wet_probe.x, z - wet_probe.z).length()
					if d <= 40.0:
						wet_near += 1
					if d < wet_nearest:
						wet_nearest = d
						wet_at = Vector3(x, h, z)
						wet_col = c.lerp(Color(0.44, 0.40, 0.33), wet * 0.62)
		if wet_bold and wet > 0.05:
			wet = 1.0
		c = c.lerp(Color(0.44, 0.40, 0.33), wet * 0.62)
	# Mottling, at the specified 0.10 of peak darkening. The intent was already written here; the
	# original 0.055 was too small to survive the filmic curve, so a wide meadow rendered as one flat
	# value and the mid-ground had no shape. The 0.10 is split across two wavelengths (62/38) rather
	# than spent on one, so the patches read meadow-sized instead of stripe-sized.
	var mottle := 0.10
	# M14b rank 2, the path mask: a worn sandy band along each anchor-to-anchor trail, gated to
	# gentle dry ground so paths vanish at cliffs, the waterline and the summit. The band is a
	# vertex-colour lerp, so it costs nothing per frame; the distance test runs once per vertex
	# at build, over a fixed nine-segment list. The window is deliberately narrow (core 1.5 m,
	# gone by 2.3 m) and the tint shallow: the terrain steps 3.09 m per quad, so a wide band
	# bakes into one huge pale wedge whose straight edge is a triangle boundary, which reads as
	# a missing texture rather than a trail (measured on the first moor capture).
	if not _path_segs.is_empty() and h > 1.2 and s < 0.42:
		var pd2 := _path_dist2(x, z)
		if pd2 < 5.3:
			var wear := (1.0 - smoothstep(1.5, 2.3, sqrt(pd2))) * (1.0 - smoothstep(0.18, 0.42, s))
			c = c.lerp(Color(0.78, 0.70, 0.52), wear * 0.30)
	if ter_grad:
		# ART-DIRECTION pillar 3 wants the ground modelled by value, not just tinted by altitude, and the
		# row-3 read of the noon frame was that the mid island carries one value across a wide flat run.
		# So the gradient follows the *form*: flattish high ground takes a warm highlight (it is what
		# catches the key), flattish low ground takes a cool green (it is what holds the sky's fill), and
		# the shore keeps the existing sand-to-grass band untouched, because rows 2 and 3 both handed the
		# sea-line merge to row 5 and I am not spending this row's budget there. Both lerps are gated on
		# `flat`, so cliffs keep the rocky colour row 1 measured and kept.
		var flat := 1.0 - clampf(s / 0.55, 0.0, 1.0)
		c = c.lerp(Color(0.95, 0.87, 0.63), smoothstep(1.3, 3.6, h) * flat * 0.16)
		c = c.lerp(Color(0.31, 0.45, 0.30), (1.0 - smoothstep(1.0, 2.9, h)) * flat * 0.20)
		# A third, shorter mottle band, and a hue break (greener in the hollows, drier on the rises), so a
		# wide meadow has a direction to its variation instead of one dimmer/one brighter value. The peak
		# stays 0.10 of darkening; 0.13 is the row-4 number, still under the 0.15 the art checklist allows.
		var third := 0.5 + 0.5 * sin(x * 0.83 - z * 0.59)
		var hue := (0.5 + 0.5 * sin(x * 0.113 + z * 0.097)) - 0.5
		c = c.darkened(0.13 * (0.46 * (0.5 + 0.5 * sin(x * 0.31 + z * 0.17)) + 0.28 * (0.5 + 0.5 * sin(x * 0.061 - z * 0.043)) + 0.26 * third))
		c.r = clampf(c.r + hue * -0.018, 0.0, 1.0)
		c.g = clampf(c.g + hue * 0.022, 0.0, 1.0)
		return c
	return c.darkened(mottle * (0.62 * (0.5 + 0.5 * sin(x * 0.31 + z * 0.17)) + 0.38 * (0.5 + 0.5 * sin(x * 0.061 - z * 0.043))))


func _build_terrain() -> void:
	var res := 110
	var step := Island.SIZE / float(res)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in res:
		for j in res:
			var x0 := -Island.HALF + float(j) * step
			var z0 := -Island.HALF + float(i) * step
			var pts := [
				Vector3(x0, Island.height(x0, z0), z0),
				Vector3(x0 + step, Island.height(x0 + step, z0), z0),
				Vector3(x0 + step, Island.height(x0 + step, z0 + step), z0 + step),
				Vector3(x0, Island.height(x0, z0 + step), z0 + step),
			]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = pts[tri[0]]
				var b: Vector3 = pts[tri[1]]
				var c: Vector3 = pts[tri[2]]
				var n := (b - a).cross(c - a).normalized()
				if n.y < 0.0:
					n = -n
				for p in [a, b, c]:
					st.set_color(_terrain_color(p.y, Island.slope(p.x, p.z), p.x, p.z))
					st.set_normal(n)
					st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.name = "terrain"
	mi.mesh = st.commit()
	mi.material_override = Art.vc_mat()
	# Frame budget, Phase 1, cut 2. The terrain is one mesh of 110 x 110 quads = 24,200 triangles, and
	# it was casting: four cascades over one 24,200-triangle mesh is the bulk of the 156,098 primitives
	# the shadow pass still charged after cut 1 (docs/evidence/polish/cut2/ab/attribution.tsv: base
	# 273,406 primitives against 117,308 with --shadowoff, for only 31 draw calls - a per-cascade cost
	# only a single big mesh can have). A heightmap this smooth has nothing to shadow but itself, and
	# the island's depth read comes from the shapes standing on it: the ground still *receives* every
	# tree, hut and rock shadow, it just stops drawing itself into the shadow map twice over. The water
	# plane below gets the same treatment for the same reason, with less to argue about.
	mi.cast_shadow = MeshInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	var sb := StaticBody3D.new()
	sb.collision_layer = 3
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	var n := 341
	hm.map_width = n
	hm.map_depth = n
	var data := PackedFloat32Array()
	data.resize(n * n)
	for iz in n:
		for ix in n:
			data[iz * n + ix] = Island.height(-Island.HALF + float(ix), -Island.HALF + float(iz))
	hm.map_data = data
	cs.shape = hm
	sb.add_child(cs)
	add_child(sb)


## M14b rank 1: the seamless wave-noise tile the water shader fetches for foam, glints and
## depth dither. A 128x128 periodic value-noise (hash lattice wraps at the tile edge, so the
## bilinear fetch is continuous across tile seams) built once at load, RGBA so the shader gets
## four decorrelated fields from one fetch: r = two-octave swell, g = fine grain, b = a third
## grain for the dither, a = a broad smooth mask. The world's own deterministic _rng seeds it,
## so every boot gets the same tile.
func _make_wave_noise() -> ImageTexture:
	var n := 128
	var lattice := PackedFloat32Array()
	lattice.resize(n * n)
	for i in n * n:
		lattice[i] = _rng.randf()
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for j in n:
		for i in n:
			var ch: PackedFloat32Array = []
			for o in 3:
				var freq := 1 << (3 + o)   # lattice cells of 16, 8 and 4 texels
				var fx := float(i) / float(n) * float(freq)
				var fz := float(j) / float(n) * float(freq)
				var x0 := int(floor(fx))
				var z0 := int(floor(fz))
				var tx := fx - float(x0)
				var tz := fz - float(z0)
				# Smoothstep on the cell fractions: bilinear on the lattice, C0 continuous,
				# and the modulo lattice wraps, so the tile is seamless.
				tx = tx * tx * (3.0 - 2.0 * tx)
				tz = tz * tz * (3.0 - 2.0 * tz)
				var a00 := _wave_lattice(lattice, n, x0, z0)
				var a10 := _wave_lattice(lattice, n, x0 + 1, z0)
				var a01 := _wave_lattice(lattice, n, x0, z0 + 1)
				var a11 := _wave_lattice(lattice, n, x0 + 1, z0 + 1)
				ch.append(lerpf(lerpf(a00, a10, tx), lerpf(a01, a11, tx), tz))
			var r := ch[0] * 0.62 + ch[1] * 0.38
			var g := ch[1] * 0.35 + ch[2] * 0.65
			img.set_pixel(i, j, Color(r, g, ch[2], ch[0] * 0.5 + ch[1] * 0.5))
	# Mipmaps are not automatic for a runtime-created texture, and without them the fine
	# grain aliases into a shimmering lattice on the distant sea - the very artifact this
	# milestone removes.
	img.generate_mipmaps()
	print("WAVENOISE tile=%dx%d seamless=1 mipmaps=1" % [n, n])
	return ImageTexture.create_from_image(img)


func _wave_lattice(l: PackedFloat32Array, n: int, ix: int, iz: int) -> float:
	return l[(iz % n) * n + (ix % n)]


# ------------------------------------------------------------- M14b rank 2 ground cover

## A three-blade grass tuft: six triangles, blades at 120 degrees, each a base edge rising
## through a mid-point to a tip. GRAPHICS-1.0 rank 2 asks for tufts "in place of cones" at
## three to six triangles; the pyramid cones this replaces read as pins stuck in the lawn.
func _blade_tuft_mesh(h: float, w: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in 3:
		var a := float(b) * TAU / 3.0 + 0.35
		var ux := Vector3(cos(a), 0.0, sin(a))
		var px := ux.cross(Vector3.UP)
		var nrm := Vector3(cos(a), 0.85, sin(a)).normalized()
		var bl := ux * w * 0.15 - px * w * 0.5
		var br := ux * w * 0.15 + px * w * 0.5
		var mid := ux * w * 0.45 + Vector3.UP * h * 0.55
		var tip := ux * w * 0.8 + Vector3.UP * h
		for tri in [[bl, br, mid], [bl, mid, tip]]:
			for v in tri:
				st.set_normal(nrm)
				st.add_vertex(v)
	return st.commit()


## A low-poly lobed bush: three squashed octahedron lobes merged into one mesh, sitting with
## its lowest vertices below zero so the instance embeds in the ground instead of floating.
## The heather's bright faceted spheres and the hollow's cones both become this one mesh in
## muted colours; the lobes are what make it read as a shrub from a distance.
func _bush_mesh(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lobes := [
		[Vector3(0.0, r * 0.42, 0.0), r, 1.0],
		[Vector3(r * 0.72, r * 0.26, r * 0.22), r * 0.68, 0.9],
		[Vector3(-r * 0.55, r * 0.3, -r * 0.4), r * 0.6, 0.95],
	]
	for lob in lobes:
		var c: Vector3 = lob[0]
		var rr: float = lob[1]
		var squash: float = lob[2]
		var top := c + Vector3(0, rr * squash, 0)
		var bot := c - Vector3(0, rr * 0.45, 0)
		# Ring order counter-clockwise seen from OUTSIDE (above): +x, -z, -x, +z. The first
		# version walked +x, +z, -x, -z, which is clockwise, and every face of the lobe then
		# had its normal pointing inward: the bush rendered as dark angular shards, the same
		# debug-shape read the milestone exists to remove. The normal is now derived from each
		# emitted triangle's own winding, so winding and normal can never disagree again.
		var ring := [c + Vector3(rr, 0, 0), c + Vector3(0, 0, -rr),
				c - Vector3(rr, 0, 0), c + Vector3(0, 0, rr)]
		for i in 4:
			var p0: Vector3 = ring[i]
			var p1: Vector3 = ring[(i + 1) % 4]
			# Two explicit triangles, not an untyped literal array: GDScript cannot infer a
			# Vector3 from `tri[1] - tri[0]` when tri is an Array of Variant, so the cross
			# product is written against the named points the winding is defined by.
			var n_top := (p1 - p0).cross(top - p0).normalized()
			var n_bot := (bot - p0).cross(p1 - bot).normalized()
			for tri in [[p0, p1, top], [p0, bot, p1]]:
				var nn := n_top if tri[2] == top else n_bot
				for v in tri:
					st.set_normal(nn)
					st.add_vertex(v)
	return st.commit()


## The batched contact layer: one MultiMesh of soft radial shade discs drawn after the opaque
## pass with no depth write, so every rock, shrub and heather clump gets a soft ground-contact
## shade without costing the sun a second shadow pass (GRAPHICS-1.0 rank 2, "no shadow pass").
## A flat quad reads as a hard rectangle on pastel grass, so the falloff lives in a two-line
## unlit shader: one draw call for the whole island's worth of discs, and the disc is a circle
## that fades out before its edge.
const CONTACT_SHADER := "
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float shade = 0.18;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = (1.0 - smoothstep(0.15, 1.0, d)) * shade;
	if (a <= 0.004)
	{
		discard;
	}
	ALBEDO = vec3(0.08, 0.10, 0.09);
	ALPHA = a;
}
"

var _contact_spots: Array = []
# --nocontact A/Bs the whole batched contact layer away (early read: the layer is built at
# _ready time, before the post-build dev-switch block runs).
var _contact_off := false


func _build_contact_layer() -> void:
	if _contact_off:
		print("AB nocontact layer=0 (contact discs skipped; rocks and shrubs sit unshaded again)")
		return
	if _contact_spots.is_empty():
		push_warning("CONTACT layer built with zero spots - the collections upstream are broken")
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	# QuadMesh ships horizontal (the XZ plane), which is exactly the flat ground disc needed.
	var sh := Shader.new()
	sh.code = CONTACT_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = 2.0
	# One layer over every collected spot, so the whole contact pass is one draw call.
	# 1.5x the instance scale reads as a contact shade hugging the object; anything wider
	# reads as a puddle.
	var all: Array = []
	for sp in _contact_spots:
		all.append({pos = (sp as Dictionary).pos, s = (sp as Dictionary).s * 1.5,
				yaw = (sp as Dictionary).yaw})
	var mmi := _multi_mesh(quad, m, all, 0.05, false, false)
	if mmi != null:
		mmi.name = "contact_shade"
	print("CONTACT discs=%d draws=1 layer=1" % all.size())


func _contact_add(spots: Array, grow: float = 1.0) -> void:
	for sp in spots:
		var d: Dictionary = sp
		_contact_spots.append({pos = d.pos, s = float(d.s) * grow, yaw = float(d.yaw)})


## One-byte-per-texel height map so the water shader can shade real depth.
func _make_height_texture() -> ImageTexture:
	var n := 256
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	for j in n:
		for i in n:
			var x := -Island.HALF + (float(i) + 0.5) / float(n) * Island.SIZE
			var z := -Island.HALF + (float(j) + 0.5) / float(n) * Island.SIZE
			var b := int(clampf((Island.height(x, z) + 8.0) / 40.0, 0.0, 1.0) * 255.0)
			img.set_pixel(i, j, Color8(b, b, b, 255))
	return ImageTexture.create_from_image(img)


func _build_water() -> void:
	# Far sea first: opaque, reaches the horizon, costs one mix per pixel.
	var fp := PlaneMesh.new()
	fp.size = Vector2(9000, 9000)
	fp.subdivide_width = 4
	fp.subdivide_depth = 4
	var fsh := Shader.new()
	fsh.code = WATER_FAR_SHADER
	water_far_mat = ShaderMaterial.new()
	water_far_mat.shader = fsh
	var fmi := MeshInstance3D.new()
	fmi.mesh = fp
	fmi.material_override = water_far_mat
	fmi.position.y = -5.5
	add_child(fmi)

	var pm := PlaneMesh.new()
	pm.size = Vector2(2400, 2400)
	pm.subdivide_width = 64
	pm.subdivide_depth = 64
	var sh := Shader.new()
	sh.code = WATER_SHADER
	water_mat = ShaderMaterial.new()
	water_mat.shader = sh
	water_mat.set_shader_parameter("hmap", _make_height_texture())
	water_mat.set_shader_parameter("wave_noise", _make_wave_noise())
	water_mat.set_shader_parameter("old_k", 1.0 if _old_foam else 0.0)
	if _old_foam:
		# Self-verifying readout, same rule as --noseamerge: the print reports the value the
		# shader material actually holds, not the flag the switch parsed.
		print("AB oldfoam old_k=%s (pre-M14b world-cell hashes restored)"
				% str(water_mat.get_shader_parameter("old_k")))
	water_node = MeshInstance3D.new()
	water_node.mesh = pm
	water_node.material_override = water_mat
	# Frame budget, Phase 1, cut 2 (see the terrain above): a flat plane has no silhouette worth
	# drawing into four shadow cascades, and it still receives the shade of the dock, the jetty posts
	# and the willows over it.
	water_node.cast_shadow = MeshInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_node)


# ---------------------------------------------------------------- content

func _near_anchor(x: float, z: float, d: float) -> bool:
	for id in anchors:
		var a: Vector3 = anchors[id]
		if Vector2(x - a.x, z - a.z).length() < d:
			return true
	return Vector2(x - 88.0, z - 74.0).length() < 16.0   # spawn clearing


func _build_content() -> void:
	for e in Island.DISCOVERABLES:
		var p := Island.snap_to_land(float(e.x), float(e.z), 1.6, 24.0)
		if is_inf(p.x):
			p = Vector3(80.0, Island.height(80.0, 80.0), 80.0)
		if String(e.get("needs", "")) == "swim":
			# A swimming find is left where it is, at the surface, because the whole point is that
			# the only way to it is in the water. Snapping it to the nearest shore would hand the
			# player a reef standing on dry land.
			p = Vector3(float(e.x), -0.25, float(e.z))
		anchors[e.id] = p
		if e.cat == "Creatures":
			continue
		var marker := Node3D.new()
		marker.position = p
		marker.set_meta("y0", p.y)
		marker.set_meta("ph", _rng.randf() * TAU)
		# Hierarchy, not a checklist. Every one of the 125 finds used to carry the same crystal
		# on the same 5 m pillar, so from any high ground the island showed a fence of identical
		# pings and nothing was more worth walking to than anything else. Two changes: a Place is
		# allowed to be a bigger object than a curiosity, and the pillar - the part that reads at
		# 200 m - now only stands within SHAFT_NEAR of you, where it can honestly mean "this one,
		# here". The crystal keeps glinting out there, so the far shore is not blank.
		var big := 0.84   # `cs` is taken below by the CollisionShape3D, as everywhere in this loop
		match String(e.cat):
			"Places":
				big = 1.24
			"Views":
				big = 1.05
		# Size alone does not survive 120 m of island; colour does, and it is free. So the find
		# markers are now a three-colour language that matches how the atlas already groups them:
		# amber = a place, something with a story and a person in it; gold = a view, a reason to
		# climb; pale sage = a curiosity, small and everywhere. A player who has found two of them
		# can read the far shore without a single popup, which is the whole discovery ask. Pastel
		# values only, per the art direction's no-neon rule.
		var glow := Color(1.0, 0.70, 0.34)
		match String(e.cat):
			"Views":
				glow = Color(1.0, 0.92, 0.58)
			"Curios":
				glow = Color(0.74, 0.98, 0.82)
		var crystal_basis := Basis(Vector3.UP, 0.78) * Basis(Vector3.RIGHT, 0.62)
		# M14c rank 3: the crystal's light now lives in a glowing cairn, not a floating
		# translucent pillar. GRAPHICS-1.0 names the beacon cylinders as props that float;
		# three stacked stone slabs (one merged ArrayMesh, still one draw, still the same
		# distance-gated shafts[] node and the same transparent warm family) stand on the
		# ground and the crystal nests in the cap stone instead of hovering at 0.78 m.
		var cairn_st := SurfaceTool.new()
		cairn_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ci in 3:
			var cw := (0.52 - float(ci) * 0.1) * big
			var ch := (0.34 - float(ci) * 0.04) * big
			var cy := (0.20 + float(ci) * 0.40) * big
			# append_from carries the box's own correct winding, and its third argument
			# places the slab (probed: 4.7.2's SurfaceTool has no set_global_transform):
			# the three stones merge into the one surface without hand indices.
			cairn_st.append_from(Art.box(1.0, 1.0, 1.0), false, Transform3D(
				Basis(Vector3.UP, float(ci) * 1.1).scaled(Vector3(cw, ch, cw)),
				Vector3(0.06 * float(ci - 1), cy, 0.04 * float(1 - ci))))
		var cairn := cairn_st.commit()
		cairn.custom_aabb = AABB(Vector3(-0.62, 0.0, -0.62) * big, Vector3(1.32, 1.3, 1.32) * big)
		var shaft := Art.mesh_node(cairn,
			Art.mat(Color(1.0, 0.97, 0.75), 0.9, glow, 0.16),
			Transform3D(Basis.IDENTITY, Vector3.ZERO), marker, false)
		shaft.visible = false   # the distance gate in _process decides; boot must not flash 125 pillars
		shafts[String(e.id)] = shaft
		marker.set_meta("shaft", shaft)
		Art.mesh_node(Art.box(0.44 * big, 0.44 * big, 0.44 * big),
			Art.mat(Color(1.0, 0.95, 0.65), 2.4, glow),
			Transform3D(crystal_basis, Vector3(0, 0.62 * big, 0)), marker)
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = clampf(float(e.r), 2.6, 48.0)
		cs.shape = sh
		cs.position = Vector3(0, 1.0, 0)
		area.add_child(cs)
		area.body_entered.connect(_on_content_body.bind(e.id))
		marker.add_child(area)
		add_child(marker)
		crystals[e.id] = marker
		spinners.append(marker)


func _on_content_body(body: Node3D, id: String) -> void:
	if body != player:
		return
	# Some finds only exist for a player who can reach or read them: a reef under the lake, a
	# painted ceiling in a cave. The requirement is checked before anything is recorded, and the
	# reason is said out loud, so the player learns what they are missing instead of being gated in
	# silence. mark_found() and grant() stay the only places progress is written.
	var need := String(Island.entry_by_id(id).get("needs", ""))
	if need != "" and not _ability_ready(need):
		_hint_need(need)
		return
	if not SaveService.mark_found(id):
		return
	# The one line that proves a discovery happened when nobody is watching the screen, in the
	# same shape as "NPC met". The capture harness gates on it; on a build without it the harness
	# falls back to the PERF found= counter rising, so the before/after pair stays comparable.
	print("FOUND %s total=%d/%d" % [id, SaveService.found_count(), SaveService.total_count()])
	_onboard_found(id)
	_vibrate("discover", 30)
	player.grant(id)
	if GEAR_IDS.has(id) or String(id).begins_with("stamina_"):
		SaveService.grant_ability(id)
	if id == "peak_observatory":
		_ending()
	if crystals.has(id):
		_collect_beat(crystals[id])
	Atlas.stamp_landmark(anchors[id].x, anchors[id].z, Color(0.85, 0.32, 0.2, 1.0))
	_register_landmark(id)
	ui.hide_hint()
	for e in Island.DISCOVERABLES:
		if e.id == id:
			var soft := String(e.get("soft", ""))
			ui.show_toast(tr("ui.toast.found") % [tr(String(e.name)) + ("\n" + tr(soft) if soft != "" else "")])
	if chime_player != null:
		chime_player.play()
		# M8 captions: the chime is the meaningful "a find is recorded" cue. The caption
		# rides the actual sound, so it never names a cue that did not play.
		ui.show_caption("chime")
		ui.set_counter(SaveService.found_count(), SaveService.total_count())
	_check_done()


func _collect_beat(m: Node3D) -> void:
	## A find answers when you reach it: the crystal lifts, opens, and is gone inside two thirds
	## of a second, and its pillar goes out at once. Before this the marker simply switched off on
	## the frame you entered, which is the least rewarding thing an object can do. No popup, no new
	## UI: the reaction is in the world, next to the chime and the stamp on the atlas.
	if m == null:
		return
	if m.has_meta("shaft"):
		(m.get_meta("shaft") as Node3D).visible = false
	_collects.append({"n": m, "t": 0.0})


## The map's tables, in content order: the id is a table when it is the forgotten survey
## stake in the isle or one of the region survey posts. A table is a door only after it has
## been found - undiscovered, it is to the atlas exactly what it is to a first visitor:
## nothing at all.
func _is_table(id: String) -> bool:
	return _table_ids.has(id)


func table_ids() -> PackedStringArray:
	return _table_ids


func _register_landmark(id: String) -> void:
	var e := Island.entry_by_id(id)
	if e.is_empty():
		return
	var a: Vector3 = anchors.get(id, Vector3.INF)
	if is_inf(a.x):
		return
	Atlas.register_landmark(String(e.id), a.x, a.z, String(e.name),
		String(e.get("region", "isle")))


## Which found table, if any, stands under the player's feet. "" means the atlas has no
## business offering travel, whatever it has found.
func near_table() -> String:
	if player == null:
		return ""
	var p: Vector3 = player.global_position
	for id in _table_ids:
		if not SaveService.is_found(id):
			continue
		var a: Vector3 = anchors.get(id, Vector3.INF)
		if is_inf(a.x):
			continue
		if Vector2(p.x - a.x, p.z - a.z).length() <= TABLE_NEAR:
			return id
	return ""


## Fast travel, in the atlas's voice: the table underfoot and a found table elsewhere agree
## that the chart will do the walking. The arrival is snapped to real ground with the same
## helper every content anchor uses, so the player never lands in water or in a cliff, and
## the position is saved - a relaunch wakes them where the chart left them.
func fast_travel(to_id: String) -> bool:
	var from_id := near_table()
	if from_id == "" or from_id == to_id or not _is_table(to_id) or not SaveService.is_found(to_id):
		print("TRAVEL refuse from=%s to=%s" % [from_id, to_id])
		return false
	var a: Vector3 = anchors.get(to_id, Vector3.INF)
	var tp := Island.snap_to_land(a.x, a.z, 1.6, 24.0)
	if is_inf(tp.x):
		print("TRAVEL refuse noland from=%s to=%s" % [from_id, to_id])
		return false
	player.global_position = tp + Vector3(0.0, 0.4, 0.0)
	player.velocity = Vector3.ZERO
	var e := Island.entry_by_id(to_id)
	print("TRAVEL from=%s to=%s" % [from_id, to_id])
	print("ATPOS player=%s" % str(player.global_position))
	ui.show_toast(tr("ui.toast.travel") % [tr(String(e.name))])
	# The road to the table is counted as walked, but only the small circle around the
	# arrival - the path between the two still belongs to whoever walks it.
	Atlas.reveal_world(tp.x, tp.z, 14.0)
	SaveService.request_save(0.5)
	return true


func _pick_travel_from() -> String:
	for id in _table_ids:
		if id == _dev_travel_dest:
			continue
		if SaveService.is_found(id):
			return id
	return ""


func _dev_find_id(id: String) -> void:
	## Dev only. Records a find exactly the way walking up to it does; the only difference
	## is that it never asked the player to be there.
	if SaveService.is_found(id) or Island.entry_by_id(id).is_empty():
		return
	SaveService.mark_found(id)
	# The same funnel line a walk-up records: this path "never asked the player to
	# be there", but the island really gained the find, so the funnel sees it too.
	_onboard_found(id)
	player.grant(id)
	if GEAR_IDS.has(id) or id.begins_with("stamina_"):
		SaveService.grant_ability(id)
	if crystals.has(id):
		crystals[id].visible = false
	var a: Vector3 = anchors.get(id, Vector3.INF)
	if not is_inf(a.x):
		Atlas.stamp_landmark(a.x, a.z, Color(0.85, 0.32, 0.2, 1.0))
	_register_landmark(id)
	ui.set_counter(SaveService.found_count(), SaveService.total_count())
	print("DEVFOUND " + id)


func _dev_atlas_run(delta: float) -> void:
	## Dev only, headless for the atlas's touch model: open the panel, pinch-zoom, drag-pan,
	## tap a stamped mark, and print ATLASACT with the real numbers so a gate can read them
	## the same way it reads every other line in this file. Every step below calls the very
	## function a finger would invoke, not a substitute.
	if _dev_atlas_t > 0.0:
		_dev_atlas_t -= delta
		return
	_dev_atlas_f += 1
	match _dev_atlas_phase:
		0:
			ui.open_atlas()
			_dev_atlas_phase = 1
		1:
			if _dev_atlas_f % 2 == 0:
				# A pinch centred off the middle, so the zoom anchoring has to do real work.
				ui.map_zoom_at(1.22, Vector2(340.0, 240.0))
			if _dev_atlas_f >= 8:
				_dev_atlas_phase = 2
		2:
			if _dev_atlas_f % 3 == 0:
				ui.map_pan_by(Vector2(30.0, -16.0))
			if _dev_atlas_f >= 16:
				_dev_atlas_phase = 3
		3:
			var a: Vector3 = anchors.get("survey", Vector3.INF)
			if not is_inf(a.x):
				ui.map_tap(ui.map_screen_of_world(a.x, a.z))
			_dev_atlas_phase = 4
		4:
			var p: Vector2 = ui.map_pan_now()
			print("ATLASACT zoom=%.3f pan=%.0f,%.0f inspect=%s" % [
				ui.map_zoom_now() - 1.0, p.x, p.y, ui.map_inspect_name()])
			if ui.map_inspect_name() == "":
				print("ATLASACTFAIL inspect=none land=%d" % Atlas.landmark_count())
				_dev_atlas = false
				return
			ui.close_atlas()
			_dev_atlas = false


## The ending: the observatory, the aurora, and then nothing at all happens to you, which is the
## point. The island does not end when the summit is reached; the atlas still has ground on it, the
## residents still have their stories, and the aurora comes back on clear nights because you earned
## it, not because a flag said the game was over.
func _ending() -> void:
	if SaveService.set_flag("ending_seen"):
		print("ENDING seen=1 survey=%d%% lantern=%d hour=%s" % [
			int(_survey_min() * 100.0), int(player.has_lantern), str(_hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS))])
		ui.show_toast(tr("ui.toast.aurora_1"))
		ui.show_toast(tr("ui.toast.aurora_2"))
	_aurora_target = 1.0
	_aurora_shot = 3.0
	# Stage the view once, from the North Bench - the one spot on the plateau that was built
	# facing this sky. The player keeps free control the moment it is over, because the island
	# does not end here; but "the aurora appeared" has to mean it was SEEN, and standing inside
	# the observatory's own dome it is not. A dev run far from the peak is left alone.
	var o: Vector3 = anchors.get("peak_observatory", Vector3.INF)
	if is_finite(o.x) and player.global_position.distance_to(o) < 45.0:
		var b: Vector3 = anchors.get("peak_north_bench", Vector3.INF)
		if is_finite(b.x):
			var tp := Island.snap_to_land(b.x, b.z, 1.6, 30.0)
			if not is_inf(tp.x):
				player.global_position = tp + Vector3(0, 0.4, 0)
		var az := deg_to_rad(180.0)
		var el := deg_to_rad(32.0)
		_ending_view_t = 6.0
		_ending_dir = Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az))
	SaveService.request_save(0.5)
	progression_report()


func _survey_min() -> float:
	var low := 1.0
	for r in Island.REGIONS:
		low = minf(low, Atlas.region_pct(String(r.id)))
	return low


func _check_done() -> void:
	if _done or SaveService.found_count() < SaveService.total_count():
		return
	_done = true
	beam.light_energy = 6.0
	ui.show_completion()
	ui.show_toast(tr("ui.toast.atlas_done"))


# ---------------------------------------------------------------- structures

func _build_structures() -> void:
	_build_lighthouse(anchors.lighthouse)
	_build_hut(anchors.hut)
	_build_windmill(anchors.windmill)
	_build_stones(anchors.stones)
	_build_moor()
	_build_hollow()
	_build_lake()
	_build_peak()
	region_boot_report()
	_build_dock(anchors.dock)
	_build_wreck(anchors.wreck)
	_build_harbour_lamp()
	# M12b: the warmth props and the gull need the structures (anchors, the hut), and
	# they must exist before the first frame and before _restore_letters runs in _ready.
	_build_warmth()
	_build_gull()


func _build_lighthouse(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	# M14c rank 3: the featureless cream tube became a tapered stone tower with its
	# courses readable, a plinth, and a real lantern gallery. Same anchors and same
	# lamp/beam nodes - only the silhouette grows stonework, so the discovery radius and
	# the moor walk lines are byte-identical.
	Art.ao_node(Art.cyl(4.4, 5.2, 2.4, 12), Color(0.50, 0.48, 0.46),
		Art.xform(Vector3(0, 1.0, 0)), n, 0.0, 1.7)
	Art.ao_node(Art.cyl(2.2, 2.9, 15.0, 12), Color(0.93, 0.92, 0.88),
		Art.xform(Vector3(0, 9.6, 0)), n, 0.0, 8.5, true, 0.72)
	# Two course bands at the heights where the tower narrows visibly: a ring of stone
	# around the taper says "built, not poured", at two cylinders' cost.
	for band_h in [6.2, 12.0]:
		var rb: float = 2.9 - (float(band_h) - 2.1) / 15.0 * 0.7
		Art.mesh_node(Art.cyl(rb + 0.12, rb + 0.14, 0.5, 12), Art.mat(Color(0.72, 0.70, 0.65)),
			Art.xform(Vector3(0, band_h, 0)), n)
	Art.mesh_node(Art.cyl(2.5, 2.5, 1.6, 12), Art.mat(Color(0.72, 0.25, 0.20)), Art.xform(Vector3(0, 12.4, 0)), n)
	Art.mesh_node(Art.cyl(3.2, 3.2, 0.4, 12), Art.mat(Color(0.35, 0.32, 0.30)), Art.xform(Vector3(0, 17.3, 0)), n)
	# The gallery: six balusters and a handrail round the lantern, so the deck reads as
	# somewhere a keeper stands rather than a painted shelf.
	for i in 6:
		var a := float(i) / 6.0 * TAU
		Art.mesh_node(Art.cyl(0.09, 0.09, 1.0, 5), Art.mat(Color(0.35, 0.32, 0.30)),
			Art.xform(Vector3(cos(a) * 2.75, 18.05, sin(a) * 2.75)), n)
	Art.mesh_node(Art.cyl(2.9, 2.9, 0.12, 12), Art.mat(Color(0.30, 0.28, 0.26)),
		Art.xform(Vector3(0, 18.58, 0)), n)
	Art.mesh_node(Art.box(2.8, 2.4, 2.8), Art.mat(Color(1.0, 0.9, 0.6), 1.5, Color(1.0, 0.85, 0.5)), Art.xform(Vector3(0, 18.7, 0)), n)
	Art.mesh_node(Art.cone(2.5, 1.8, 8), Art.mat(Color(0.55, 0.25, 0.18)), Art.xform(Vector3(0, 20.8, 0)), n)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 18.7, 0)
	lamp.omni_range = 36.0
	lamp.light_color = Color(1.0, 0.85, 0.55)
	n.add_child(lamp)
	lamps.append(lamp)
	beam_pivot = Node3D.new()
	beam_pivot.position = Vector3(0, 18.7, 0)
	n.add_child(beam_pivot)
	beam = SpotLight3D.new()
	beam.rotation_degrees.x = -6.0
	beam.spot_range = 110.0
	beam.spot_angle = 10.0
	beam.light_energy = 0.0
	beam.light_color = Color(1.0, 0.9, 0.6)
	beam.shadow_enabled = false
	beam_pivot.add_child(beam)


func _build_hut(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotate_y(0.6)
	add_child(n)
	hut_node = n   # M12b: the door beside this wall is where letters arrive
	# The keepsake shelf: what the island gave back to you, on a board by the hut wall, in sight
	# every time you walk home. Built empty and filled from the save, so it never lies about what
	# you have done.
	hut_shelf = Node3D.new()
	hut_shelf.name = "KeepsakeShelf"
	hut_shelf.position = Vector3(1.5, 1.15, 2.66)
	n.add_child(hut_shelf)
	Art.mesh_node(Art.box(2.4, 0.09, 0.44), Art.mat(Color(0.52, 0.36, 0.22)),
		Art.xform(Vector3(0.0, -0.07, 0.0)), hut_shelf)
	Art.mesh_node(Art.box(6.0, 3.0, 4.6), Art.mat(Color(0.62, 0.46, 0.30)), Art.xform(Vector3(0, 1.5, 0)), n)
	Art.mesh_node(Art.box(4.6, 0.22, 3.4), Art.mat(Color(0.48, 0.30, 0.20)),
		Transform3D(Basis(Vector3.UP, 1.5708) * Basis(Vector3.RIGHT, 0.62), Vector3(-1.35, 3.6, 0)), n)
	Art.mesh_node(Art.box(4.6, 0.22, 3.4), Art.mat(Color(0.48, 0.30, 0.20)),
		Transform3D(Basis(Vector3.UP, 1.5708) * Basis(Vector3.RIGHT, -0.62), Vector3(1.35, 3.6, 0)), n)
	Art.mesh_node(Art.box(1.2, 2.2, 0.16), Art.mat(Color(0.35, 0.22, 0.14)), Art.xform(Vector3(0, 1.1, 2.38)), n)
	Art.mesh_node(Art.box(1.0, 0.9, 0.16), Art.mat(Color(1.0, 0.85, 0.5), 1.4, Color(1.0, 0.8, 0.45)), Art.xform(Vector3(1.8, 1.8, 2.38)), n)
	Art.mesh_node(Art.box(0.7, 1.6, 0.7), Art.mat(Color(0.5, 0.47, 0.45)), Art.xform(Vector3(-1.9, 4.0, -1.0)), n)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.0, 0)
	lamp.omni_range = 10.0
	lamp.light_color = Color(1.0, 0.75, 0.45)
	n.add_child(lamp)
	lamps.append(lamp)


func _build_windmill(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	Art.mesh_node(Art.cyl(1.3, 2.0, 9.0, 10), Art.mat(Color(0.85, 0.80, 0.72)), Art.xform(Vector3(0, 4.5, 0)), n)
	Art.mesh_node(Art.cone(1.7, 1.6, 10), Art.mat(Color(0.55, 0.25, 0.18)), Art.xform(Vector3(0, 9.8, 0)), n)
	blades = Node3D.new()
	blades.position = Vector3(0, 7.4, 2.1)
	n.add_child(blades)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = float(i) * PI / 2.0
		blades.add_child(arm)
		Art.mesh_node(Art.box(0.5, 5.2, 0.16), Art.mat(Color(0.9, 0.87, 0.8)),
			Transform3D(Basis.IDENTITY, Vector3(0, 2.9, 0)), arm)


func _build_stones(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	for i in 5:
		var a := float(i) * TAU / 5.0
		Art.mesh_node(Art.box(1.3, 3.8, 1.3), Art.mat(Color(0.55, 0.53, 0.52)),
			Art.xform(Vector3(cos(a) * 5.0, 1.7, sin(a) * 5.0), a, 1.0, Vector3(0.1 * sin(a), 0.0, 0.1 * cos(a))), n)


func _build_dock(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var dir := Vector3(at.x, 0.0, at.z).normalized()
	n.look_at(at + dir * 10.0, Vector3.UP)
	# M9: the planks were a painting. The walkway had no collision at all, so a player
	# who stepped toward the moored boat walked straight through the wood and kept going
	# underwater - and a wood footstep could never be honest, because nothing raised a
	# foot above the sea. One solid box flush with the visual top (local y 1.15). This
	# engine has no one-way flag in 3D (probed: CollisionShape3D exposes only shape/
	# disabled/debug_*), so the box is plain solid: its underside sits ~0.95 m above the
	# sea, which keeps the swim route under the dock open, and the selftest drops onto
	# the top face from above. Top of the plank is world y = at.y + 1.15, which the
	# wood rule in _surface_kind and the selftest teleport both read.
	var walk := StaticBody3D.new()
	walk.collision_layer = 3        # terrain's layer; the player mask already sees it
	walk.collision_mask = 0
	walk.add_to_group("dock_deck")
	var wcol := CollisionShape3D.new()
	var wb := BoxShape3D.new()
	wb.size = Vector3(2.2, 0.2, 19.6)
	wcol.shape = wb
	wcol.position = Vector3(0, 1.05, -10.0)
	walk.add_child(wcol)
	n.add_child(walk)
	# M14c rank 3: the deck got planked. The one big box under the planks is the dark
	# substructure; eight cross-boards carry the visible top face, set so their surface
	# stays a hair BELOW the collision top (1.145 vs 1.15). A coplanar pair z-fights on
	# the Mali and the walk surface proven by M9 must not move, so the deck's collision
	# box, the ramp and the pilings below stay byte-identical while the wood reads as
	# boards. The lighter keylines run along both gunwales.
	Art.mesh_node(Art.box(2.4, 0.28, 20.0), Art.mat(Color(0.45, 0.33, 0.22)),
		Art.xform(Vector3(0, 0.96, -10.0)), n)
	for i in 8:
		Art.mesh_node(Art.box(2.24, 0.06, 1.95), Art.mat(Color(0.60, 0.45, 0.30)),
			Art.xform(Vector3(0, 1.125, -1.2 - float(i) * 2.3)), n, false)
	for sx in [-1.16, 1.16]:
		Art.mesh_node(Art.box(0.12, 0.06, 19.8), Art.mat(Color(0.66, 0.50, 0.34)),
			Art.xform(Vector3(sx, 1.14, -10.0)), n, false)
	# M9, second leg of the same truth: a plank you cannot board is still a painting.
	# The walkway top is 1.15 m over the shore, and the deep rule turns the sea off its
	# front end into a wall, so the only honest way onto the wood is a ramp. One sloped
	# box on the LAND side (local +Z). The first cut ended 0.25 m above the sand and a
	# headless walk proved what a capsule does with that lip: it slides off the edge,
	# under the walkway, and into the sea (the harness woodprobe line). So this version
	# is flush at BOTH ends: the land tip buried 0.07 into the beach (world 2.26 against
	# sand 2.33), the sea tip ending exactly at the plank top (local 1.154 vs 1.15), an
	# 8.9 degree slope the walk climbs without a single step. Same group as the walkway,
	# so the player's deep-water rule reads "you are standing on the dock" all the way
	# up. The visual box keeps the ramp from being an invisible slide.
	var ramp := StaticBody3D.new()
	ramp.collision_layer = 3
	ramp.collision_mask = 0
	ramp.add_to_group("dock_deck")
	var rcol := CollisionShape3D.new()
	var rb := BoxShape3D.new()
	rb.size = Vector3(2.2, 0.25, 4.8)
	rcol.shape = rb
	rcol.position = Vector3(0, 0.706, 2.25)
	rcol.rotation.x = 0.1366
	ramp.add_child(rcol)
	n.add_child(ramp)
	Art.mesh_node(Art.box(2.2, 0.25, 4.8), Art.mat(Color(0.60, 0.45, 0.30)),
		Transform3D(Basis(Vector3(1, 0, 0), 0.1366), Vector3(0, 0.706, 2.25)), n)
	for i in 5:
		Art.mesh_node(Art.box(0.3, 2.2, 0.3), Art.mat(Color(0.45, 0.34, 0.24)),
			Art.xform(Vector3(0.9 if i % 2 == 0 else -0.9, -0.1, -2.0 - float(i) * 4.0)), n)
	# The moored boat sat at local y 0.5, which is 0.5 m above the DOCK's ground - so in world space
	# it hung about two metres above the sea, and a frame review of the dusk harbour described it
	# accurately as "a red box that appears to float". It is a boat: it belongs on the water, so its
	# height is taken from the sea level and not from the shore the dock is standing on.
	# The mast alone also read as a stick; a hull with a sprit sail is the smallest shape that says
	# "boat" against open water, and the harbour's far silhouette needed one.
	# M14c rank 3: the box hull became a curved one - a tapered, keeled prism from three
	# stacked planks (wide amidships, narrow at the waterline) plus raised bow and stern
	# caps, all inside the same ~1.7 x 0.8 x 4.2 envelope the old box filled. The old white
	# rectangle sail is a cream triangle on a short sprit, so the rig reads as furled canvas.
	var boat := Node3D.new()
	boat.position = Vector3(2.4, -at.y + 0.42, -11.0)
	boat.rotate_y(0.4)
	boat.rotate_z(0.035)   # riding at anchor, not parked on a showroom floor
	n.add_child(boat)
	var hull := Art.mat(Color(0.75, 0.35, 0.25))
	var hull_dark := Art.mat(Color(0.58, 0.27, 0.20))
	Art.mesh_node(Art.box(0.55, 0.34, 3.9), hull_dark, Transform3D(Basis.IDENTITY, Vector3(0, -0.28, 0)), boat)
	Art.mesh_node(Art.box(1.7, 0.44, 4.2), hull, Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), boat)
	Art.mesh_node(Art.box(1.35, 0.26, 3.4), hull, Transform3D(Basis.IDENTITY, Vector3(0, 0.36, 0)), boat)
	for sz in [-1.9, 1.9]:
		# bow and stern caps, lifted on the sheer so the profile curves at both ends
		Art.mesh_node(Art.box(0.9, 0.5, 0.6), hull,
			Transform3D(Basis(Vector3.UP, 0.0), Vector3(0, 0.26 if sz < 0.0 else 0.3, sz)), boat)
	Art.mesh_node(Art.cyl(0.07, 0.09, 2.6, 6), Art.mat(Color(0.85, 0.82, 0.75)), Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), boat)
	# A small cream sail on that mast: furled against the mast as a wedge, not a loose
	# rectangle standing where a sail should be. Cream (pillar 1) at the same value as
	# the mast, so the two read as one rig.
	Art.mesh_node(Art.cone(0.22, 1.35, 5), Art.mat(Color(0.93, 0.88, 0.76)),
		Transform3D(Basis(Vector3(1, 0, 0), 0.24), Vector3(0.16, 1.55, 0.18)), boat)


## Maren's lamp. She has kept the harbour lamp lit every evening since before the player woke,
## and the harbour had no lamp: the writing had a landmark and the scene did not. A post, a
## globe and one small warm light on the path down to the dock, so at dusk the warmest thing in
## the first frame is also the place a person is standing. Kit primitives, one shadowless
## OmniLight on the existing day/night lamp modulation - no new system, no new verb.
func _build_harbour_lamp() -> void:
	var at := Island.snap_to_land(HARBOUR_LAMP.x, HARBOUR_LAMP.y, 1.2, 10.0)
	if is_inf(at.x):
		push_warning("harbour lamp has no ground at %s; skipped" % str(HARBOUR_LAMP))
		return
	var n := Node3D.new()
	n.position = at
	add_child(n)
	Art.mesh_node(Art.cyl(0.09, 0.13, 3.4, 6), Art.mat(Color(0.32, 0.26, 0.20)),
		Art.xform(Vector3(0, 1.7, 0)), n)
	Art.mesh_node(Art.box(0.52, 0.52, 0.52), Art.mat(Color(1.0, 0.84, 0.52), 1.6, Color(1.0, 0.74, 0.36)),
		Art.xform(Vector3(0, 3.6, 0)), n)
	Art.mesh_node(Art.cone(0.44, 0.36, 6), Art.mat(Color(0.36, 0.24, 0.17)),
		Art.xform(Vector3(0, 4.02, 0)), n)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 3.5, 0)
	lamp.omni_range = 11.0
	lamp.omni_attenuation = 1.3
	lamp.light_color = Color(1.0, 0.74, 0.42)
	lamp.shadow_enabled = false
	n.add_child(lamp)
	lamps.append(lamp)
	print("HARBOURLAMP at=%s" % str(at))


func _build_wreck(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotate_y(2.1)
	add_child(n)
	Art.mesh_node(Art.box(3.0, 2.6, 8.5), Art.mat(Color(0.47, 0.36, 0.27)),
		Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(0, 0.5, 0)), n)
	Art.mesh_node(Art.cyl(0.12, 0.15, 4.2, 6), Art.mat(Color(0.55, 0.45, 0.35)),
		Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 2.6, 1.4)), n)


# ---------------------------------------------------------------- props

func _scatter_spots(count: int, hmin: float, hmax: float, smax: float, keep: float) -> Array:
	var spots: Array = []
	var tries := 0
	while spots.size() < count and tries < count * 60:
		tries += 1
		var x := _rng.randf_range(-150.0, 150.0)
		var z := _rng.randf_range(-150.0, 150.0)
		var h := Island.height(x, z)
		if h < hmin or h > hmax:
			continue
		if Island.slope(x, z) > smax:
			continue
		if keep > 0.0 and _near_anchor(x, z, keep):
			continue
		spots.append({pos = Vector3(x, h, z), s = _rng.randf_range(0.75, 1.5), yaw = _rng.randf() * TAU})
	return spots


func _foliage_mat(col: Color, amp: float, emis: float = 0.04, jitg: float = 0.0) -> ShaderMaterial:
	var key := "%s|%.2f|%.2f|%.2f" % [col.to_html(true), amp, emis, jitg]
	if _foliage_cache.has(key):
		return _foliage_cache[key]
	var sh := Shader.new()
	sh.code = FOLIAGE_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("leaf", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter("amp", amp)
	m.set_shader_parameter("emis", emis)
	m.set_shader_parameter("jit_g", jitg)
	_foliage_cache[key] = m
	return m


func _multi_mesh(mesh: Mesh, mat: Material, spots: Array, y_add: float, shadows: bool,
		sway: bool = false, colors: PackedColorArray = PackedColorArray(),
		custom: PackedColorArray = PackedColorArray(), off: Vector3 = Vector3.ZERO) -> MultiMeshInstance3D:
	if spots.is_empty():
		return null
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	if sway or custom.size() == spots.size():
		mm.use_custom_data = true     # per-instance data, read as INSTANCE_CUSTOM
	if colors.size() == spots.size():
		mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var d: Dictionary = spots[i]
		var b := Basis(Vector3.UP, float(d.yaw)).scaled(Vector3(d.s, d.s, d.s))
		# off is a local (rot-then-scale with the instance) offset, so stepped canopy
		# blobs keep their position relative to the tree as it rotates and grows.
		mm.set_instance_transform(i, Transform3D(b, Vector3(d.pos) + b * off + Vector3(0, y_add * float(d.s), 0)))
		if sway:
			var ph := fposmod(float(d.pos.x) * 0.137 + float(d.pos.z) * 0.211, 1.0)
			# M14b rank 2: the green channel carries a deterministic per-instance value break
			# for layers that opt in through the shader's jit_g uniform. Layers that never read
			# it (every pre-M14b canopy) are untouched by what lands in g.
			var jit := fposmod(float(d.pos.x) * 0.419 - float(d.pos.z) * 0.311, 1.0)
			mm.set_instance_custom_data(i, Color(ph, jit, 0.0, 1.0))
		if custom.size() == spots.size():
			mm.set_instance_custom_data(i, custom[i])
		if colors.size() == spots.size():
			mm.set_instance_color(i, colors[i])
	# DEV census for the frame budget (POLISH-BRIEF Phase 1). Godot culls a MultiMesh as ONE item,
	# so a layer's cost is whatever it holds whenever it is on screen at all, and a layer with
	# cast_shadow on is drawn a second time by the sun. Triangles per instance are NOT printed:
	# 4.7 removed PrimitiveMesh.create_surface() and the surface_get_array_len() pair answers zero
	# for primitive meshes, so a runtime count is not readable here - an earlier version of this
	# line printed tris=0 for all 28 layers and taught nothing. The tris-weighted numbers come from
	# the measured A/B instead (shadowoff: 329,582 -> 117,308 in-frame, draw 258 -> 158).
	_mm_inst_sum += spots.size()
	if shadows:
		_mm_shadow_inst += spots.size()
	print("MM inst=%d shadow=%d inst_sum=%d shadow_inst=%d mesh=%s h=%s seg=%s rings=%s" % [
		spots.size(), 1 if shadows else 0, _mm_inst_sum, _mm_shadow_inst,
		mesh.get_class(), str(mesh.get("height")),
		str(mesh.get("radial_segments")), str(mesh.get("rings"))])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat   # without this every instanced prop renders default grey
	mmi.cast_shadow = MeshInstance3D.SHADOW_CASTING_SETTING_ON if shadows else MeshInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


## Species placement reads the terrain, not a scatter count: willows within ~14 m of
## the tarn and the lake (and its reed channel), firs above a height threshold on
## steeper ground, broadleaf on the mid slopes. The caps only guard the draw budget.
func _tree_spots() -> Dictionary:
	var broad: Array = []
	var fir: Array = []
	var willow: Array = []
	var moor_firs := 0
	# Bounded: never more than 6000 candidate draws, and done as soon as every
	# species is full or the draws run out.
	for t in range(6000):
		if broad.size() >= BROAD_CAP and fir.size() >= FIR_CAP and willow.size() >= WIL_CAP:
			break
		var x := _rng.randf_range(-150.0, 150.0)
		var z := _rng.randf_range(-150.0, 150.0)
		if Vector2(x, z).length() > 148.0:
			continue
		var h := Island.height(x, z)
		var sl := Island.slope(x, z)
		if h < 0.9 or sl > 0.9:
			continue
		if _near_anchor(x, z, 14.0):
			# The discoverables ARE the shore: a flat 14 m berth would push every willow
			# off the water. Willows get a tighter 7 m clearance instead of skipping here.
			if not (Island.region_at(x, z) == "hollow" or Island.region_at(x, z) == "lake"):
				continue
			if Island.slope(x, z) > 0.5 or Island.wat_dist(x, z) > 7.0:
				continue
			var willow_clear := true
			for aid in anchors:
				var ap: Vector3 = anchors[aid]
				if Vector2(x - ap.x, z - ap.z).length() < 7.0:
					willow_clear = false
					break
			if not willow_clear:
				continue
			if willow.size() < WIL_CAP:
				willow.append({pos = Vector3(x, h, z), s = _rng.randf_range(0.85, 1.35),
					yaw = _rng.randf() * TAU})
			continue
		var reg := Island.region_at(x, z)
		var spot := {pos = Vector3(x, h, z), s = 1.0, yaw = _rng.randf() * TAU}
		# Willow: the water's edge on the hollow and the lake, in the ~14 m shore band.
		if (reg == "hollow" or reg == "lake") and sl <= 0.5 and Island.wat_dist(x, z) <= 14.0:
			if willow.size() < WIL_CAP:
				spot.s = _rng.randf_range(0.85, 1.35)
				willow.append(spot)
			continue
		# Fir: above the height threshold on steeper ground - the Old Peak's slopes
		# and the moor's rims. The high heather moor itself stays treeless.
		if h >= 9.5 and sl >= 0.30 and (reg == "isle" or reg == "peak" or reg == "moor"):
			if reg == "moor" and (sl < 0.45 or moor_firs >= MOOR_FIR_MAX):
				continue
			if fir.size() < FIR_CAP:
				spot.s = _rng.randf_range(0.8, 1.45)
				fir.append(spot)
				if reg == "moor":
					moor_firs += 1
			continue
		# Broadleaf: the island's mid slopes, and the hollow's carr and orchard
		# (the low slopes in the island's own region are the lowlands of those two bodies).
		if sl <= 0.55 and (reg == "isle" or reg == "hollow") and broad.size() < BROAD_CAP:
			if reg == "isle":
				if h >= 3.0 and h <= 11.0:
					spot.s = _rng.randf_range(0.75, 1.35)
					broad.append(spot)
			else:
				var rp := Vector2(x, z).distance_to(Vector2(Island.HOLLOW_POND.x, Island.HOLLOW_POND.y))
				if h >= 1.4 and h <= 8.5 and rp >= 13.0 and rp <= 40.0:
					spot.s = _rng.randf_range(0.7, 1.3)
					broad.append(spot)
	return {broad = broad, fir = fir, willow = willow}


## Authored trees (item 9): three species with real structure, placed by the terrain.
## One MultiMesh per species per part, so the forest stays inside the draw budget no
## matter how many trees the ground allows.
func _build_foliage() -> void:
	var sp := _tree_spots()
	var broad: Array = sp.broad
	var fir: Array = sp.fir
	var willow: Array = sp.willow
	# Trunks stay still, canopies sway.
	# Broadleaf: tapered trunk, three offset canopy blobs at unequal heights.
	# Frame budget, Phase 1: only the trunk and the largest blob cast. The two smaller blobs sit
	# inside the silhouette the big one already throws, so their shadow is spent on ground the tree
	# is already darkening, while the shadow pass charges their triangles again (see the shadowoff
	# A/B row). 228 of the island's 614 shadow-casting instances are these secondary blobs and the
	# two upper fir skirts below.
	_multi_mesh(Art.cyl(0.13, 0.30, 3.0, 6), Art.mat(Color(0.36, 0.25, 0.17)), broad, 1.5, true)
	var broad_mat := _foliage_mat(Color(0.28, 0.48, 0.24), 0.14)
	_multi_mesh(Art.sph(1.45, 7, 4), broad_mat, broad, 3.30, true, true, PackedColorArray(), PackedColorArray(), Vector3(0.55, 0.0, 0.35))
	_multi_mesh(Art.sph(1.05, 6, 4), broad_mat, broad, 4.15, false, true, PackedColorArray(), PackedColorArray(), Vector3(-0.50, 0.0, 0.30))
	_multi_mesh(Art.sph(0.70, 5, 3), broad_mat, broad, 2.70, false, true, PackedColorArray(), PackedColorArray(), Vector3(0.20, 0.0, -0.60))
	# Conifer: trunk showing below the lowest skirt, three stacked cones of decreasing radius.
	# The lowest skirt is what puts shade on the ground under the tree, so it keeps casting; the two
	# upper skirts are silhouette against sky and their shadow lands inside the patch the first one
	# already covers.
	_multi_mesh(Art.cyl(0.13, 0.24, 2.6, 6), Art.mat(Color(0.36, 0.25, 0.17)), fir, 1.3, true)
	var fir_mat := _foliage_mat(Color(0.13, 0.33, 0.19), 0.10)
	_multi_mesh(Art.cone(2.1, 3.2, 7), fir_mat, fir, 2.95, true, true)
	_multi_mesh(Art.cone(1.5, 2.9, 7), fir_mat, fir, 4.75, false, true)
	_multi_mesh(Art.cone(0.95, 2.5, 7), fir_mat, fir, 6.50, false, true)
	# Pollarded willow: short fat trunk, flat wide crown, by the water.
	_multi_mesh(Art.cyl(0.26, 0.52, 1.7, 7), Art.mat(Color(0.36, 0.25, 0.17)), willow, 0.85, true)
	var wil_crown := Art.sph(2.5, 8, 5)
	wil_crown.height = 1.7
	var wil_mat := _foliage_mat(Color(0.37, 0.47, 0.18), 0.12)
	_multi_mesh(wil_crown, wil_mat, willow, 2.5, true, true)
	print("TREES broad=%d fir=%d willow=%d" % [broad.size(), fir.size(), willow.size()])
	# M14b rank 2: the bevelled boulder replaces the 5-segment ball, and gets the batched
	# contact disc that the review said every boulder was missing.
	var rock_spots := _scatter_spots(ROCK_COUNT, 1.4, 16.0, 0.95, 5.0)
	# y_add 0.0: the boulder mesh's lowest lobe vertices sit below zero by design, so the rock
	# embeds in the ground instead of standing on it (the review's floating boulders).
	_multi_mesh(_bush_mesh(0.6), Art.mat(Color(0.50, 0.48, 0.47)), rock_spots, 0.0, false)
	_contact_add(rock_spots, 0.9)
	# Grass: three-blade tufts, six triangles each, wind-swayed with the per-instance value
	# break. The pyramid cone this replaces was the "poked into the lawn" artifact.
	var tuft_spots := _scatter_spots(TUFT_COUNT, 2.0, 14.0, 0.85, 2.0)
	_multi_mesh(_blade_tuft_mesh(0.68, 0.62), _foliage_mat(Color(0.36, 0.56, 0.30), 0.24, 0.04, 1.0),
			tuft_spots, 0.02, false, true)
	_contact_add(tuft_spots, 0.5)
	# Sage shrubs: the multi-lobe bush mesh, muted, low, grounded.
	var sage_spots := _scatter_spots(SHRUB_COUNT, 1.6, 12.0, 0.75, 3.0)
	_multi_mesh(_bush_mesh(0.45), _foliage_mat(Color(0.52, 0.58, 0.42), 0.05, 0.04, 1.0),
			sage_spots, 0.0, false, true)
	_contact_add(sage_spots, 0.9)
	print("COVER rocks=%d tufts=%d shrubs=%d" % [rock_spots.size(), tuft_spots.size(), sage_spots.size()])
	var flower_cols := [Color(0.85, 0.30, 0.32), Color(0.95, 0.85, 0.35), Color(0.92, 0.92, 0.95)]
	for v in 3:
		var sub: Array = []
		var fs := _scatter_spots(int(FLOWER_COUNT / 3.0), 2.0, 10.0, 0.6, 2.0)
		for i in fs.size():
			sub.append(fs[i])
		_multi_mesh(Art.sph(0.09, 6, 3), _foliage_mat(flower_cols[v], 0.12, 0.10), sub, 0.42, false, true)
	_build_details()


## The small stuff that makes a place lived on: tideline debris, harbor lanterns, a
## rope of fence posts. All batched, all from the same small material set.
func _build_details() -> void:
	var planks: Array = []
	for sp in _scatter_spots(30, 0.5, 2.1, 0.5, 0.0):
		planks.append({pos = sp.pos, s = sp.s, yaw = sp.yaw})
	_multi_mesh(Art.box(2.3, 0.12, 0.46), Art.mat(Color(0.55, 0.45, 0.35)), planks, 0.06, false)
	var stumps: Array = []
	for sp in _scatter_spots(16, 0.6, 2.4, 0.6, 0.0):
		stumps.append({pos = sp.pos, s = sp.s * 0.8, yaw = sp.yaw})
	_multi_mesh(Art.cyl(0.16, 0.22, 0.5, 6), Art.mat(Color(0.44, 0.36, 0.28)), stumps, 0.12, false)

	var posts: Array = []
	var globes: Array = []
	var lamp_glow := StandardMaterial3D.new()
	lamp_glow.albedo_color = Color(1.0, 0.86, 0.52)
	lamp_glow.emission_enabled = true
	lamp_glow.emission = Color(1.0, 0.80, 0.42)
	lamp_glow.emission_energy_multiplier = 2.2
	lamp_glow.roughness = 1.0
	lamp_glow.disable_fog = true
	glow_mats.append(lamp_glow)
	for i in 9:
		var a := float(i) / 9.0 * TAU
		var base: Vector3 = anchors.hut
		var x := base.x + cos(a) * (13.0 + float(i % 3) * 3.0)
		var z := base.z + sin(a) * (13.0 + float(i % 3) * 3.0)
		var h := Island.height(x, z)
		if h < 1.4:
			continue
		posts.append({pos = Vector3(x, h, z), s = 1.0, yaw = a})
		globes.append({pos = Vector3(x, h + 1.75, z), s = 1.0, yaw = a})
	_multi_mesh(Art.cyl(0.07, 0.09, 1.8, 5), Art.mat(Color(0.33, 0.26, 0.19)), posts, 0.9, false)
	_multi_mesh(Art.sph(0.32, 7, 5), lamp_glow, globes, 0.0, false)


## Clouds are lit on purpose: a shaded underside is what makes a puff look like a mass.
func _cloud_mat(alpha: float) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = CLOUD_SHADER
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("alpha_k", alpha)
	cloud_mats.append(m)
	return m


func _unshaded(col: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	# Distance fog would swallow anything this far out, so sky props opt out.
	m.disable_fog = true
	return m


## Sky dressing: sun and moon discs, a night star field, and two parallax cloud layers.
func _build_sky() -> void:
	# The sun and moon are drawn by the sky shader now. These meshes stay allocated so the
	# old A/B switches keep working, but they are permanently hidden: a faceted 26-unit
	# ball at radius 900 is exactly the hard white disc the art pass is meant to remove.
	sun_disc = Art.mesh_node(Art.sph(26.0, 12, 8), _unshaded(Color(1.0, 0.97, 0.88)), Art.xform(Vector3(0, 0, -900.0)), self, false)
	moon_disc = Art.mesh_node(Art.sph(21.0, 12, 8), _unshaded(Color(0.92, 0.95, 1.0)), Art.xform(Vector3(0, 0, 900.0)), self, false)
	sun_disc.visible = false
	moon_disc.visible = false

	# Moonlight that actually arrives from where the moon is. The sun lamp keeps its own
	# arc and sits under the horizon at night, so without this the island is lit from
	# underneath and the ground turns to black.
	moon_light = DirectionalLight3D.new()
	moon_light.light_color = Color(0.62, 0.74, 1.0)
	moon_light.light_energy = 0.0
	moon_light.shadow_enabled = false
	add_child(moon_light)

	_build_star_field()

	# M14c rank 5: the brief caps the visible sky at twelve to eighteen cards. Two decks
	# still parallax for depth, but the counts dropped from 40+24 faceted puff-clusters
	# (160 quads) to 18+12 soft cards, the far deck sparser and paler as before.
	clouds_a = _build_clouds(18, 104.0, 460.0, 0.72)
	# M14d (rank 5, docs/UI-SPEC-M14d.md 6): the two decks' peak opacities sit inside the
	# spec band 0.55..0.75. 0.82 read as a solid sheet at noon; the far deck's 0.52 was
	# below the band, so both land at 0.72/0.60. Counts (18/12), heights and drift stay.
	clouds_b = _build_clouds(12, 196.0, 620.0, 0.60)
	if clouds_a != null:
		# GeometryInstance3D has no render_priority (that one is on Material); sorting_offset
		# is the 3D knob, and getting it wrong aborts this function with a script error,
		# which is how the clouds ended up unlit in the last device run.
		clouds_a.sorting_offset = -15.0   # far deck behind the near one, both behind props
	if clouds_b != null:
		clouds_b.sorting_offset = -16.0


## 2200 soft points over the upper hemisphere, one mesh, one draw call. The old field was
## 170 faceted balls, which read as polka dots and left the night sky mostly empty.
func _build_star_field() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_star_dirs.clear()
	var mw_n := Vector3(0.42, 0.55, -0.72).normalized()
	for i in STAR_COUNT:
		var v := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(0.015, 1.0), _rng.randf_range(-1.0, 1.0)).normalized()
		if i % 3 == 0:
			# A third of the field hugs the same band the sky shader glows along, so the
			# milk way reads as stars gathered in one place instead of uniform sprinkle.
			var on_band := v - mw_n * v.dot(mw_n)
			if on_band.length() > 0.05:
				v = v.lerp(on_band.normalized(), 0.72).normalized()
		if v.y < 0.015:
			v.y = 0.015
		_star_dirs.append(v)
		var mag := pow(_rng.randf(), 2.1)
		if i % 47 == 0:
			mag = 1.0   # a handful of anchors, so the field has a hierarchy
		var c := v * 820.0
		# Quad half-size in world units at radius 820: 1.0 is about 3 pixels on a tablet,
		# 5.5 about 18. The old 2..11 range put most stars in blob territory.
		var col := Color(0.9 + 4.6 * mag * mag, _rng.randf(), _rng.randf(), 0.22 + 0.78 * mag)
		for corner in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]:
			st.set_uv(Vector2(float(corner[0]), float(corner[1])))
			st.set_color(col)
			st.add_vertex(c)
	var ssh := Shader.new()
	ssh.code = STAR_SHADER
	star_mat = ShaderMaterial.new()
	star_mat.shader = ssh
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = star_mat
	# Transparent objects sort by distance, and this mesh is centred on the player, so
	# without an explicit priority it draws after the cloud puffs and paints stars on top
	# of them. Sky things go first.
	mi.sorting_offset = -20.0
	mi.cast_shadow = MeshInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-900, -900, -900), Vector3(1800, 1800, 1800))
	add_child(mi)
	stars = mi


func _build_clouds(count: int, y0: float, span: float, alpha: float) -> MultiMeshInstance3D:
	# M14c rank 5: one soft card per cloud instead of a cluster of four faceted puffs.
	# The card is a wide quad (the shader's ellipse does the puffiness), billboarded in the
	# vertex program, so a cloud is one instance instead of four and the whole deck costs
	# fewer than the old puff field did. The drift code reads the same "data" meta rows.
	var spots: Array = []
	var data: Array = []
	var tints := PackedColorArray()
	var seeds := PackedColorArray()
	var white := Color(1.0, 1.0, 1.0)
	var shade := Color(0.80, 0.86, 0.95)
	for c in count:
		var cx := _rng.randf_range(-span, span)
		var cz := _rng.randf_range(-span, span)
		var cy := y0 * _rng.randf_range(0.94, 1.08)
		var tint := white.lerp(shade, _rng.randf() * 0.7)
		var sc := _rng.randf_range(52.0, 96.0)   # card width in metres; height is 0.42 of it
		spots.append({pos = Vector3(cx, cy, cz), s = sc, yaw = 0.0})
		data.append({x = cx, y = cy, z = cz, s = sc, yaw = 0.0})
		tints.append(tint)
		seeds.append(Color(_rng.randf(), 0.0, 0.0, 1.0))
	var card := QuadMesh.new()
	# Square mesh: the 2.2:1 card shape comes from the drift code's own y squash (0.46),
	# which every cloud already runs through, so no second flattening rides the mesh.
	card.size = Vector2(1.0, 1.0)
	var mmi := _multi_mesh(card, _cloud_mat(alpha), spots, 0.0, false, false, tints, seeds)
	mmi.set_meta("data", data)
	mmi.custom_aabb = AABB(Vector3(-span * 2.0, y0 - 60.0, -span * 2.0), Vector3(span * 4.0, 240.0, span * 4.0))
	return mmi


## One draw call for the whole flock: seabirds circling the cliffs in the daytime.
func _build_birds() -> void:
	for i in 8:
		bird_paths.append({
			c = Vector3(_rng.randf_range(-115.0, 115.0), _rng.randf_range(26.0, 46.0), _rng.randf_range(-115.0, 115.0)),
			r = _rng.randf_range(16.0, 42.0), sp = _rng.randf_range(0.09, 0.19), ph = _rng.randf() * TAU,
		})
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Art.box(1.6, 0.07, 0.44)
	mm.instance_count = bird_paths.size()
	birds = MultiMeshInstance3D.new()
	birds.multimesh = mm
	birds.material_override = Art.mat(Color(0.13, 0.15, 0.19))
	birds.cast_shadow = MeshInstance3D.SHADOW_CASTING_SETTING_OFF
	birds.custom_aabb = AABB(Vector3(-260, -60, -260), Vector3(520, 200, 520))
	add_child(birds)


## Home: a fire by the hut, so the first thing you walk back to at night is warm light.
func _build_campfire() -> void:
	var at: Vector3 = anchors.hut + Vector3(6.5, 0.0, 5.0)
	at.y = Island.height(at.x, at.z)
	var stones: Array = []
	var logs: Array = []
	for i in 7:
		var a := float(i) / 7.0 * TAU
		stones.append({pos = at + Vector3(cos(a) * 0.85, 0.0, sin(a) * 0.85), s = 0.45, yaw = a})
	for i in 3:
		logs.append({pos = at, s = 1.0, yaw = float(i) / 3.0 * PI})
	_multi_mesh(Art.sph(0.42, 5, 3), Art.mat(Color(0.44, 0.43, 0.42)), stones, 0.05, false)
	_multi_mesh(Art.cyl(0.13, 0.15, 1.5, 5), Art.mat(Color(0.30, 0.21, 0.15)), logs, 0.22, false)
	var fire_sh := Shader.new()
	fire_sh.code = FIRE_SHADER
	var fire_mat := ShaderMaterial.new()
	fire_mat.shader = fire_sh
	camp_flame = Art.mesh_node(Art.cone(0.45, 1.5, 6), fire_mat, Art.xform(at + Vector3(0, 0.85, 0)), self, false)
	camp_light = OmniLight3D.new()
	camp_light.position = at + Vector3(0, 1.4, 0)
	camp_light.omni_range = 12.0
	camp_light.light_color = Color(1.0, 0.66, 0.32)
	camp_light.light_energy = 0.0
	add_child(camp_light)


func _build_fireflies() -> void:
	fireflies = GPUParticles3D.new()
	fireflies.amount = 70
	fireflies.lifetime = 6.0
	fireflies.emitting = false
	fireflies.position = Vector3(-45.0, 4.0, -30.0)
	fireflies.visibility_aabb = AABB(Vector3(-55, -8, -55), Vector3(110, 18, 110))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.13)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.95, 0.55)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.88, 0.45)
	fm.emission_energy_multiplier = 4.0
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color.a = 0.95
	quad.material = fm
	fireflies.draw_pass_1 = quad
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(35, 3, 35)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.5
	pm.scale_min = 0.4
	pm.scale_max = 1.1
	fireflies.process_material = pm
	add_child(fireflies)


# ---------------------------------------------------------------- creatures

func _build_creatures() -> void:
	var cols := {"rabbit_ash": Color(0.62, 0.60, 0.58), "rabbit_moss": Color(0.55, 0.68, 0.48), "rabbit_pip": Color(0.80, 0.70, 0.52)}
	for e in Island.DISCOVERABLES:
		if e.cat != "Creatures":
			continue
		var p: Vector3 = anchors[e.id]
		var n := Node3D.new()
		n.position = p
		add_child(n)
		var col: Color = cols.get(e.id, Color(0.7, 0.7, 0.7))
		Art.mesh_node(Art.sph(0.3, 7, 4), Art.mat(col),
			Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.9, 1.35)), Vector3(0, 0.42, -0.05)), n)
		Art.mesh_node(Art.sph(0.19, 7, 4), Art.mat(col), Transform3D(Basis.IDENTITY, Vector3(0, 0.74, 0.3)), n)
		Art.mesh_node(Art.box(0.07, 0.3, 0.06), Art.mat(col), Transform3D(Basis.IDENTITY, Vector3(-0.08, 1.0, 0.28)), n)
		Art.mesh_node(Art.box(0.07, 0.3, 0.06), Art.mat(col), Transform3D(Basis.IDENTITY, Vector3(0.08, 1.0, 0.28)), n)
		creature_nodes.append({node = n, center = p, phase = _rng.randf() * TAU, id = e.id})


# ---------------------------------------------------------------- player / camera / ui / audio

func _build_player() -> void:
	player = preload("res://scripts/player.gd").new()
	add_child(player)
	var spawn := Island.snap_to_land(104.0, 88.0, 2.0, 5.0)
	player.global_position = spawn + Vector3(0, 0.4, 0)
	var _ua := _dev_args()
	player.feel = not _ua.has("--nofeel")
	print("AB feel=%d coyote=0.10 deadzone=0.12 run_thr=0.75" % (0 if _ua.has("--nofeel") else 1))
	pad_enabled = not _ua.has("--nopad")
	print("AB pad=%d LS=move RS=look A=jump/glide X=run Y=talk LB=journal RB=atlas Start=settings B=back dpad+AB=menus" % (1 if pad_enabled else 0))
	_glyph_on = not _ua.has("--noglyph")
	_hud_classic = _ua.has("--hudclassic")
	_map_classic = _ua.has("--mapclassic")
	if _ua.has("--stam"):
		_stam_pin = clampf(float(String(_ua[_ua.find("--stam") + 1])), 0.0, 100.0)
		print("DEBUG stam_pin=", _stam_pin)
	print("AB glyph=%d prompts follow last device; family from pad name (sony->PS, else Xbox)" % (1 if _glyph_on else 0))
	if pad_enabled:
		_register_pad_maps()
	if _ua.has("--padtest") and pad_enabled:
		player.ui_modal = false
		_padtest_on = true
		print("AB padtest=1")
	if _ua.has("--vramreport"):
		_vrep_on = true
		print("AB vramreport=1 split=this build exposes video|texture|buffer only (probed; no static/dynamic/vertex monitors exist in 4.7.2)")
	if _ua.has("--feeltest"):
		_ft_on = true
		print("AB feeltest=1")
	rig = preload("res://scripts/camera_rig.gd").new()
	# The first frame is the whole pitch, and it used to face inland: waking at the harbour and
	# looking at a hillside meant a new player never saw the harbour - the dock, the boat, the
	# people, Maren's lamp. HARBOUR_LOOK_YAW is the bearing from the spawn to the dock head,
	# atan2(122-104, 96-88) + PI, which is the same expression --face prints (yaw=4.294), so the
	# evidence shots and the game cannot drift apart. Set before add_child on purpose: rig._ready
	# copies yaw into its smoothing value, and a heading set afterwards swings round on screen.
	rig.yaw = HARBOUR_LOOK_YAW
	add_child(rig)


func _build_ui() -> void:
	ui = preload("res://scripts/ui_layer.gd").new()
	ui.glyphs = _glyph_on
	ui.classic_hud = _hud_classic
	print("AB hudclassic=%d 0=round icon buttons + stamina ring, 1=classic text pills + band" % (1 if _hud_classic else 0))
	add_child(ui)
	ui.setup(self)
	EventBus.toast.connect(ui.show_toast)
	EventBus.locale_changed.connect(_on_locale_changed)


func _build_audio() -> void:
	for spec in [["res://audio/ocean.wav", -13.0], ["res://audio/wind.wav", -18.0], ["res://audio/pad.wav", -21.0]]:
		if not ResourceLoader.exists(spec[0]):
			push_warning("missing audio: " + spec[0])
			continue
		var w := load(spec[0]) as AudioStreamWAV
		if w == null:
			continue
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var p := AudioStreamPlayer.new()
		p.stream = w
		p.bus = "Ambience"
		p.volume_db = spec[1]
		add_child(p)
		p.play(_rng.randf() * 2.0)
	if ResourceLoader.exists("res://audio/chime.wav"):
		chime_player = AudioStreamPlayer.new()
		chime_player.stream = load("res://audio/chime.wav")
		chime_player.bus = "SFX"
		chime_player.volume_db = -8.0
		add_child(chime_player)
	# M9: the region layer - the hollow's birdsong bed opens only where it belongs. The
	# loop is opened at silence and the region gain ramps it, so entering the treeline
	# crossfades instead of dropping a sample start on the player.
	if ResourceLoader.exists("res://audio/forest.wav"):
		var fw := load("res://audio/forest.wav") as AudioStreamWAV
		if fw != null:
			fw.loop_mode = AudioStreamWAV.LOOP_FORWARD
			_amb_region = AudioStreamPlayer.new()
			_amb_region.stream = fw
			_amb_region.bus = "Ambience"
			_amb_region.volume_db = -60.0
			add_child(_amb_region)
			_amb_region.play(_rng.randf() * 2.0)
	# M9: the three music beds. Every file was generated loop-continuous by gen_audio.py
	# (tones snapped to 1/length, envelopes zero at the seam), but shipped .import
	# defaults are loop_mode=0, so the loop is asserted HERE, the one place that can,
	# and reported on the AUDMUS READY line. The beds sit at -60 dB and the crossfade
	# walks them up; nothing ever plays an un-faded bed.
	for spec in [["day", "res://audio/music_day.wav"], ["dusk", "res://audio/music_dusk.wav"],
			["night", "res://audio/music_night.wav"]]:
		if not ResourceLoader.exists(spec[1]):
			push_warning("missing audio: " + spec[1])
			continue
		var mw := load(spec[1]) as AudioStreamWAV
		if mw == null:
			continue
		mw.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var mp := AudioStreamPlayer.new()
		mp.stream = mw
		mp.bus = "Music"
		mp.volume_db = -60.0
		add_child(mp)
		mp.play(_rng.randf() * 0.5)
		_mus[String(spec[0])] = mp
		print("AUDMUS READY beds=%d loop=FORWARD" % _mus.size())
	# The three shipped loops stay referenced for the region balance, with the base
	# level each was authored at (ocean -13, wind -18, pad -21).
	for c in get_children():
		if c is AudioStreamPlayer and c.stream != null and c.bus == "Ambience" and c != _amb_region:
			_amb_ocean.append(c)
			_amb_base.append(c.volume_db)


# ---------------------------------------------------------------- M9 audio runtime
# Contracts (all read back from the live engine, so a line cannot claim what the mix
# lacks): AUDMUS prints ONLY when the target bed changes (a real crossfade began);
# FOOT prints ONLY when a foot is audible; AUDCUE comes from AudioDir.cue's throttle.
# The dev harness (--audio-selftest) drives the same _audio_step / on_talk_pressed /
# cue-scheduler code paths a thumb drives, with Time.get_ticks_msec() clocks, because
# --hour pins world_time and any harness keyed on world_time would hang forever.

func _aud_sec() -> float:
	return Time.get_ticks_msec() / 1000.0


func _audio_step(delta: float) -> void:
	_audio_music_step()
	_audio_amb_step(delta)
	_audio_foot_step()
	_audio_cue_step()


func _audio_music_step() -> void:
	if _mus.is_empty():
		return
	var hour := _hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS)
	# 06-15 day, 15-19 dusk, 19-22 night, the deep hours hand the island back to the
	# waves (target "" fades every bed; night is the campfire hour, not a soundtrack).
	var target := "day"
	if hour >= 22.0 or hour < 5.0:
		target = ""
	elif hour >= 19.0:
		target = "night"
	elif hour >= 15.0:
		target = "dusk"
	if target == _mus_cur:
		return
	_mus_cur = target
	_mus_age = 0.0
	# First frame of the handoff: print, then fall through with age 0.
	print("AUDMUS cur=%s target=%s hour=%.2f" % [_mus_cur if _mus_cur != "" else "off",
			target if target != "" else "off", hour])
	_mus_age += get_process_delta_time()
	# Handoff shape (mix_review.py measured the naive version): two ramps that both
	# start at the switch put the cross at -30 dB each, a -14 dB hole mid-transition.
	# The plateau fixes it at 18 dB/s (3 dB takes 0.167 s, 57 dB takes 3.167 s):
	# the outgoing bed dives to -3 dB and HOLDS while the incoming climbs -60 to -3;
	# when the incoming reaches -3 the outgoing is released to silence. Every point
	# of the handoff keeps at least ~-3.6 dB of music, and the change lands in ~3.5 s.
	var fade := 18.0 * get_process_delta_time()   # 18 dB/s: -3 dB in 0.167 s
	for k in _mus:
		var p: AudioStreamPlayer = _mus[k]
		if String(k) == target:
			if _mus_age >= MUSIC_LAG and p.volume_db < 0.0:
				p.volume_db = minf(0.0, p.volume_db + fade)
		elif target == "" or _mus_age >= MUSIC_LAG + MUSIC_HOLD:
			if p.volume_db > -60.0:
				p.volume_db = maxf(-60.0, p.volume_db - fade)
		elif p.volume_db > -3.0:
			p.volume_db = maxf(-3.0, p.volume_db - fade)


func _audio_amb_step(delta: float) -> void:
	if _amb_region == null or _amb_ocean.is_empty():
		return
	var pos := player.global_position
	var r := Island.region_at(pos.x, pos.z)
	# The waves are a shore-and-coast sound: loud at the strand, gone a country walk
	# inland, silent in the crater lake and up on the peak.
	var sea := clampf(1.4 * (1.0 - (Island.HALF - Vector2(pos.x, pos.z).length()) / 38.0), 0.0, 1.0)
	if r == "lake" or r == "peak":
		sea = 0.0
	var forest := 1.0 if r == "hollow" else (0.4 if r == "moor" else 0.0)
	var h := Island.height(pos.x, pos.z)
	if h > 22.0:
		forest = 0.0
	var k := 2.2 * delta                  # a two-second walk, so crossing a border is a fade
	for i in _amb_ocean.size():
		var p := _amb_ocean[i] as AudioStreamPlayer
		var base := float(_amb_base[i])
		var tgt := base
		if i == 0:
			tgt = base + linear_to_db(maxf(sea, 0.001))          # the waves track the shore
		elif i == 1:
			tgt = base + 6.0 * clampf(h / 30.0, 0.0, 1.0)        # the wind thins up high
		else:
			tgt = base + linear_to_db(maxf(0.25 + 0.75 * forest, 0.001))
		p.volume_db = lerpf(p.volume_db, tgt, k)
	_amb_region.volume_db = lerpf(_amb_region.volume_db, -18.0 + linear_to_db(maxf(forest, 0.001)), k)


func _surface_kind() -> String:
	## The rule a foot hears: water under the boots, then the dock's planks, then bare
	## stone on steep ground, then the dry beach band, and grass everywhere else. Wood
	## reads from the player's own dock-floor ray (M9): a plank you are STANDING on, not
	## a dock you happen to be near - the height guess called the beach at its foot wood.
	var pos := player.global_position
	if player.in_water or player.swimming:
		return "water"
	if player.on_dock:
		return "wood"
	var s := Island.slope(pos.x, pos.z)
	if s > 0.90:
		return "rock"
	var h := Island.height(pos.x, pos.z)
	if h >= 0.3 and h <= 1.25:
		return "sand"
	return "grass"


func _audio_foot_step() -> void:
	if not player.moving or player.climbing or player.gliding or player.swimming:
		return
	var pos := player.global_position
	var k := _surface_kind()
	var sp := Vector2(player.velocity.x, player.velocity.z).length()
	if sp < 0.4:
		return
	var now := _aud_sec()
	var stride := clampf(0.80 - sp * 0.045, 0.34, 0.80)
	if player.running:
		stride *= 0.78
	var half := stride * 0.5
	# Footfall on the down-beat: the stride phase crosses its half between frames, so
	# the crossing (not an exact phase match, which misses every frame at rate*|v|
	# near 60 Hz) is the trigger. The release half is felt as a quieter thump.
	if _foot_last < 0.0 or now - _foot_last >= stride:
		_foot_last = now
		var v := 0.0 if k == "water" else (-4.0 if k == "wood" else -2.0)
		if AudioDir.play("SFX", _foot_stream(k), v, 0.96 + _rng.randf() * 0.08):
			var n := int(_foot_played.get(k, 0)) + 1
			_foot_played[k] = n
			if n <= 2:
				print("FOOT kind=%s plays=%d y=%.2f slope=%.2f" % [k, n, pos.y, Island.slope(pos.x, pos.z)])
	elif _foot_last < 0.0 or now - _foot_last >= half:
		if _foot_half < _foot_last:
			_foot_half = now
			AudioDir.play("SFX", _foot_stream(k), -9.0, 0.92 + _rng.randf() * 0.08)


func _foot_stream(k: String) -> AudioStream:
	var path := "res://audio/foot_%s.wav" % k
	if not _foot_cache.has(path):
		_foot_cache[path] = AudioDir.load_wav(path)
	return _foot_cache[path]


func _audio_cue_step() -> void:
	var now := _aud_sec()
	var pos := player.global_position
	var hour := _hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS)
	var sea := Vector2(pos.x, pos.z).length() > Island.HALF - 46.0
	var near := func(id: String, r: float) -> bool:
		if _aud_forced.has(id):
			return true
		if _aud_dev:
			r = maxf(r, 220.0)
		return anchors.has(id) and pos.distance_to(anchors[id]) <= r
	# Gulls keep the harbour daylight hours; the fire is heard at night; the mill
	# groans while it stands; the lighthouse bell answers the dark from its rock.
	if sea and hour >= 6.0 and hour < 20.0 and (near.call("dock", 26.0) or near.call("harbour_lamp", 26.0)):
		_cue_fire("gull", 26.0, "SFX", -6.0, "res://audio/gull.wav")
	if hour >= 18.0 or hour < 6.0:
		if anchors.has("hut") and pos.distance_to(anchors["hut"] + Vector3(6.5, 0.0, 5.0)) <= (220.0 if _aud_dev else 14.0):
			_cue_fire("fire", 20.0, "Ambience", -4.0, "res://audio/fire.wav")
	if anchors.has("windmill") and pos.distance_to(anchors["windmill"]) <= (220.0 if _aud_dev else 18.0):
		_cue_fire("mill", 17.0, "SFX", -3.0, "res://audio/mill.wav")
	if (hour >= 19.0 or hour < 5.0) and near.call("lighthouse", 34.0):
		_cue_fire("lighthouse", 30.0, "SFX", -4.0, "res://audio/lighthouse.wav")


func _cue_fire(id: String, cd: float, bus: String, vol: float, path: String) -> void:
	var now := _aud_sec()
	if now - float(_cue_cd.get(id, -1e9)) < cd:
		return
	_cue_cd[id] = now
	if AudioDir.cue(path, bus, vol):
		_cue_seen[id] = true


## Dev only (--audio-selftest): one scripted run proves the four runtime contracts the
## acceptance names - crossfade, surface footsteps, dialogue duck/restore, cues - on
## the SAME code paths a thumb drives (on_talk_pressed, _surface_kind, the shipped cue
## scheduler, SaveService.set_setting). Every value asserted is read back from the live
## engine: bus dB via AudioServer, duck state via the director, cues via cue()'s own
## return. Clocks are ticks-based, because --hour pins world_time and any harness keyed
## on world_time would hang. The run's own settings taps go through the player's real
## persistence path and are restored at the end, so the lane ends on defaults; the
## gate's relaunch then reads the persisted line back. Quits after the done line like
## every other in-engine harness.
func _audio_selftest_step(delta: float) -> void:
	if _aud_quit > 0.0:
		_aud_quit -= delta
		if _aud_quit <= 0.0:
			print("AUDSELF quit")
			get_tree().quit()
		return
	if not _aud_on:
		return
	_aud_t += delta
	match _aud_ph:
		-1:
			if _aud_t > 2.5:   # world assembled, beds reported
				_aud_ph = 0
				_aud_t = 0.0
				print("AUDSELF begin buses=%s beds=%d" % [
					",".join(_aud_bus_names()), _mus.size()])
		0:
			# Crossfade: force the three hour bands in sequence, ~7 s apart so the
			# ~2 s fade lands inside each window. AUDMUS lines (printed only on a
			# real target change) are the proof; --hour is re-pinned via the clock.
			if _aud_t > 0.5:
				_aud_ph = 1
				_aud_t = 0.0
				_aud_pin_hour(12.0)
		1:
			if _aud_t > 7.0:
				_aud_t = 0.0
				_aud_ph = 2
				_aud_pin_hour(17.0)
		2:
			if _aud_t > 7.0:
				_aud_t = 0.0
				_aud_ph = 3
				_aud_pin_hour(21.0)
		3:
			if _aud_t > 7.0:
				_aud_t = 0.0
				_aud_ph = 4
				print("AUDSELF beds=%d" % _mus.size())
		4:
			# Duck/restore through the REAL dialogue path: stand on Maren, open,
			# close. The dB values printed are read back from the live Music bus.
			_aud_duck_step()
		100, 101:
			# The duck sub-phases (wait for proximity, tap TALK, wait, close) keep
			# their own clock inside _aud_duck_step; without these arms the match
			# falls through to `_` the moment phase 4 ends and the run stalls.
			_aud_duck_step()
		5:
			# Settings: five bus taps + mute ON, each through set_setting (persist +
			# apply + AUDIO why=set). Values chosen so every read-back dB moves.
			# Every phase must bump _aud_ph itself: set_setting no-ops on a repeated
			# value, so a phase that never advances just re-taps a dead button forever.
			if _aud_t > 0.5:
				_aud_ph = 6
				_aud_t = 0.0
				SaveService.set_setting("vol_master", 0.5)
		6:
			if _aud_t > 0.7:
				_aud_ph = 7
				_aud_t = 0.0
				SaveService.set_setting("vol_music", 0.25)
		7:
			if _aud_t > 0.7:
				_aud_ph = 8
				_aud_t = 0.0
				SaveService.set_setting("vol_amb", 0.75)
		8:
			if _aud_t > 0.7:
				_aud_ph = 9
				_aud_t = 0.0
				SaveService.set_setting("vol_sfx", 0.5)
		9:
			if _aud_t > 0.7:
				_aud_ph = 10
				_aud_t = 0.0
				SaveService.set_setting("vol_ui", 0.75)
		10:
			if _aud_t > 0.7:
				_aud_ph = 11
				_aud_t = 0.0
				SaveService.set_setting("muted", true)
		11:
			if _aud_t > 0.7:
				_aud_t = 0.0
				SaveService.set_setting("muted", false)
				_aud_ph = 12
		12:
			# Restore every bus EXCEPT vol_sfx (left at 0.5 on purpose): this lane is
			# disposable, and one value surviving the run is what the gate's relaunch
			# greps - persistence proven by bytes, not by trust. Then footsteps: the
			# dock planks (wood) and the surfaces the rule says each foot hears.
			if _aud_t > 0.5:
				_aud_t = 0.0
				_aud_ph = 13
				SaveService.set_setting("vol_master", 1.0)
				SaveService.set_setting("vol_music", 1.0)
				SaveService.set_setting("vol_amb", 1.0)
				SaveService.set_setting("vol_ui", 1.0)
		13:
			_aud_foot_walk()
		14:
			# Cues: the shipped scheduler, cooldowns and log throttle stay exactly as
			# the player runs them; _aud_forced bypasses ONLY the proximity test and
			# _aud_dev widens the hut/mill distance tests (that flag is selftest-only).
			# The harbour spot has sea=1 (radius 145 > 124) for the gulls' own gate.
			if _aud_t > 0.5:
				_aud_t = 0.0
				_aud_ph = 15
				player.global_position = Vector3(112.0, Island.height(112.0, 92.0) + 0.4, 92.0)
				_aud_pin_hour(12.0)
				_aud_forced = {"gull": true, "mill": true}
		15:
			# Night window: the fire and the lighthouse bell answer only after 19 h.
			# 19.5 keeps the gulls' own daylight gate open too, so all four cues sit
			# inside two honest clock windows.
			if _aud_t > 6.0:
				_aud_t = 0.0
				_aud_ph = 16
				_aud_pin_hour(19.5)
				_aud_forced = {"gull": true, "mill": true, "fire": true, "lighthouse": true}
		16:
			if _aud_t > 7.0:
				_aud_t = 0.0
				_aud_ph = 17
		17:
			if _aud_t > 7.0:
				_aud_on = false
				var missing := PackedStringArray()
				for want in ["gull", "fire", "mill", "lighthouse"]:
					if not _cue_seen.has(want):
						missing.append(want)
				var kinds := PackedStringArray()
				for k in _foot_played:
					kinds.append("%s:%d" % [k, int(_foot_played[k])])
				print("AUDSELF done cues=%d missing=%s foot=%s duck=%d" % [
					_cue_seen.size(), ",".join(missing) if missing.size() > 0 else "none",
					",".join(kinds), 1 if _aud_duck_seen else 0])
				_aud_quit = 1.5
		_:
			pass


func _aud_pin_hour(h: float) -> void:
	_dev_hour = h
	world_time = (h - 8.0) / 24.0 * Island.DAY_SECONDS
	if world_time < 0.0:
		world_time += Island.DAY_SECONDS


func _aud_bus_names() -> PackedStringArray:
	var out := PackedStringArray()
	for i in AudioServer.get_bus_count():
		out.append(AudioServer.get_bus_name(i))
	return out


func _aud_mus_db() -> float:
	return AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))


func _aud_duck_step() -> void:
	## Open a real conversation through the shipped path, then close it. The proof is
	## not that the calls happened: AUDIO duck=1/0 print the Music bus dB read back
	## from the audio server, and this line re-reads it again plus the director's own
	## duck state, so a half-wired restore cannot hide.
	if _aud_t < 1.0:
		return
	if _aud_ph == 4:
		# Stand beside Maren: the proximity rule is _update_residents' own 4.2 m, and
		# talk_res updates there, not from the harness. y + 0.3 keeps her walkable.
		for e in residents:
			if String(e.res.id) == "res_maren":
				var p: Vector3 = e.node.position
				player.global_position = Vector3(p.x, p.y + 0.3, p.z + 2.0)
				break
		_aud_t = 0.0
		_aud_ph = 100   # let proximity register for a beat, then tap TALK
		return
	if _aud_ph == 100:
		if talk_res == null:
			_aud_tries += 1
			if _aud_tries > 30:
				print("AUDSELF duck=FAIL no resident in range")
				_aud_ph = 5
				_aud_t = 0.0
				return
			return
		on_talk_pressed()
		if ui.dialogue_open():
			var dd := get_node_or_null("/root/AudioDir")
			_aud_duck_seen = dd != null and dd.ducking()
			print("AUDSELF duck_on music_db=%.2f state=%d" % [_aud_mus_db(),
					1 if _aud_duck_seen else 0])
			_aud_ph = 101
			_aud_t = 0.0
			return
		_aud_tries += 1
		if _aud_tries > 30:
			print("AUDSELF duck=FAIL open never happened")
			_aud_ph = 5
			_aud_t = 0.0
		return
	if _aud_ph == 101:
		if _aud_t < 1.5:
			return
		ui.close_dialogue()
		var dd2 := get_node_or_null("/root/AudioDir")
		var back: bool = dd2 != null and not dd2.ducking()
		print("AUDSELF duck_off music_db=%.2f state=%d" % [_aud_mus_db(), 1 if back else 0])
		player.ui_move = Vector2.ZERO
		_aud_ph = 5
		_aud_t = 0.0
		return


func _aud_spot_for(k: String) -> Dictionary:
	## Where the surface rule says each footfall kind lives, found from the same height
	## field the game walks on - never a hardcoded coordinate guess.
	match k:
		"wood":
			if anchors.has("dock"):
				# Honest boarding: start on the beach behind the M9 ramp (4.2 m land-
				# ward of the dock foot, h ~1.25) and push seaward along the dock's own
				# axis. The walk climbs the ramp, the floor collider's dock_deck group
				# turns the read to wood, and ~19 m of planks remain ahead - plenty
				# for the 6 s window at walk speed. No teleport, no depth cheat: this
				# is the exact route a player takes.
				var d: Vector3 = anchors["dock"]
				var o := Vector3(d.x, 0.0, d.z).normalized()
				var sx := d.x - o.x * 4.2
				var sz := d.z - o.z * 4.2
				return {"pos": Vector3(sx, Island.height(sx, sz) + 0.4, sz),
						"dir": Vector2(o.x, o.z)}
		"sand":
			# The dry beach band: the island's own snap, tide-line heights only.
			var sp := Island.snap_to_land(110.0, 100.0, 0.4, 1.2)
			if not is_inf(sp.x):
				return {"pos": sp + Vector3(0, 0.4, 0),
						"dir": Vector2(sp.x, sp.z).normalized().orthogonal()}
		"water":
			# Wading, not swimming: the FOOT gate refuses a swim frame, and without
			# the snorkel a depth > 0.85 teleports the body back to the last shore.
			# The harness proves a footfall by hearing it, so the spawn must sit where
			# in_water (world.gd reads body centre y < 0.35, so a settled floor of
			# h < -0.625) and walkable depth (h >= -0.85) hold at once, along a shore
			# contour that stays in that 0.2 m band for a full stride window. Found
			# from the same height field the game walks on, never a stored number.
			for ri in 24:
				var r := 140.0 + float(ri) * 0.8
				var run := 0
				for i in 600:
					var a := float(i) * TAU / 600.0
					var h := Island.height(r * cos(a), r * sin(a))
					if h < -0.655 and h >= -0.80:
						run += 1
						if run >= 8:
							var am := a - 4.0 * TAU / 600.0
							var mx := r * cos(am)
							var mz := r * sin(am)
							return {"pos": Vector3(mx, Island.height(mx, mz) + 0.4, mz),
									"dir": Vector2(-sin(am), cos(am))}
					else:
						run = 0
		"grass":
			var g := Island.snap_to_land(110.0, 91.0, 1.6, 8.0)
			if not is_inf(g.x):
				return {"pos": g + Vector3(0, 0.4, 0), "dir": Vector2.ONE.normalized()}
		"rock":
			# Steep ground (the rule reads slope > 0.90) on a contour: walking ALONG the
			# slope keeps the climbable-face check false (climbing suspends footsteps),
			# while the boots still read rock under them. The moor's own rim is the
			# steep country: RIM_R 60 plus its width, so the search rings run 46..76
			# around MOOR (the old 26..47 rings found nothing steeper than grass -
			# the harness reported "no spot" until the probe read the rim directly).
			for band in 20:
				var r := 46.0 + float(band) * 1.6
				for i in 240:
					var a := float(i) * 2.399963
					var x := Island.MOOR.x + r * cos(a)
					var z := Island.MOOR.y + r * sin(a)
					if Vector2(x, z).length() > Island.HALF - 8.0:
						continue
					var h := Island.height(x, z)
					if h < 2.0 or Island.slope(x, z) <= 0.95:
						continue
					var gx := Island.height(x + 2.0, z) - Island.height(x - 2.0, z)
					var gz := Island.height(x, z + 2.0) - Island.height(x - 2.0, z)
					if absf(gx) + absf(gz) < 0.05:
						continue
					var gl := sqrt(gx * gx + gz * gz)
					return {"pos": Vector3(x, h + 0.4, z), "dir": Vector2(-gz / gl, gx / gl)}
	return {}


func _aud_foot_walk() -> void:
	## Synthesised stick at walk depth on the next surface, phase 13 for every kind.
	## FOOT lines print only when AudioDir.play reports an audible footfall, so the
	## per-kind count is the proof; each window is bounded, then the walk moves on.
	if _aud_t < 0.4:
		return
	if _aud_spot == "":
		if _aud_fi >= _AUD_SURFS.size():
			player.ui_move = Vector2.ZERO
			_aud_ph = 14
			_aud_t = 0.0
			return
		var surf: String = _AUD_SURFS[_aud_fi]
		var sp := _aud_spot_for(surf)
		if sp.is_empty():
			print("AUDSELF foot=%s=FAIL no spot" % surf)
			_aud_fi += 1
			_aud_t = 0.0
			return
		player.velocity = Vector3.ZERO
		player.global_position = sp["pos"]
		_aud_spot = surf
		_aud_spot_dir = sp["dir"]
		if surf == "rock":
			_aud_rock_pos = sp["pos"]
			_aud_rleg = 0
		_aud_t = 0.0
		return
	if _aud_t > 6.0:
		# Window closed: honest per-surface verdict, then the next surface.
		print("AUDSELF foot=%s plays=%d" % [_aud_spot, int(_foot_played.get(_aud_spot, 0))])
		if _aud_spot == "wood":
			# One-shot end-of-window diagnosis of the dock leg (harness only): where
			# the body ended versus the dock anchor, and what the rule answers. Wood
			# played 0 twice; this line says why instead of guessing at it.
			var dd: Vector3 = anchors.get("dock", Vector3.INF)
			print("AUDSELF woodprobe pos=(%.1f,%.2f,%.1f) dock=(%.1f,%.2f,%.1f) kind=%s iw=%d swim=%d spd=%.1f" % [
				player.global_position.x, player.global_position.y, player.global_position.z,
				dd.x, dd.y, dd.z, _surface_kind(), 1 if player.in_water else 0,
				1 if player.swimming else 0, Vector2(player.velocity.x, player.velocity.z).length()])
		if _aud_spot == "rock":
			# Same rule for the steep leg (harness only): where the body ended the
			# 6 s window, and what the rule answers there. Device run 1 played 0
			# rock footfalls; this line says why instead of guessing at it.
			print("AUDSELF rockprobe pos=(%.1f,%.2f,%.1f) slope=%.2f kind=%s spd=%.1f" % [
				player.global_position.x, player.global_position.y, player.global_position.z,
				Island.slope(player.global_position.x, player.global_position.z),
				_surface_kind(), Vector2(player.velocity.x, player.velocity.z).length()])
		player.ui_move = Vector2.ZERO
		_aud_spot = ""
		_aud_fi += 1
		_aud_t = 0.0
		return
	# The stick is camera-space; turn the view so a full-forward push walks along the
	# chosen world direction (the rig smooths yaw, hence the small walk-in margin).
	if _aud_spot == "rock":
		# The steep rim band is a few metres wide: a straight 6 s push along the
		# contour chord drifts off it mid-window and the boots hear grass instead
		# (device run 1: foot=rock plays=0 while grass climbed 4 -> 19). Re-anchor
		# on the rock every ~0.9 s - the same snap that opens the window - so every
		# leg starts on steep ground. Each leg is honest walking; the leg line
		# measures where the body is and what the rule answers, every time.
		var leg := int(_aud_t / 0.9)
		if leg != _aud_rleg:
			_aud_rleg = leg
			player.velocity = Vector3.ZERO
			player.global_position = _aud_rock_pos
			print("AUDSELF rockleg=%d pos=(%.1f,%.2f,%.1f) slope=%.2f kind=%s" % [
				leg, player.global_position.x, player.global_position.y, player.global_position.z,
				Island.slope(player.global_position.x, player.global_position.z), _surface_kind()])
	var d3 := Vector3(_aud_spot_dir.x, 0.0, _aud_spot_dir.y).normalized()
	rig.yaw = atan2(-d3.x, -d3.z)
	player.ui_move = Vector2(0.0, -1.0)


# ---------------------------------------------------------------- base map

func _make_base_map() -> Image:
	# Phase 4 item 3: the atlas is a chart drawn on paper, so the wash is deeper than the old
	# 0.22 (that read as a small relief painting), and terrain carries 3 m ink contours plus a
	# heavier coastline stroke. --mapclassic restores the old bake exactly (AB line below, arm
	# in scripts/prim_ab.sh). Heights are sampled once into a grid and reused by the ink pass:
	# a second Island.height() sweep per pixel would have lengthened boot, which is on the
	# cold-start clock (docs/STATUS.md).
	var classic := _map_classic
	var img := Image.create(Island.MAP_SIZE, Island.MAP_SIZE, false, Image.FORMAT_RGB8)
	var paper := Color(0.93, 0.87, 0.72)
	var n := Island.MAP_SIZE
	var hh := PackedFloat32Array()
	hh.resize(n * n)
	for py in n:
		var z := -Island.HALF + (float(py) + 0.5) / float(n) * Island.SIZE
		for px in n:
			var x := -Island.HALF + (float(px) + 0.5) / float(n) * Island.SIZE
			hh[py * n + px] = Island.height(x, z)
			var h := hh[py * n + px]
			var c := _terrain_color(h, Island.slope(x, z), x, z)
			var dh := Island.height(x - 4.0, z - 4.0) - Island.height(x + 4.0, z + 4.0)
			var shade := clampf(1.0 + dh * 0.05, 0.72, 1.28)
			c = Color(clampf(c.r * shade, 0.0, 1.0), clampf(c.g * shade, 0.0, 1.0), clampf(c.b * shade, 0.0, 1.0))
			img.set_pixel(px, py, c.lerp(paper, 0.22 if classic else 0.42))
	if not classic:
		# M14c rank 5: the ink darkened. The old (0.34, 0.24, 0.14) over a 0.42 paper wash
		# was the "cream-on-cream contours" the frame review named on the corner minimap,
		# where the map is only 160 px and a half-strength line vanishes entirely. Same
		# 3 m contour grammar, just a darker pen.
		var ink := Color(0.22, 0.14, 0.07)
		var coast := Color(0.15, 0.09, 0.04)
		for py in n:
			for px in n:
				var h0 := hh[py * n + px]
				if px + 1 >= n and py + 1 >= n:
					continue
				var hr := hh[py * n + min(px + 1, n - 1)] if px + 1 < n else h0
				var hd := hh[min(py + 1, n - 1) * n + px] if py + 1 < n else h0
				if h0 > -0.4 and hr > -0.4 and int(floor(h0 / 3.0)) != int(floor(hr / 3.0)):
					img.set_pixel(px, py, ink)
				elif h0 > -0.4 and hd > -0.4 and int(floor(h0 / 3.0)) != int(floor(hd / 3.0)):
					img.set_pixel(px, py, ink)
				elif (h0 > -0.4) != (hr > -0.4) and px + 1 < n:
					img.set_pixel(px, py, coast)
					img.set_pixel(px + 1, py, coast)
	print("AB mapclassic=%d 0=parchment wash + ink contours, 1=old relief bake" % (1 if classic else 0))
	return img


# ---------------------------------------------------------------- per-frame

## Drive the aurora and, once, count it: "the aurora appeared" has to be a number in a log, not a
## adjective in a handoff. Green-dominant pixels above the horizon are what the curtain makes.
## sqrt of a possibly-negative float is a NaN that hides inside a percentage; the survey dev arg
## is the only caller that can hand one, and a NaN radius silently reveals nothing.
func sqrtf_safe(v: float) -> float:
	return sqrt(maxf(v, 0.0))


func _update_aurora(delta: float) -> void:
	var target := _aurora_target * (1.0 - day_k)
	if _ending_view_t > 0.0:
		# The rig keeps its own idle drift, so holding the view means re-aiming it, not
		# fighting it. When the timer runs out nobody touches the camera again: control is
		# back, the aurora stays, and the toast is honest - free roam continues.
		_ending_view_t -= delta
		rig.face_dir(_ending_dir)
		if _ending_view_t <= 0.0:
			print("ENDING view=held 6s now=free")
	var was := _aurora_k
	_aurora_k = move_toward(_aurora_k, target, delta * 0.35)
	sky_mat.set_shader_parameter("aurora_k", _aurora_k)
	sky_mat.set_shader_parameter("aurora_t", world_time)
	if _aurora_shot > 0.0:
		_aurora_shot -= delta
		if _aurora_shot <= 0.0 and _aurora_k > 0.15:
			var img := get_viewport().get_texture().get_image()
			if img != null:
				var px := 0
				var step := 4
				for yy in range(0, img.get_height() / 2, step):
					for xx in range(0, img.get_width(), step):
						var c := img.get_pixel(xx, yy)
						if c.g > c.r + 0.06 and c.g > c.b + 0.03 and c.g > 0.16:
							px += 1
				print("AURORA k=%.2f px=%d" % [_aurora_k, px * step * step])


var _paused := false        # M7: pause panel open; the world clock stops with it
var _pause_saves := 0       # how many times the pause itself wrote the save (gate reads it)


func _vibrate(reason: String, ms := 25) -> void:
	# M7 haptics: one short buzz on discovery, talk and pause, clamped to the 20-40 ms the
	# milestone names. The VIBRATE line is the contract the harness greps; the physical
	# buzz is a human check, recorded as an M15 pairing item like the real controller.
	if not bool(SaveService.setting("haptics")):
		return
	var m := clampi(ms, 20, 40)
	Input.vibrate_handheld(m)
	print("VIBRATE ms=%d reason=%s" % [m, reason])


func set_paused(on: bool) -> void:
	## The pause panel's engine half. The clock freezes in _process (this sets the flag),
	## the audio bus goes silent, and the save happens the moment the panel opens, not when
	## it closes - "paused" that can still lose the last minute is not pause.
	if _paused == on:
		return
	_paused = on
	# M9: the mute goes through the director, which ORs the pause with the PLAYER's mute
	# setting. The old direct set_bus_mute(false) here silently un-muted a player who had
	# muted the island from the settings sheet and then paused; the AUDIO pause=/why= lines
	# are the proof, and pause=1 is logged before the save line (the gate greps both).
	var ad := get_node_or_null("/root/AudioDir")
	if ad != null:
		ad.set_pause_mute(on)
	else:
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), on)
	if on:
		SaveService.save_now()
		_pause_saves += 1
		print("PAUSE open=1 saved=%d pos=%s hour=%.2f" % [
			_pause_saves, str(player.global_position),
			_hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS)])
		_vibrate("pause", 25)
	else:
		print("PAUSE resumed=1 hour=%.2f" % _hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS))


func quit_to_title() -> void:
	## The pause panel's last row. Save first, then hand the process back to the title:
	## CONTINUE there reads the same lane, so acceptance can prove the next WORLD READY
	## lands on this exact position.
	SaveService.save_now()
	print("PAUSE quit saved=1 player=%s hour=%.2f" % [
		str(player.global_position),
		_hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS)])
	var ad := get_node_or_null("/root/AudioDir")
	if ad != null:
		ad.set_pause_mute(false)   # M9: same OR-ed path as resume, never a silent un-mute
	else:
		AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), false)
	_paused = false
	get_tree().change_scene_to_file("res://scenes/title.tscn")


func _pq_step(delta: float) -> void:
	_pq_t -= delta
	if _pq_t > 0.0:
		return
	if not _pq_opened:
		_pq_opened = true
		_pq_t = 4.0   # long real-time gap: if the clock were NOT frozen, hour would move
		ui.open_pause()
	else:
		_pq_t = -1.0
		quit_to_title()


func _process(delta: float) -> void:
	if _paused:
		# M7 pause: the world clock, the day cycle and every ambient beat stop here. The UI
		# CanvasLayer keeps processing through its own _process, which is what makes the
		# pause panel's buttons live while everything behind it holds still. The capture
		# countdown stays alive so --pauseopen --shot still photographs the real pause.
		if _shot_at > 0.0:
			_shot_at -= delta
			if _shot_at <= 0.0:
				_take_shot()
		if _pq_t > 0.0:
			_pq_step(delta)
		return
	if _stam_pin >= 0.0:
		player.stamina = _stam_pin
	if _pq_t > 0.0:
		_pq_step(delta)
	_feeltest_step(delta)
	_runwalk_step(delta)
	_tt_step(delta)
	_vramreport_step(delta)
	if _dev_hour > 0.0:
		# Pin, do not just seed. The clock reaches the frame through more than one path, so
		# a one-shot override in _ready was gone by the time the device rendered anything -
		# that is how several "night" tablet captures turned out to be daytime frames.
		world_time = (_dev_hour - 8.0) / 24.0 * Island.DAY_SECONDS
		if not _dev_clock_shown:
			# Loud, single, unambiguous line for the device gate: WORLD READY legitimately
			# prints the *restored* clock, because it runs before the pin, and a gate that
			# greps for "hour=" generally will pick up that one instead and report a false
			# failure (it did).
			_dev_clock_shown = true
			print("CLOCK pinned hour=%.2f" % _hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS))
	else:
		world_time += delta
	water_mat.set_shader_parameter("t", world_time)
	star_mat.set_shader_parameter("time", world_time)
	if _dev_print and _star_alpha > 0.01 and Engine.get_frames_drawn() % 60 == 0:
		# Exact count behind the "100+ stars in the night frame" gate; pixels alone cannot
		# count faint points reliably, the frustum can.
		print("STARS inview=%d total=%d hour=%.2f" % [_stars_in_view(), STAR_COUNT,
				_hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS)])
	if blades != null:
		blades.rotate_z(1.1 * delta)
	for s in spinners:
		if s.visible:
			s.rotate_y(1.4 * delta * motion_k)
			s.position.y = float(s.get_meta("y0")) + 0.14 * sin(world_time * 2.0 + float(s.get_meta("ph")))
	# Find pillars are a near-field language: they stand while "here, this one" is true and go
	# out when it is not, which is what stops a hillside reading as a wall of identical pings.
	# The count is printed so a frame review argues with a number, not an impression.
	var near_shafts := 0
	for fid in shafts:
		var sh: Node3D = shafts[fid]
		var want: bool = player.global_position.distance_squared_to(sh.global_position) < SHAFT_NEAR * SHAFT_NEAR
		if sh.visible != want:
			sh.visible = want
		if want:
			near_shafts += 1
	if _dev_print and Engine.get_frames_drawn() % 150 == 0:
		print("MARK near=%d of=%d r=%.0f" % [near_shafts, shafts.size(), SHAFT_NEAR])
	if not _collects.is_empty():
		var keep: Array = []
		for c in _collects:
			c["t"] = float(c["t"]) + delta
			var k: float = float(c["t"]) / 0.62
			var n: Node3D = c["n"]
			if k >= 1.0:
				n.visible = false
				n.scale = Vector3.ONE
				n.position.y = float(n.get_meta("y0"))
				continue
			n.scale = Vector3.ONE * (1.0 + 0.9 * sin(k * PI))
			n.position.y = float(n.get_meta("y0")) + 1.25 * k
			keep.append(c)
		_collects = keep
	_update_daylight()
	if _dev_aim_moon:
		# Sit slightly below the moon so a night frame keeps the horizon glow in shot too.
		# hold() first: without it the rig's idle auto-level drags the moon back out of
		# frame a few seconds after launch, which is exactly when the check screenshots.
		rig.hold()
		rig.face_dir(moon_dir.lerp(Vector3(moon_dir.x, 0.0, moon_dir.z).normalized(), 0.38))
		if Engine.get_frames_drawn() % 90 == 0:
			print("AIM moon=%s sun=%s pitch=%.2f yaw=%.2f fwd=%s" % [str(moon_dir), str(sun_dir_v),
					rig.pitch, rig.yaw, str(-rig.cam.global_transform.basis.z)])
	player.in_water = player.global_position.y < 0.35
	_update_aurora(delta)
	# The lamp lights itself when the ground goes dark - dusk, deep water, or under a roof of rock.
	# A touch switch competing with the joystick was the wrong trade on a screen this size.
	player.set_lantern_lit(_lantern_wanted())
	if player.blocked_deep and _deep_hint <= 0.0:
		_deep_hint = 14.0
		ui.show_toast(tr("hint.wade_deep"))
	_deep_hint = maxf(0.0, _deep_hint - delta)
	for k in _need_hint.keys():
		_need_hint[k] = maxf(0.0, float(_need_hint[k]) - delta)
	player.cam_yaw = rig.get_yaw()
	rig.target = player.global_position
	if not is_inf(_dev_face.x):
		# Pinned heading for matched device frames. face_dir takes pitch from the target's
		# elevation, and a level target would tilt the view slightly up, so the calm gameplay
		# pitch goes back: the character stays low in frame and the shot is what a player
		# would really see standing there. The line is printed so a before/after pair can be
		# proven to share one heading rather than trusted to have one.
		rig.hold()
		rig.face_dir(_dev_face - player.global_position)
		rig.pitch = 0.30
		if Engine.get_frames_drawn() % 90 == 0:
			print("FACE at=%s yaw=%.3f pitch=%.2f player=%s" % [
				str(_dev_face), rig.yaw, rig.pitch, str(player.global_position)])

	if _dev_pose != "":
		# Dev-only evidence rig: hold the gameplay camera at one fixed three-quarter
		# angle with the character centred, so all seven pose frames share a viewpoint
		# and the face still catches the sun. The rig, not a second camera, so the
		# frame is framed exactly as a player sees it (wall pullback included).
		# --posecloseup with it pulls that rig to portrait distance (face, scarf, hat,
		# rim light) - the M14c resident close-up through the shipped camera.
		rig.hold()
		var pry := 2.45
		rig.yaw = pry
		rig.pitch = 0.10 if _dev_closeup else 0.30
		rig.dist = 2.2 if _dev_closeup else 7.6
		rig.target = player.global_position
		var cam_dir := Basis(Vector3.UP, pry + 0.5) * Vector3(0, 0, 1)
		player.set_pose_facing(player.global_position + cam_dir * 10.0)
		if Engine.get_frames_drawn() % 90 == 0:
			print("POSEFRAME pose=%s closeup=%d yaw=%.2f pitch=%.2f player=%s" % [
				_dev_pose, 1 if _dev_closeup else 0, rig.yaw, rig.pitch,
				str(player.global_position)])

	if _dev_tp > 0.0:
		# Held for most of a second: the restored save position lands after _ready, so a
		# one-frame teleport can be overwritten by it.
		_dev_tp -= delta
		if _dev_npc >= 0 and _dev_npc < residents.size():
			var rp: Vector3 = residents[_dev_npc].node.global_position
			player.global_position = rp + Vector3(0.0, 0.0, 2.4)
			rig.face_dir((rp - player.global_position))
			if _dev_closeup:
				# Portrait distance through the same gameplay rig, aimed at the resident:
				# face, hat and wardrobe read the way they do when a thumb walks up.
				rig.pitch = 0.10
				rig.dist = 2.2
		elif _dev_at_anchor != "" and anchors.has(_dev_at_anchor):
			var ap: Vector3 = anchors[_dev_at_anchor]
			player.global_position = ap + Vector3(0.0, 0.6, 0.0)
			print("DEVAT %s=%s" % [_dev_at_anchor, str(ap)])
	if _dev_closeup and _dev_pose == "" and _dev_tp <= 0.0 and is_inf(_dev_face.x) \
		and _dev_npc >= 0 and _dev_npc < residents.size():
		# The earshot staging above lasts under a second; the shot fires later, so the
		# portrait pull has to survive the staging window. And the target has to change:
		# a rig held 2.2 m behind the player photographs the player's hat, not the face
		# rank 4 is about. The rig orbits the RESIDENT instead, on the far side of the
		# conversation, looking back along the line the two stand on - so the frame is
		# the resident's face at portrait distance through the shipped rig, with the
		# player off the near side of the camera rather than in the way.
		rig.hold()
		var node: Node3D = residents[_dev_npc].node
		var rp: Vector3 = node.global_position
		# The residents turn to face their next post as they wander, so the shot has to
		# turn the subject to the camera itself: this is the pose a conversation puts
		# them in anyway (the proximity rule stops them beside the player).
		node.rotation.y = atan2(player.global_position.x - rp.x, player.global_position.z - rp.z)
		# face_dir aims the camera ALONG its argument and parks the rig opposite, so
		# pointing AT the resident puts the camera between the two, an arm's length in
		# front of the player - the over-the-shoulder shot a conversation actually gets,
		# with the resident's face centred and the player's head low in the foreground.
		rig.face_dir(rp - player.global_position)
		# The rig adds its own +1.5 anchor lift on top of target, and parks the camera
		# dist*cos(pitch) out at anchor.y + dist*sin(pitch) + 1.2: aiming "head height"
		# put the camera 4.7 m up looking at the sky above the resident. Dropping the
		# orbit target below the feet lands the aim point on the chest instead, which
		# frames the face with the default calm pitch.
		rig.pitch = 0.25
		rig.dist = 2.2
		rig.target = rp - Vector3(0.0, 0.9, 0.0)
	if _dev_travel_dest != "" and not _dev_travel_done:
		# Dev only, end to end: stand the player at a found table, then let the atlas's own
		# travel button do the walking. The handler a thumb would press is the one that moves
		# the player, and the gate reads TRAVEL / ATPOS off the log.
		_dev_travel_t -= delta
		var from_id := _pick_travel_from()
		if from_id != "" and anchors.has(from_id):
			var ta: Vector3 = anchors[from_id]
			if Vector2(player.global_position.x - ta.x, player.global_position.z - ta.z).length() > 1.5:
				player.global_position = ta + Vector3(0.0, 0.4, 0.0)
				print("TRAVELDEV at from=%s pos=%s" % [from_id, str(player.global_position)])
		if _dev_travel_t <= 0.0:
			_dev_travel_done = true
			var dest := _dev_travel_dest
			_dev_travel_dest = ""
			ui.open_atlas()
			ui.refresh_travel(true)
			ui.atlas_travel(dest)
	if _dev_atlas:
		_dev_atlas_run(delta)
	if _dev_deep > 0.0:
		# Held the same way as the other dev teleports. This one deliberately skips snap_to_land,
		# because the point is to be standing where no shore would put you: under the surface.
		_dev_deep -= delta
		player.global_position = Vector3(0.0, -1.2, 150.0)
		if Engine.get_frames_drawn() % 10 == 0:
			print("DEVDEEP rem=%.2f pos=%s depth=%.2f swim=%d blocked=%d can_swim=%d" % [
				_dev_deep, str(player.global_position), Island.depth(0.0, 150.0),
				int(player.swimming), int(player.blocked_deep), int(player.can_swim)])
	_update_residents(delta)
	_update_ritual(delta)
	_onboard_step(delta)
	_obdemo_step(delta)
	_update_warmth(delta)
	_update_gull(delta)
	_warmthtest_step(delta)
	_lettertest_step(delta)
	_update_region()
	# M9: the mix runs every frame the world runs (a pause returns early above, which is
	# the pause contract: no music fade and no footsteps while the panel is up).
	# Selftest last: it teleports and synthesises the stick, so it must observe the same
	# frame's resident/proximity/water updates rather than race them.
	_audio_step(delta)
	_audio_selftest_step(delta)
	if _dev_talk and talk_res != null:
		_dev_talk = false
		on_talk_pressed()

	# Rabbits wander; proximity discovers them.
	for c in creature_nodes:
		var t2 := world_time * 0.22 + float(c.phase)
		var want: Vector3 = c.center + Vector3(cos(t2), 0.0, sin(t2 * 1.3)) * 9.0
		if Island.height(want.x, want.z) < 1.0:
			want = c.center
		var node: Node3D = c.node
		var np := node.position.lerp(want, 1.2 * delta)
		np.y = maxf(Island.height(np.x, np.z), 0.0) + 0.02
		node.position = np
		if not SaveService.is_found(String(c.id)) and player.global_position.distance_to(np) < 3.0:
			_on_content_body(player, String(c.id))

	# The map fills by walking.
	_stamp_t -= delta
	if _stamp_t <= 0.0:
		_stamp_t = 0.15
		Atlas.reveal_world(player.global_position.x, player.global_position.z, 26.0)

	if _done and beam_pivot != null:
		beam_pivot.rotate_y(0.5 * delta * motion_k)

	# Dev: --shot captures one frame after load; PERF lines feed device benchmarks.
	_drift(clouds_a, 1.5, 460.0)
	_drift(clouds_b, 0.7, 620.0)
	_update_birds()

	if _shot_at > 0.0:
		_shot_at -= delta
		if _shot_at <= 0.0:
			_take_shot()
	_perf_t += delta
	if _demo_t > 0.0:
		_demo_t -= delta
	elif _demo_on:
		_run_demo()
	if _perf_t >= 2.0:
		_perf_t = 0.0
		var pp := player.global_position
		if _dev_print:
			print("PERF fps=%d draw=%d prim=%d vram=%.1f found=%d pos=%.0f,%.0f,%.0f stam=%d climb=%d glide=%d" % [
			Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			SaveService.found_count(), pp.x, pp.y, pp.z,
			int(player.stamina), 1 if player.climbing else 0, 1 if player.gliding else 0,
		])


## Dev walk-through of the new traversal, so it can be tested head of any manual play:
## climb a cliff face, then glide off the peak. Prints DEMO_* lines for the test to assert on.
func _run_demo() -> void:
	_demo_hold -= get_process_delta_time()
	if _demo_phase == 0 and _demo_hold <= 0.0:
		_demo_phase = 1
		_demo_hold = 5.0
		var c := _find_cliff()
		if c == Vector3.ZERO:
			print("DEMOFAIL no cliff found")
			_demo_on = false
			return
		player.global_position = c
		player.velocity = Vector3.ZERO
		_demo_y0 = c.y
		print("DEMO climb start at=%s" % str(c))
	if _demo_phase == 1:
		var aim := (Vector3(-90.0, 0.0, -95.0) - player.global_position).normalized()
		_demo_push(aim)
		player.ui_jump = true
		if _demo_hold <= 0.0:
			print("DEMO climb y0=%.1f y1=%.1f climbing=%s" % [_demo_y0, player.global_position.y, str(player.climbing)])
			_demo_phase = 2
			_demo_hold = 5.0
			player.global_position = Vector3(0.0, 34.0, 0.0)
			player.velocity = Vector3.ZERO
			_demo_y0 = 34.0
			print("DEMO glide start at=%s" % str(player.global_position))
	elif _demo_phase == 2:
		_demo_push(Vector3(0.0, 0.0, 1.0))
		player.ui_jump = true
		if _demo_hold <= 0.0:
			var rate := (_demo_y0 - player.global_position.y) / 5.0
			print("DEMO glide y0=%.1f y1=%.1f rate=%.2f gliding=%s" % [_demo_y0, player.global_position.y, rate, str(player.gliding)])
			print("DEMO DONE")
			_demo_phase = 0
			_demo_on = false
			player.ui_jump = false
			player.ui_move = Vector2.ZERO


func _demo_push(world_dir: Vector3) -> void:
	var v := Basis(Vector3.UP, -player.cam_yaw) * world_dir
	player.ui_move = Vector2(v.x, v.z).limit_length(1.0)


func _find_cliff() -> Vector3:
	for i in 500:
		var a := float(i) * 2.399963
		for rr in [24.0, 29.0, 34.0, 39.0, 44.0]:
			var x := -90.0 + cos(a) * float(rr)
			var z := -95.0 + sin(a) * float(rr)
			var h := Island.height(x, z)
			if h > 3.0 and h < 11.0 and Island.slope(x, z) > 0.95:
				return Vector3(x, h + 0.4, z)
	return Vector3.ZERO


func _take_shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("SHOTFAIL no image")
		return
	var path := ProjectSettings.globalize_path("user://shot.png")
	var err := img.save_png(path)
	print("SHOTSAVED %s err=%d" % [path, err])


## Clouds wrap around a band instead of snapping, so the sky drifts forever.
func _drift(layer: MultiMeshInstance3D, speed: float, span: float) -> void:
	if layer == null:
		return
	var data: Array = layer.get_meta("data")
	var mm := layer.multimesh
	for i in data.size():
		var d: Dictionary = data[i]
		var x := fmod(float(d.x) + world_time * speed + span, span * 2.0) - span
		var b := Basis(Vector3.UP, float(d.yaw)).scaled(Vector3(float(d.s), float(d.s) * 0.46, float(d.s) * 1.35))
		mm.set_instance_transform(i, Transform3D(b, Vector3(x, float(d.y), float(d.z))))


func _update_birds() -> void:
	if birds == null:
		return
	# Ambient loops run on their own clock so reduced motion can stop the loop without
	# touching the day cycle, physics or anything the player drives.
	bird_t += get_process_delta_time() * motion_k
	var visible_now := day_k > 0.35
	birds.visible = visible_now
	if not visible_now:
		return
	var mm := birds.multimesh
	for i in bird_paths.size():
		var d: Dictionary = bird_paths[i]
		var a := bird_t * float(d.sp) + float(d.ph)
		var p: Vector3 = d.c
		p += Vector3(cos(a), 0.0, sin(a)) * float(d.r)
		p.y += sin(a * 2.6) * 1.6
		var flap := sin(bird_t * 6.5 + float(d.ph)) * 0.5
		var b := Basis(Vector3.UP, -a).rotated(Vector3(0.0, 0.0, 1.0), flap)
		mm.set_instance_transform(i, Transform3D(b, p))


## Dev switches come from the command line. On Android the launcher cannot pass user args
## and Android 16 also refuses `am start` for the (non-exported) Godot activity, so a debug
## build additionally reads them from user://dev_args.txt, pushed with
## `adb shell run-as <pkg> sh -c 'echo "--hour 24.0" > files/dev_args.txt'`. That is what
## lets a device check pin the clock instead of waiting out the 480 s day cycle.
func _dev_args() -> PackedStringArray:
	var args := PackedStringArray(OS.get_cmdline_user_args())
	if OS.is_debug_build() and FileAccess.file_exists("user://dev_args.txt"):
		var f := FileAccess.open("user://dev_args.txt", FileAccess.READ)
		if f != null:
			# split_words(): String.split() with no delimiter yields characters, and its
			# third argument is maxsplit, not case sensitivity - both burned here.
			var txt := f.get_as_text().replace("\n", " ").replace("\t", " ")
			for tok in txt.split(" "):
				if String(tok).strip_edges() != "":
					args.append(String(tok).strip_edges())
			print("DEVARGS ", str(args))
	return args


func _stars_in_view() -> int:
	## How many star points fall inside the camera's view cone. Deliberately not
	## Camera3D.is_position_in_frustum(): on the tablet that returned false for every point
	## and reported 0 stars in a sky full of them, and a gate that can silently collapse to
	## zero is worthless. Cone on the vertical FOV, padded by the aspect so corners count.
	var cam := get_viewport().get_camera_3d()
	# Count nothing unless the star mesh is actually in the scene and drawn. A CPU-side list
	# of intended star directions is not evidence of stars on screen: the last device run
	# reported 593 of them while the mesh was never added, and the gate passed anyway.
	if cam == null or _star_dirs.is_empty() or stars == null or not stars.visible:
		return 0
	var fwd := -cam.global_transform.basis.z.normalized()
	var vp := get_viewport()
	var vs := vp.get_visible_rect().size if vp != null else Vector2(16.0, 9.0)
	var half := deg_to_rad(cam.fov * 0.5) * maxf(1.0, float(vs.x) / maxf(1.0, float(vs.y)))
	var lim := cos(minf(half, PI * 0.49))
	var n := 0
	for d in _star_dirs:
		if d.dot(fwd) >= lim:
			n += 1
	return n

func _hour_of(frac: float) -> float:
	return 8.0 + frac * 24.0


func _update_daylight() -> void:
	var frac := fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS
	if frac < _prev_frac:
		day += 1
		SaveService.request_save()
		# M11: one day, one roll. The dawn hook is THIS branch and nothing else: the
		# rituals reset here or not at all, so the clock the HUD shows is the only day
		# counter in the game (docs/SLICE-OF-LIFE.md).
		_ritual_dawn()
	_prev_frac = frac
	var hour := _hour_of(frac)
	var elev := sin(TAU * (hour - 6.0) / 24.0)
	day_k = clampf((elev + 0.10) / 0.35, 0.0, 1.0)

	sun.rotation_degrees = Vector3(-rad_to_deg(asin(clampf(elev, -1.0, 1.0))), 30.0 - 60.0 * frac, 0.0)
	# Night is moonlit, not black: a cozy game has to stay readable after dark.
	# A real golden hour needs the low sun to LAND, and it did not: at hour 17.50 the key measured
	# 1.08 against an ambient of 0.68, so the ground stayed a neutral sheet under a gold sky and a
	# frame review put it exactly right - "the warm sunset key still isn't landing". The sun now
	# peaks in the golden window instead of at noon (up to +25%) and the sky fill steps back for it
	# (up to -18%). Both are driven by the sunset term that already exists, so nothing new is
	# tracked, and noon and midnight are untouched because the term is zero at both.
	sun.light_energy = lerpf(0.55, 1.35, day_k)
	sun.light_color = Color(0.60, 0.72, 1.0).lerp(Color(1.0, 0.94, 0.83), day_k)

	# Warm highlights, cool sky fill (ART-DIRECTION pillar 1). The day horizon used to be a cold
	# 0.82/0.88/0.94 that matched the sea and the clouds so closely that land, water and sky
	# merged into one washed sheet; cream against a deeper sky blue puts the horizon back.
	# Authored in LINEAR, which is the trap: the harbour pass wrote the day horizon as
	# (0.94, 0.85, 0.70) meaning "warm cream", but 0.94 linear *is* white, and filmic renders the
	# whole lower dome - and the far sea, which reflects sky_col - as a sheet. That is the blowout
	# the day gate caught (94.9% of the sky box clipping), not the sun and not the grade. These are
	# real pastels now: cream that still reads brighter than a blue that actually reads blue.
	# Deepened at Phase 2 row 2's exit and then given back (0.16, 0.34, 0.62 -> 0.138, 0.29, 0.53 -> back).
	# It was pulled forward to repair the day gate after the vignette was measured out: at the narrower FOV
	# the gate's frame-relative zenith box sat on a creamier slice of the dome and the ramp read 0.99
	# against its 1.00 floor. Measured leverage of this endpoint on that box: 0.8627 -> 0.8590, about
	# 0.4%, because the box sits low in the dome where the horizon cream still dominates. So the endpoint
	# is not the lever, and the box's problem is the FOV, not the palette: the FOV went back instead. Row 3
	# still owes a genuinely deeper noon zenith; this records that this one-number attempt is not it.
	var top := Color(0.030, 0.055, 0.135).lerp(Color(0.16, 0.34, 0.62), day_k)
	var horiz := Color(0.085, 0.135, 0.255).lerp(Color(0.72, 0.62, 0.47), day_k)
	# Noon only: deepen the zenith toward itself so the dome carries three readable values - zenith,
	# mid, horizon - instead of one cream sheet. day_k weights it, so dusk and night keep their ramps.
	if zenith_deepen > 0.0:
		top = top.lerp(top * 0.62, zenith_deepen * day_k)
	# The golden window widened: the old one was centred on elevation 0.10 and only 0.20 wide,
	# which at a 24-hour clock is barely 80 minutes. Measured at 18.90 the term was already zero,
	# so dusk arrived with no warmth in it at all.
	var sunset := clampf(1.0 - absf(elev - 0.06) / 0.26, 0.0, 1.0)
	horiz = horiz.lerp(Color(0.99, 0.56, 0.31), sunset * 0.72)
	sun.light_color = sun.light_color.lerp(Color(1.0, 0.62, 0.40), clampf(sunset * 0.85, 0.0, 1.0))
	sun.light_energy *= 1.0 + sunset * 0.25

	# The sky is ours now, so the palette is pushed into the shader instead of onto a
	# ProceduralSkyMaterial. `to_sun` drives both discs as well, so they can never drift
	# away from the light they belong to.
	var to_sun := -sun.global_transform.basis.y
	sun_dir_v = to_sun
	var moon_d := (-to_sun + Vector3(0.0, 0.55, 0.0)).normalized()
	moon_dir = moon_d
	var star_a := clampf(1.0 - day_k * 1.25, 0.0, 1.0)
	sky_mat.set_shader_parameter("top_col", top)
	sky_mat.set_shader_parameter("horiz_col", horiz)
	sky_mat.set_shader_parameter("ground_col", horiz.darkened(0.45))
	sky_mat.set_shader_parameter("sun_col", sun.light_color)
	sky_mat.set_shader_parameter("sun_dir", to_sun)
	sky_mat.set_shader_parameter("moon_dir", moon_d)
	sky_mat.set_shader_parameter("day_k", day_k)
	sky_mat.set_shader_parameter("moon_k", star_a)
	sky_mat.set_shader_parameter("sky_ramp_exp", sky_ramp_exp)
	sky_mat.set_shader_parameter("glow_k", lerpf(1.45, 0.22, day_k) + sunset * 0.30)
	sky_mat.set_shader_parameter("glow_col", Color(0.20, 0.30, 0.50).lerp(Color(0.62, 0.58, 0.50), day_k).lerp(Color(0.95, 0.52, 0.30), sunset * 0.75))
	sky_mat.set_shader_parameter("mw_k", clampf(1.0 - day_k * 1.5, 0.0, 1.0) * 0.45)
	# Haze, not fog-on-everything: the air near the horizon has to read BRIGHTER than the sky
	# above it, which is both how distance actually looks and the only stable way to keep the day
	# ramp the gate measures (horizon band vs zenith band) honest. The cream horizon on its own put
	# the sky band about 5% over the distant ground, which read as a flat white wall to the horizon.
	# Scaled by day_k so night keeps its navy air.
	# M14b rank 1: at noon that same cream is also what the distant sea fogs toward, and the review
	# frame showed the sea washing into the sky. sea_sep pulls the FOG colour (not the sky, not the
	# far-sea board, which keeps tracking horiz) toward a cool teal still inside the palette, weighted
	# by day_k so dusk's orange and night's navy keep their own air. The gate's day-ramp legs sample
	# SKY rows above the horizon, so they are untouched by a fog-colour change.
	var fog_col := horiz.lerp(Color(0.42, 0.66, 0.68), sea_sep * day_k)
	env.fog_light_color = fog_col
	# Atmospheric depth, and it is the honest way to lift the horizon band: cream haze on distant
	# ground and sea, measured at 38% of the way to the haze colour at 300 m, ~5% on the ground a
	# player is standing on. The sky itself is untouched (fog_sky_affect is 0), so this separates
	# the near from the far instead of darkening the whole island to move a ratio.
	env.fog_density = lerpf(0.0026, 0.0018, day_k)
	# Night is moonlit, not black, so the floor stays generous; but at golden hour the sky fill used
	# to wash out the only interesting light in the scene, so it makes room for the low sun.
	# The harbour pass cut noon sky fill from 0.92 to 0.72 to make the low sun land, and that
	# also darkened every evenly-lit surface - the distant ground included - while the sky and
	# cloud decks, both unshaded, did not move at all. Measured consequence: at noon the sky band
	# sat 6% over the ground band, which the day gate reads as an inverted sky ramp. Filling back
	# to 0.84 keeps the golden-hour term (which scales ambient down separately) and leaves night at
	# its own value, so the key still lands and the ground stops sinking under the sky.
	env.ambient_light_energy = lerpf(0.60, 0.72, day_k) * (1.0 - sunset * 0.18)
	water_mat.set_shader_parameter("day_k", day_k)
	water_mat.set_shader_parameter("sky_col", Vector3(horiz.r, horiz.g, horiz.b))
	water_far_mat.set_shader_parameter("day_k", day_k)
	water_far_mat.set_shader_parameter("sky_col", Vector3(horiz.r, horiz.g, horiz.b))
	for L in lamps:
		L.light_energy = lerpf(1.8, 0.0, day_k)
	if fireflies != null:
		fireflies.emitting = day_k < 0.35
	# Sky dressing follows the sun: discs ride the light direction, stars fade in behind it.
	if sun_disc != null:
		# Left hidden on purpose (see _build_sky); the sky shader owns both discs.
		sun_disc.visible = false
		moon_disc.visible = false
	star_mat.set_shader_parameter("star_alpha", star_a)
	_star_alpha = star_a
	stars.visible = star_a > 0.01
	stars.global_position = player.global_position
	if moon_light != null:
		moon_light.global_transform.basis = Basis.looking_at(-moon_d, Vector3.UP)
		moon_light.light_energy = 0.62 * star_a
	# The cloud puffs are shaded toward their key light, and the shader wants that
	# direction in view space because that is the space NORMAL lives in.
	var vb := Basis.IDENTITY
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		vb = cam.global_transform.basis.transposed()
	# Once the sun is down there is nothing left to light the cloud puffs, so they carry
	# their own moonlight or the night sky goes completely empty above the player.
	for cm in cloud_mats:
		cm.set_shader_parameter("day_k", day_k)
		cm.set_shader_parameter("sunset_k", sunset)
		cm.set_shader_parameter("time", world_time)
		cm.set_shader_parameter("moon_k", star_a)
		cm.set_shader_parameter("sun_v", vb * to_sun)
		cm.set_shader_parameter("moon_v", vb * moon_d)
		cm.set_shader_parameter("moon_hole", 0.94 * star_a)
	for G in glow_mats:
		G.emission_energy_multiplier = lerpf(3.6, 0.3, day_k)
	if camp_light != null:
		var flicker := 0.86 + 0.14 * sin(world_time * 9.3) * sin(world_time * 4.1)
		camp_light.light_energy = lerpf(1.7, 0.0, day_k) * flicker
		if camp_flame != null:
			var fs := lerpf(1.0, 0.25, day_k) * flicker
			camp_flame.scale = Vector3(fs, fs * 1.15, fs)
	if ui != null:  # null only inside the --vramreport free phase; real runs always have a HUD
		ui.set_clock(day, hour)


func _unhandled_input(ev: InputEvent) -> void:
	if OS.has_feature("editor") and ev is InputEventKey and ev.pressed and ev.keycode == KEY_F5:
		SaveService.save_now()
		print("SAVED")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		SaveService.save_now()


## Five named regulars stand on the harbor. They are built from the same primitives as the
## rest of the island's props so they match the existing look, they take the sun and the
## moon light like anything else, and each carries a small warm mark until you have met them.
func _build_residents() -> void:
	residents.clear()
	var i := 0
	for r in Island.RESIDENTS:
		var p := Island.snap_to_land(float(r.x), float(r.z), 1.4, 22.0)
		if is_inf(p.x):
			push_warning("resident %s has no ground; skipped" % String(r.id))
			continue
		# M12: the schedule. Every resident owns one standable point per bucket, snapped
		# once at build (never per frame), and each has to stand in the resident's own
		# region - the validator repeats the same bars offline from the data.
		var pts := {}
		for slot in ["day", "dusk", "night"]:
			var slot_arr: Array = (r.get("sched", {}) as Dictionary).get(slot, [r.x, r.z])
			var sp := Island.snap_to_land(float(slot_arr[0]), float(slot_arr[1]), 1.4, 22.0)
			pts[slot] = p if is_inf(sp.x) else sp
		var bucket := _sched_bucket()
		var start: Vector3 = pts.get(bucket, p)
		var n := _make_villager(r)
		n.position = start
		add_child(n)
		residents.append({node = n, res = r, y0 = start.y, phase = _rng.randf() * TAU,
			mark = n.get_meta("mark"), met = SaveService.is_met(String(r.id)),
			sched = pts, tgt = start, ty = start.y})
		# A resident you have already met belongs on the atlas: same marks the
		# discoverables raise, so the map answers "who lives where" after the fact.
		if SaveService.is_met(String(r.id)):
			Atlas.register_landmark(String(r.id), start.x, start.z, String(r.name),
				String(r.get("region", "isle")))
		# The mark means "there is something going on with this person": it stays lit while they
		# are unmet and while they still have a story step outstanding.
		if SaveService.is_met(String(r.id)) and _pending_step(String(r.id)) == "":
			residents.back().mark.visible = false
		i += 1
	var ids: Array[String] = []
	for e in residents:
		ids.append(String(e.res.id))
	print("NPCS built=%d ids=%s" % [i, ",".join(ids)])
	var pending := 0
	var stories := 0
	for r in Island.RESIDENTS:
		if (r.get("steps", []) as Array).size() > 0:
			stories += 1
		if _pending_step(String(r.id)) != "":
			pending += 1
	print("STORIES residents=%d with_story=%d pending=%d keepsakes=%d" % [
		Island.RESIDENTS.size(), stories, pending, _keepsakes])


## M14c rank 4: the mannequin became a person. Rounded proportions (a flared tunic cone
## instead of a straight cup, shoulder spheres, sculpted boot cuffs), a simple friendly
## face - two oval eye beads and a cheek tint, placed on the head's own front (+Z, the way
## _update_residents turns them), never anime eyes - and a mix-and-match wardrobe picked
## deterministically from the resident id, so the 14 residents carry hats, hoods, aprons
## and vests in combinations that never repeat a look by accident. The floating yellow
## orb is retired: the "unmet" mark is now a clean proximity cue, a flat warm ring on the
## ground under the resident that fades with distance (see _update_residents). Ids,
## positions, schedules, earshot rules and the meta("mark") key are all unchanged.
func _make_villager(r: Dictionary) -> Node3D:
	var n := Node3D.new()
	var shirt := Color(float(r.shirt[0]), float(r.shirt[1]), float(r.shirt[2]))
	var hat := Color(float(r.hat[0]), float(r.hat[1]), float(r.hat[2]))
	var skin := Color(0.91, 0.76, 0.62)
	var dark := Color(0.22, 0.18, 0.15)
	# A stable 0..1 pick per resident from the id's own characters: no rng, so two boots
	# of the same save draw the same wardrobe, and the gate's frames stay reproducible.
	var seed_i := 0
	for ch in String(r.id).to_utf8_buffer():
		seed_i = (seed_i * 31 + int(ch)) % 9973
	var wardrobe := seed_i % 4
	var leg_dark := Art.mat(dark.darkened(0.04))
	for lx in [-0.15, 0.15]:
		# legs plus a boot cuff: the cuff box is what reads as footwear at gameplay size
		Art.mesh_node(Art.cyl(0.13, 0.15, 0.55, 8), leg_dark,
			Art.xform(Vector3(lx, 0.28, 0.0)), n)
		Art.mesh_node(Art.box(0.20, 0.12, 0.30), Art.mat(dark.darkened(0.15)),
			Art.xform(Vector3(lx, 0.06, 0.04)), n)
	# The tunic: a flared cone-cylinder, wider at the hem than the shoulders, which is the
	# single silhouette change that stops the figure reading as a shop dummy.
	Art.mesh_node(Art.cyl(0.30, 0.46, 0.80, 10), Art.mat(shirt),
		Art.xform(Vector3(0.0, 0.96, 0.0)), n)
	for lx in [-0.40, 0.40]:
		Art.mesh_node(Art.cyl(0.085, 0.085, 0.62, 7), Art.mat(shirt.darkened(0.12)),
			Art.xform(Vector3(lx, 0.98, 0.0), 0.0, 1.0, Vector3(0.0, 0.0, lx * 0.18)), n)
		# shoulder caps round the arm joins off
		Art.mesh_node(Art.sph(0.105, 6, 4), Art.mat(shirt),
			Art.xform(Vector3(lx * 0.92, 1.26, 0.0)), n)
	# Wardrobe, one extra garment per resident from the deterministic pick.
	match wardrobe:
		0:
			# an apron: a lighter panel on the tunic's front
			Art.mesh_node(Art.box(0.42, 0.55, 0.05), Art.mat(shirt.lightened(0.28)),
				Art.xform(Vector3(0.0, 0.85, 0.34)), n)
		1:
			# a vest: two front panels and a back panel over the shoulders
			Art.mesh_node(Art.box(0.60, 0.42, 0.06), Art.mat(hat.lightened(0.10)),
				Art.xform(Vector3(0.0, 1.05, 0.31)), n)
			Art.mesh_node(Art.box(0.60, 0.42, 0.06), Art.mat(hat.lightened(0.10)),
				Art.xform(Vector3(0.0, 1.05, -0.31)), n)
		2:
			# a satchel: a flap at the hip with a strap across the chest
			Art.mesh_node(Art.box(0.26, 0.22, 0.14), Art.mat(Color(0.48, 0.33, 0.20)),
				Art.xform(Vector3(0.36, 0.78, 0.18), -0.5), n)
			Art.mesh_node(Art.box(0.08, 0.62, 0.04), Art.mat(Color(0.40, 0.28, 0.17)),
				Art.xform(Vector3(0.14, 1.06, 0.28), 0.0, 1.0, Vector3(0.0, 0.0, -0.55)), n)
		_:
			# a scarf with a short tail down one shoulder
			Art.mesh_node(Art.cyl(0.30, 0.30, 0.14, 10), Art.mat(hat.lightened(0.22)),
				Art.xform(Vector3(0.0, 1.33, 0.0)), n)
			Art.mesh_node(Art.box(0.14, 0.40, 0.05), Art.mat(hat.lightened(0.22)),
				Art.xform(Vector3(-0.22, 1.10, 0.22), 0.0, 1.0, Vector3(0.18, 0.0, 0.12)), n)
	Art.mesh_node(Art.sph(0.26, 10, 7), Art.mat(skin), Art.xform(Vector3(0.0, 1.48, 0.0)), n)
	# The face: two oval eye beads angled to face front and a soft cheek tint under each.
	# Two ovals and a tint is the whole ask - the art direction rules out anime eyes.
	for lx in [-0.085, 0.085]:
		Art.mesh_node(Art.sph(0.028, 6, 4), Art.mat(dark),
			Art.xform(Vector3(lx, 1.52, 0.225), 0.0, 1.0, Vector3(0.75, 1.35, 0.6)), n)
		Art.mesh_node(Art.sph(0.045, 6, 4), Art.mat(Color(0.93, 0.62, 0.55)),
			Art.xform(Vector3(lx * 1.5, 1.43, 0.205), 0.0, 1.0, Vector3(1.0, 0.7, 0.45)), n)
	# Headwear: the same four-way pick decides hat or hood; brimmed hats keep the old
	# disc-and-cone read, hoods are a tilted sphere shell.
	if wardrobe == 1:
		Art.mesh_node(Art.sph(0.30, 8, 6), Art.mat(hat),
			Art.xform(Vector3(0.0, 1.54, -0.03), 0.0, 1.0, Vector3(1.05, 0.95, 1.1)), n)
	else:
		Art.mesh_node(Art.cyl(0.42, 0.42, 0.05, 12), Art.mat(hat),
			Art.xform(Vector3(0.0, 1.66, 0.0)), n)
		Art.mesh_node(Art.cone(0.28, 0.34, 10), Art.mat(hat.darkened(0.12)),
			Art.xform(Vector3(0.0, 1.85, 0.0)), n)
	# M14c rank 4: the "you have not met them yet" mark is a ring on the ground, not a
	# lamp in the air. The same meta key, the same visible toggles; _update_residents
	# slides its alpha with the earshot distance instead of bobbing an orb.
	var ring_mat := Art.mat(Color(1.0, 0.88, 0.55), 2.2, Color(1.0, 0.8, 0.4), 0.55)
	var ring := Art.mesh_node(Art.cyl(0.62, 0.62, 0.03, 14), ring_mat,
		Art.xform(Vector3(0.0, 0.035, 0.0)), n, false)
	var mark := Node3D.new()
	mark.add_child(ring)
	n.add_child(mark)
	n.set_meta("mark", mark)
	return n


func _update_residents(delta: float) -> void:
	# M12 schedules: one bucket per reading of the clock. When it turns, every resident
	# gets a new post and starts walking; nobody teleports, and reduced motion stills
	# the walk (posts are reachable on foot in a few seconds at k=1, and the schedule
	# is ambience, never a gate).
	var bucket := _sched_bucket()
	if bucket != _bucket_cur:
		var moved := 0
		for e in residents:
			var pt: Vector3 = (e.sched as Dictionary).get(bucket, e.tgt)
			e.tgt = pt
			e.ty = pt.y
			if not is_equal_approx(e.node.position.x, pt.x) or not is_equal_approx(e.node.position.z, pt.z):
				moved += 1
		if _bucket_cur != "":
			print("SCHEDULE %d bucket=%s->%s moved=%d" % [day, _bucket_cur, bucket, moved])
		_bucket_cur = bucket
	var best = null
	var best_d := 4.2
	for e in residents:
		var node: Node3D = e.node
		var np: Vector3 = node.position
		var tgt: Vector3 = e.tgt
		var flat := Vector2(np.x, np.z)
		var tflat := Vector2(tgt.x, tgt.z)
		if flat.distance_to(tflat) > 0.3:
			var step: Vector2 = (tflat - flat).normalized() * minf(1.6 * motion_k * delta,
				flat.distance_to(tflat))
			np.x += step.x
			np.z += step.y
			node.rotation.y = lerp_angle(node.rotation.y, atan2(step.x, step.y), 6.0 * delta)
		np.y = lerpf(np.y, float(e.ty), 4.0 * delta) + 0.05 * motion_k * sin(world_time * 1.7 + float(e.phase))
		node.position = np
		var d := player.global_position.distance_to(np)
		# M14c rank 4: the unmet mark is the ground ring, and its job is proximity, not
		# position. It breathes wider the further the player is (a "come here" pulse) and
		# tightens as they arrive; visibility itself still belongs to the met state.
		if e.node.has_meta("mark"):
			var mk: Node3D = e.node.get_meta("mark")
			var pulse := 1.0 + 0.18 * motion_k * sin(world_time * 2.2 + float(e.phase)) \
				+ clampf((d - 4.2) * 0.02, 0.0, 0.25)
			mk.scale = Vector3(pulse, 1.0, pulse)
		# Turn to whoever is talking to them; otherwise drift on a slow idle sway.
		if d < 9.0:
			var want := atan2(player.global_position.x - np.x, player.global_position.z - np.z)
			node.rotation.y = lerp_angle(node.rotation.y, want, 3.0 * delta)
		elif flat.distance_to(tflat) <= 0.3:
			node.rotation.y = lerp_angle(node.rotation.y, sin(float(e.phase)) * 0.5, 0.6 * delta * motion_k)
		if d < best_d and not ui.dialogue_open():
			best = e
			best_d = d
	var id := "" if best == null else String(best.res.id)
	if id != near_id and not ui.dialogue_open():
		near_id = id
		if best != null:
			talk_res = best
			print("NPC near %s dist=%.1f" % [id, best_d])
		else:
			talk_res = null
	if ui != null:  # see set_clock note: harness-free phase only
		ui.set_talk(best != null, "" if best == null else tr(String(best.res.name)))
	_schedtest_step(delta)


## The live day bucket for dialogue and schedules: the same clock the HUD shows, with
## the harness override the --schedtest walk uses (-1 = the real clock). Boundaries
## live in Rituals so the validator can test the rotation offline.
func _sched_bucket() -> String:
	if _sched_force >= 0:
		return ["day", "dusk", "night"][_sched_force]
	return Rituals.bucket_of(_hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS))


## Nudge the clock so the bucket lands where the harness asks (0 day, 1 dusk, 2 night).
## The day counter is untouched: this slides within the day, it never rolls it.
func _sched_force_bucket(idx: int) -> void:
	var target_hour: float = [10.0, 17.0, 22.0][idx]
	var frac := fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS
	var cur := _hour_of(frac)
	var dh := target_hour - cur
	if dh < 0.0:
		dh += 24.0
	world_time += dh / 24.0 * Island.DAY_SECONDS
	_sched_force = idx
	# Snapshot where everybody stands BEFORE the walk starts: the measure step counts
	# how far they got from this frame, which is the schedule's whole claim.
	_schedtest_home.clear()
	for e in residents:
		var p: Vector3 = e.node.position
		_schedtest_home[String(e.res.id)] = Vector2(p.x, p.z)
	print("SCHEDULEDTEST force bucket=%s hour=%.1f" % [["day", "dusk", "night"][idx],
		_hour_of(fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS)])


## --schedtest: the scripted desktop walk (roadmap M12: "schedules and dialogue change
## as designed"). Forces each bucket, measures that the residents really walked, opens
## a real conversation at dusk and by day through the shipped TALK handler, and reads
## the journal. Self-verifying: every step prints SCHEDULEDTEST, the last verdicts.
const SCHED_TEST_BEAT := 1.3


func _schedtest_step(delta: float) -> void:
	if not _sched_test:
		return
	if not _sched_test_ready:
		if not is_instance_valid(ui) or ui.rit_btn == null or residents.size() == 0:
			return
		_sched_test_ready = true
		if _sched_test_steps.is_empty():
			_sched_test_steps = PackedStringArray([
				"force.dusk", "talk.dusk", "measure", "force.night", "talk.night",
				"measure", "force.day", "talk.day", "journal", "save", "quit"])
		_sched_test_t = SCHED_TEST_BEAT
	_sched_test_t -= delta
	if _sched_test_t > 0.0:
		return
	_sched_test_t = SCHED_TEST_BEAT
	if _sched_test_i >= _sched_test_steps.size():
		return
	var step := String(_sched_test_steps[_sched_test_i])
	_sched_test_i += 1
	_schedtest_act(step)


func _schedtest_act(step: String) -> void:
	match step:
		"force.dusk":
			_sched_force_bucket(1)
		"force.night":
			_sched_force_bucket(2)
		"force.day":
			_sched_force_bucket(0)
		"measure":
			var moved := 0
			for e in residents:
				var p: Vector3 = e.node.position
				var h: Vector2 = _schedtest_home.get(String(e.res.id), Vector2(INF, INF))
				if h.distance_to(Vector2(p.x, p.z)) > 0.4:
					moved += 1
			var want := residents.size()
			# Everyone leaves a post unless their two slots share a point; two of the
			# fourteen may, so the bar is want-2, not want.
			_schedtest_verdict("measure." + _bucket_cur, moved >= want - 2,
				"SCHEDULEDTEST moved=%d/%d" % [moved, want])
		"talk.dusk":
			_schedtest_talk("dusk")
		"talk.night":
			_schedtest_talk("night")
		"talk.day":
			_schedtest_talk("day")
		"journal":
			ui.open_journal()
			_schedtest_verdict("journal", ui.journal.visible, "SCHEDULEDTEST open=%d" % int(ui.journal.visible))
		"save":
			SaveService.save_now()
			print("SCHEDULEDTEST step=save flushed")
		"quit":
			print("SCHEDULEDTEST done bad=%d verdict=%s" % [
				_schedtest_bad, "PASS" if _schedtest_bad == 0 else "FAIL"])
			_sched_test = false
			get_tree().quit()
		_:
			_schedtest_fail("SCHEDULEDTEST unknown step=%s (known: force.dusk force.night force.day measure talk.dusk talk.night talk.day journal save quit)" % step)


## Open a real conversation with Tamsin through the shipped TALK handler and check
## what she says first: at dusk the bucket line leads, by day the story ask does.
func _schedtest_talk(bucket: String) -> void:
	var entry = null
	for e in residents:
		if String(e.res.id) == "res_tamsin":
			entry = e
	if entry == null:
		_schedtest_fail("SCHEDULEDTEST talk.%s res_tamsin not built" % bucket)
		return
	talk_res = entry
	talk_line = 0
	on_talk_pressed()
	var first := String(talk_lines[0]) if talk_lines.size() > 0 else ""
	var ok := false
	var detail := "SCHEDULEDTEST first=%s" % first
	if bucket == "day":
		var sts: Array = entry.res.get("steps", [])
		var ask0: Array = (sts[0] as Dictionary).get("ask", []) if not sts.is_empty() else []
		ok = ask0.has(first)
	else:
		var blines: Array = (entry.res.get("bucket", {}) as Dictionary).get(bucket, [])
		ok = blines.has(first)
	_schedtest_verdict("talk." + bucket, ok, detail)
	ui.close_dialogue()
	talk_finish = false
	talk_key = ""
	talk_step = {}
	talk_res = null
	near_id = ""


func _schedtest_verdict(what: String, ok: bool, detail: String) -> void:
	if not ok:
		_schedtest_bad += 1
	print("SCHEDULEDTEST step=%s ok=%d %s" % [what, int(ok), detail])


func _schedtest_fail(detail: String) -> void:
	_schedtest_bad += 1
	print("SCHEDULEDTEST FAIL %s" % detail)


func _on_locale_changed() -> void:
	## M3: the language changed mid-run. ui.refresh_locale() repaints the panels it
	## owns; the world re-pushes the surfaces whose strings it resolves here: the
	## found-counter, the atlas region footer, and an open conversation's current line.
	## The clock re-formats itself on the next tick (ui.set_clock runs every frame).
	if ui == null:
		return   # boot: load_game can emit before the HUD exists; first paint reads tr() anyway
	ui.set_counter(SaveService.found_count(), SaveService.total_count())
	if region_now != "":
		ui.set_region_legend(region_now)
	if ui.dialogue_open() and talk_res != null:
		var r = talk_res.res
		ui.open_dialogue(tr(String(r.name)), tr(String(talk_lines[talk_line])),
			talk_line == talk_lines.size() - 1)


## One handler for the TALK/NEXT button, the panel tap and the panel's own button, so there
## is exactly one conversation state machine no matter where the tap came from.
func on_talk_pressed() -> void:
	print("TALK press dlg=%s target=%s" % [str(ui.dialogue_open()),
		"none" if talk_res == null else String(talk_res.res.id)])
	if ui.dialogue_open():
		# M11: the ritual's shared-day line is a one-line dialogue with no resident
		# behind it; NEXT (or the panel tap) simply retires it. Without this guard the
		# advance path below would dereference a null talk_res.
		if talk_res == null:
			ui.close_dialogue()
			_rit_line_open = false
			print("RITUAL line retired")
			return
		# One tap can arrive twice (a screen touch and its synthesised mouse event, or a tap
		# that lands on both the panel and its own button), so lines must not skip. Ticks,
		# not world_time: the --hour dev pin freezes world_time, and the first version of
		# this guard then blocked every advance after the first line on the tablet.
		var now := Time.get_ticks_msec()
		if now - _talk_guard < 300:
			return
		_talk_guard = now
		var r = talk_res.res
		talk_line += 1
		var lines: Array = talk_lines
		if talk_line >= lines.size():
			_finish_talk()
			return
		ui.open_dialogue(tr(String(r.name)), tr(String(lines[talk_line])), talk_line == lines.size() - 1)
		# M9: every advanced line answers with the UI-bus blip, so a conversation has a
		# voice even before the player understands the words.
		var bd := get_node_or_null("/root/AudioDir")
		if bd != null:
			bd.blip()
		print("NPC line %s %d/%d" % [String(r.id), talk_line + 1, lines.size()])
		return
	if talk_res == null:
		return
	talk_line = 0
	var rr = talk_res.res
	var conv := _conversation(rr)
	talk_lines = conv.lines
	talk_key = String(conv.key)
	talk_step = conv.step
	if bool(conv.finish):
		# The ask and the answer arrive in one sitting when the player has already done the work;
		# the reward is handed over when the last line is tapped away, not before.
		talk_finish = true
	else:
		talk_finish = false
	ui.open_dialogue(tr(String(rr.name)), tr(String(talk_lines[0])), talk_lines.size() == 1)
	print("NPC open %s lines=%d step=%s ready=%d" % [
		String(rr.id), talk_lines.size(), talk_key, 1 if talk_finish else 0])
	_vibrate("talk", 25)
	# M10: the explorer gestures while the line is on screen, so a conversation reads
	# as two people talking even at gameplay distance (and --pose talk forces the same
	# arm path for the evidence frame).
	player.show_talk_gesture()


## The lines this conversation will speak, and which step it settles at the end. A resident with a
## story is not a jukebox of greetings: you hear what they want, you go and do it, and coming back
## is what earns the answer. Once every step is done they fall back to their greeting, because
## people do repeat themselves, and the keepsake they gave you is on the shelf in the hut.
## The first story step a resident still has outstanding, as "resident/step", or "" if they are
## finished. The mark over their head reads this, so somebody you still owe is findable at a glance.
func _pending_step(res_id: String) -> String:
	for r in Island.RESIDENTS:
		if String(r.id) != res_id:
			continue
		for st in r.get("steps", []):
			var key := "%s/%s" % [res_id, String(st.id)]
			if not SaveService.step_done(key):
				return key
	return ""


## One small warm object on the shelf in the hut, per keepsake. Shapes cycle so five of them do
## not read as five identical cubes, and the log line carries the text because a screenshot of a
## 20-centimetre box proves nothing on its own.
func _add_keepsake(text: String, restored := false, prov := "") -> void:
	if hut_shelf == null:
		push_warning("keepsake with no shelf; skipped")
		return
	var i := _keepsakes
	var slot := Vector3(-0.84 + float(i % 5) * 0.42, 0.16 + (0.34 if i >= 5 else 0.0), 0.0)
	var warm := Art.mat(Color(0.86, 0.68, 0.40), 0.5, Color(0.35, 0.24, 0.10), 0.2)
	match i % 4:
		0:
			Art.mesh_node(Art.box(0.24, 0.18, 0.24), warm, Art.xform(slot), hut_shelf)
		1:
			Art.mesh_node(Art.cyl(0.11, 0.11, 0.24, 8), warm, Art.xform(slot), hut_shelf)
		2:
			Art.mesh_node(Art.sph(0.13, 8, 6), warm, Art.xform(slot), hut_shelf)
		_:
			Art.mesh_node(Art.cone(0.13, 0.26, 8), warm, Art.xform(slot), hut_shelf)
	_keepsakes += 1
	# M12b: the sheet row is built from the same step the prop came from, so the page
	# cannot list a keepsake the shelf does not carry, or a provenance the giver did not.
	_keepsake_rows.append({"name": text, "prov": prov})
	print("KEEPSAKE %s n=%d text=%s prov=%s" % ["restore" if restored else "add", _keepsakes, tr(text), tr(prov) if prov != "" else "-"])


## Everything the save says was given goes back on the shelf before the first frame, so a
## returning player walks home to a hut that already remembers them.
func _restore_keepsakes() -> void:
	for r in Island.RESIDENTS:
		for st in r.get("steps", []):
			var key := "%s/%s" % [String(r.id), String(st.id)]
			var keeps := String(st.get("keepsake", ""))
			if keeps.strip_edges() != "" and SaveService.flag_on("keepsake:" + key):
				_add_keepsake(keeps, true, String(st.get("provenance", "")))


func _conversation(r: Dictionary) -> Dictionary:
	var step_conv := {}
	for st in r.get("steps", []):
		var key := "%s/%s" % [String(r.id), String(st.id)]
		if SaveService.step_done(key):
			continue
		var lines := PackedStringArray()
		for l in st.get("ask", []):
			lines.append(String(l))
		var ready := _condition_met(String(st.get("condition", "")))
		if ready:
			for l in st.get("reply", []):
				lines.append(String(l))
		step_conv = {"lines": lines, "key": key, "step": st, "finish": ready}
		break
	var greet := PackedStringArray()
	if step_conv.is_empty():
		for l in r.get("lines", []):
			greet.append(String(l))
	if step_conv.is_empty() and greet.is_empty():
		greet.append("...")
	# M12: the hour before the errand. At dusk and night the resident's bucket line
	# leads the conversation (story asks follow it; a finished story is all bucket
	# rotation), while the day bucket keeps the plain greeting and story lines. The
	# index rotates on the day so repeat evenings do not loop one sentence. The LAST
	# line stays whatever it was: a story reply, or the greeting the journal cites.
	var bucket := _sched_bucket()
	var blines: Array = (r.get("bucket", {}) as Dictionary).get(bucket, [])
	if bucket != "day" and not blines.is_empty():
		var lead := String(blines[posmod(day, blines.size())])
		if step_conv.is_empty():
			greet.insert(0, lead)
		else:
			var with_lead := PackedStringArray([lead])
			with_lead.append_array(step_conv.lines as PackedStringArray)
			step_conv.lines = with_lead
	return step_conv if not step_conv.is_empty() else {"lines": greet, "key": "", "step": {}, "finish": false}


## The whole vocabulary of a story step, and it is deliberately small: the validator in
## validate_content.gd accepts exactly these forms, so no resident can be shipped asking for
## something the island has no way to notice.
func _condition_met(cond: String) -> bool:
	if cond == "at_start":
		return true
	if cond.begins_with("found_discovery:"):
		return SaveService.is_found(cond.substr(len("found_discovery:")))
	if cond.begins_with("ability:"):
		return _ability_ready(cond.substr(len("ability:")))
	if cond.begins_with("night_and_at:"):
		var e := Island.entry_by_id(cond.substr(len("night_and_at:")))
		if e.is_empty():
			return false
		if day_k >= 0.34:
			return false
		var d := Vector2(player.global_position.x - float(e.x), player.global_position.z - float(e.z))
		return d.length() <= maxf(float(e.get("r", 8.0)), 12.0)
	if cond.begins_with("found_count_in_region:"):
		var rest := cond.substr(len("found_count_in_region:"))
		var at := rest.find(">=")
		if at < 0:
			return false
		return region_found(rest.substr(0, at)) >= int(rest.substr(at + 2))
	return false


## Handing over what a finished step pays out. Gear goes through the same grant() the discoverables
## use, so there is one place where a player becomes able to swim or carry a light; the keepsake
## goes on the shelf in the hut, which is the visible proof that anything you did here mattered.
func _complete_step(key: String, st: Dictionary) -> void:
	if st.is_empty() or key == "" or not SaveService.complete_step(key):
		return
	var gift := String(st.get("gift", ""))
	if gift == "snorkel" or gift == "lantern":
		player.grant(gift)
		SaveService.grant_ability(gift)
		ui.show_toast(tr("ui.toast.gift") % [tr("ui.gift.snorkel") if gift == "snorkel" else tr("ui.gift.lantern")])
	elif gift == "map_piece":
		ui.show_toast(tr("ui.toast.map_piece"))
	var keeps := String(st.get("keepsake", ""))
	if keeps.strip_edges() != "" and SaveService.set_flag("keepsake:" + key):
		_add_keepsake(keeps, false, String(st.get("provenance", "")))
	# M12b: the last step of an original resident's story also posts a letter to the
	# hut door (the flag is the additive `letter:<res>`; see Island.LETTERS).
	_maybe_deliver_letter(String(key.split("/", false, 1)[0]), st)


func _finish_talk() -> void:
	var r = talk_res.res
	var id := String(r.id)
	if talk_finish:
		_complete_step(talk_key, talk_step)
	talk_finish = false
	talk_key = ""
	talk_step = {}
	ui.close_dialogue()
	if SaveService.mark_met(id):
		talk_res.mark.visible = false
		talk_res.met = true
		print("NPC met %s total=%d/%d" % [id, SaveService.met_count(), Island.RESIDENTS.size()])
		_onboard("resident", id)
		# M12: the atlas learns where the people live, on the same stamp the
		# discoverables use; the boot loop in _build_residents re-learns them each run.
		var mp: Vector3 = talk_res.node.global_position
		Atlas.register_landmark(id, mp.x, mp.z, String(r.name),
			String(r.get("region", "isle")))
		ui.show_toast(tr("ui.toast.met") % [tr(String(r.name))])
		if SaveService.met_count() == Island.RESIDENTS.size():
			ui.show_toast(tr("ui.toast.met_all"))
	else:
		print("NPC met %s again total=%d" % [id, SaveService.met_count()])
	near_id = ""
	talk_res = null


## Dev only: every resident through the same open/advance/finish path the touch button uses.
## It drives the real state machine rather than setting save flags, which is what makes the
## device check worth anything: a broken line list or a broken journal still fails here.
func _meet_all() -> void:
	var saved = talk_res
	for e in residents:
		talk_res = e
		talk_line = 0
		var r = e.res
		# The same code path a player walks, with the taps simulated: this is the one place the
		# story engine can be exercised headlessly, so it exercises the real one, not a copy.
		var conv := _conversation(r)
		var lines: PackedStringArray = conv.lines
		talk_lines = lines
		talk_key = String(conv.key)
		talk_step = conv.step
		talk_finish = bool(conv.finish)
		print("NPC open %s lines=%d step=%s ready=%d" % [
			String(r.id), lines.size(), talk_key, 1 if talk_finish else 0])
		for k in range(1, lines.size()):
			talk_line = k
			print("NPC line %s %d/%d" % [String(r.id), k + 1, lines.size()])
		ui.close_dialogue()
		if talk_finish:
			_complete_step(talk_key, talk_step)
		talk_finish = false
		talk_key = ""
		talk_step = {}
		if SaveService.mark_met(String(r.id)):
			e.mark.visible = false
			Atlas.register_landmark(String(r.id), float((e.tgt as Vector3).x),
				float((e.tgt as Vector3).z), String(r.name),
				String(e.res.get("region", "isle")))
			print("NPC met %s total=%d/%d" % [String(r.id), SaveService.met_count(), Island.RESIDENTS.size()])
			# Same funnel line the real dismissal path prints: the dev twin drives the
			# real conversation, so it must announce the real event too.
			_onboard("resident", String(r.id))
	talk_res = saved
	ui.close_dialogue()
	# M12 acceptance: the atlas must answer "who lives where" after the fact. Every met
	# resident and every kept ritual registered a landmark with its own region; count
	# them per region so the log proves the five-region spread, not just a total.
	var per := {}
	for k in Atlas.landmarks:
		var rg := String((Atlas.landmarks[k] as Dictionary).get("region", "?"))
		per[rg] = int(per.get(rg, 0)) + 1
	var parts := PackedStringArray()
	for rg in ["isle", "moor", "hollow", "lake", "peak"]:
		parts.append("%s=%d" % [rg, int(per.get(rg, 0))])
	print("ATLASCENSUS landmarks=%d %s" % [Atlas.landmark_count(), " ".join(parts)])


## Reduced motion is an accessibility setting, not a quality switch: it only stills the loops
## that exist to look alive, never movement you control or anything that carries information.
func set_reduced_motion(on: bool) -> void:
	motion_k = 0.0 if on else 1.0
	if rig != null and rig.has_method("set_reduced_motion"):
		rig.set_reduced_motion(on)
	if ui != null and ui.has_method("set_reduced_motion"):
		ui.set_reduced_motion(on)
	print("MOTION reduced=%s k=%.1f" % [str(on), motion_k])


## Greydown Moor's own buildings. Six authored landmark groups, built with the same cylinder,
## sphere and cone kit as the harbour's: the round tower, the heather circle, the bothy, the peat
## fire, the lochan's shore and the lantern causeway through the pass. Plus heather, because a
## region you can recognise from a distance is a region you can go looking for.
func _build_moor() -> void:
	var stone := Art.mat(Color(0.48, 0.47, 0.46))
	var stone_dark := Art.mat(Color(0.34, 0.34, 0.35))
	var wood := Art.mat(Color(0.42, 0.31, 0.21))
	# The round tower: a drum with its top fallen in, a doorway, and rubble where the stair was.
	var t: Vector3 = anchors.moor_tower
	Art.mesh_node(Art.cyl(2.9, 3.4, 9.0, 12), stone, Art.xform(t + Vector3(0, 4.5, 0)), self)
	Art.mesh_node(Art.cyl(2.2, 2.2, 0.5, 12), stone_dark, Art.xform(t + Vector3(0, 8.8, 0)), self)
	Art.mesh_node(Art.box(1.3, 2.4, 0.9), stone_dark, Art.xform(t + Vector3(0, 1.2, 3.1)), self)
	for i in 3:
		var a := float(i) * 2.1
		Art.mesh_node(Art.box(1.1, 0.6, 0.8), stone, Art.xform(
			t + Vector3(cos(a) * 2.4, 9.4 + float(i % 2) * 0.5, sin(a) * 2.4), a), self)
	# The heather circle: seven stones, deliberately uneven.
	var c: Vector3 = anchors.moor_circle
	for i in 7:
		var a := float(i) / 7.0 * TAU
		var hh := 1.7 + float((i * 3) % 4) * 0.45
		Art.mesh_node(Art.box(0.8, hh, 0.6), stone, Art.xform(
			c + Vector3(cos(a) * 6.0, hh * 0.5, sin(a) * 6.0), a * 0.7, 1.0,
			Vector3(0.0, 0.0, 0.05)), self)
	# The bothy: four walls, one roof leaning, a stockade of low stones outside.
	var b: Vector3 = anchors.moor_bothy
	Art.mesh_node(Art.box(6.2, 2.6, 4.6), stone, Art.xform(b + Vector3(0, 1.3, 0)), self)
	Art.mesh_node(Art.box(6.6, 0.4, 5.0), stone_dark,
		Art.xform(b + Vector3(0, 2.9, 0), 0.0, 1.0, Vector3(0.12, 0.0, 0.08)), self)
	Art.mesh_node(Art.box(1.1, 1.9, 0.3), wood, Art.xform(b + Vector3(1.4, 0.95, 2.35)), self)
	# The peat fire: a bank of stones with something warm under them. It is the only emissive
	# thing on the moor, so it is what you aim for at dusk.
	var f: Vector3 = anchors.moor_peat
	for i in 8:
		var a := float(i) / 8.0 * TAU
		Art.mesh_node(Art.sph(0.42, 6, 4), stone_dark,
			Art.xform(f + Vector3(cos(a) * 1.5, 0.2, sin(a) * 1.5)), self)
	Art.mesh_node(Art.sph(0.95, 8, 5), Art.mat(Color(0.55, 0.24, 0.10), 2.6,
		Color(1.0, 0.55, 0.18)), Art.xform(f + Vector3(0, 0.35, 0), 0.0, 1.0,
		Vector3(0.0, 0.0, 0.0)), self)
	# Lochan Grey's shore: stones where the water meets peat, and the bell propped on the bank.
	var l: Vector3 = anchors.moor_lochan
	for i in 11:
		var a := float(i) / 11.0 * TAU
		var rr := Island.LOCH_R + 1.4 + float(i % 3) * 0.9
		var sx := Island.LOCH.x + cos(a) * rr
		var sz := Island.LOCH.y + sin(a) * rr
		var hh := Island.height(sx, sz)
		if hh < 0.2:
			continue
		Art.mesh_node(Art.sph(0.55, 6, 4), stone,
			Art.xform(Vector3(sx, hh + 0.1, sz), a, 0.8 + float(i % 3) * 0.2), self)
	var bell: Vector3 = anchors.moor_bell
	Art.mesh_node(Art.cone(0.75, 1.3, 8), Art.mat(Color(0.45, 0.38, 0.26)),
		Art.xform(bell + Vector3(0, 0.55, 0), 0.0, 1.0, Vector3(0.35, 0.0, 0.2)), self)
	Art.mesh_node(Art.cyl(0.09, 0.11, 2.6, 6), wood, Art.xform(bell + Vector3(0.9, 1.3, 0)), self)
	# The Lantern Causeway: slabs through the pass with a post and a lamp on either side, the
	# thing that says someone tends this place.
	var cw: Vector3 = anchors.moor_causeway
	var dir := (Vector3(0, 0, 0) - cw)
	dir.y = 0.0
	dir = dir.normalized()
	for i in 9:
		var p := cw + dir * (float(i) * 4.2 - 8.0)
		p.y = Island.height(p.x, p.z) + 0.06
		Art.mesh_node(Art.cyl(1.5, 1.6, 0.22, 8), stone, Art.xform(p, float(i) * 0.4), self)
		if i % 2 == 0:
			var side := dir.cross(Vector3.UP) * 2.6
			for k in 2:
				var q := p + side * (1.0 if k == 0 else -1.0)
				q.y = Island.height(q.x, q.z)
				Art.mesh_node(Art.cyl(0.08, 0.10, 1.9, 5), wood,
					Art.xform(q + Vector3(0, 0.95, 0)), self)
				Art.mesh_node(Art.sph(0.26, 6, 4),
					Art.mat(Color(1.0, 0.86, 0.5), 3.2, Color(1.0, 0.8, 0.4)),
					Art.xform(q + Vector3(0, 2.05, 0)), self)
	# Heather: low muted multi-lobe shrubs all over the moor table, so the region reads from the rim.
	# M14b rank 2: the bright faceted sphere this replaces read as a missing-material debug shape
	# (GRAPHICS-1.0 review); the bush mesh's lobes and the muted hue are the fix, and the contact
	# discs ground each clump on the terrain.
	var tufts := []
	for i in 300:
		var a := float(i) * 2.399963
		var rr := sqrt(float(i) / 300.0) * 52.0
		var x := Island.MOOR.x + cos(a) * rr
		var z := Island.MOOR.y + sin(a) * rr
		var h := Island.height(x, z)
		if h < 1.5 or Island.slope(x, z) > 1.1:
			continue
		tufts.append({pos = Vector3(x, h, z), s = 0.7 + float(i % 5) * 0.16, yaw = a})
	_multi_mesh(_bush_mesh(0.55), _foliage_mat(Color(0.58, 0.44, 0.52), 0.05, 0.03, 1.0),
			tufts, 0.0, false, true)
	_contact_add(tufts, 0.8)
	print("MOOR landmarks=%d heather=%d tufts" % [7, tufts.size()])


## Wren Hollow's landmarks, in the same cylinder/cone/sphere kit as the harbour's and the moor's:
## a mill with its wheel gone, a staithe leaned over the tarn, nine stones, a cold forge, nine sour
## apple trees, an owl oak, a well head, a log bridge, and bracken, because a wet hollow is green
## and brown before it is anything else.
## Reeds, lily pads and drowned posts all live at or under the waterline, so they get their own
## sampler: the island-wide one only looks for ground above water, which is exactly wrong for a
## marsh. Positions come from the seeded generator, so the reeds are in the same place every run.
func _water_spots(count: int, centre: Vector2, rmax: float, hmin: float, hmax: float) -> Array:
	var spots: Array = []
	var tries := 0
	while spots.size() < count and tries < count * 80:
		tries += 1
		var a := _rng.randf() * TAU
		var rr := sqrt(_rng.randf()) * rmax
		var x := centre.x + cos(a) * rr
		var z := centre.y + sin(a) * rr
		var h := Island.height(x, z)
		if h < hmin or h > hmax:
			continue
		spots.append({pos = Vector3(x, h, z), s = _rng.randf_range(0.7, 1.7), yaw = _rng.randf() * TAU})
	return spots


## Lantern Lake: a marsh country built at the water's edge and in it, because the point of the
## region is that the ground gives out and you have to swim. The counts print at boot so a build
## that quietly stopped placing anything is visible in a log, not in a screenshot someone has to
## remember to compare.
func _build_lake() -> void:
	var wood := Art.mat(Color(0.40, 0.30, 0.20))
	var wood_old := Art.mat(Color(0.29, 0.23, 0.17))
	var stone := Art.mat(Color(0.48, 0.48, 0.45))
	var stone_dark := Art.mat(Color(0.34, 0.34, 0.33))
	var iron := Art.mat(Color(0.30, 0.28, 0.27), 0.7)
	var canvas := Art.mat(Color(0.72, 0.66, 0.52))
	var reed_mat := _foliage_mat(Color(0.45, 0.50, 0.25), 0.6)
	var pad := _foliage_mat(Color(0.24, 0.40, 0.22), 0.35)
	var needed := ["lake_boathouse", "lake_stilt_walk", "lake_ferry", "lake_mending_net",
		"lake_spring_holes", "lake_drowned_fence", "lake_locksmith", "post_lake"]
	for id in needed:
		if not anchors.has(id):
			printerr("LAKE missing anchor %s" % id)
			return
	# Boathouse: four posts, a roof, and a slipway that runs into the lake and stops being dry.
	var b: Vector3 = anchors.lake_boathouse
	for sx in [-1.5, 1.5]:
		for sz in [-1.2, 1.2]:
			Art.mesh_node(Art.cyl(0.14, 0.16, 3.0, 6), wood_old,
				Art.xform(b + Vector3(sx, 0.6, sz)), self)
	Art.mesh_node(Art.box(3.8, 0.22, 3.2), wood, Art.xform(b + Vector3(0, 1.9, 0)), self)
	Art.mesh_node(Art.box(4.0, 0.2, 3.4), wood_old,
		Art.xform(b + Vector3(0, 3.1, 0), 0.0, 1.0, Vector3(0.0, 0.0, 0.09)), self)
	Art.mesh_node(Art.box(1.4, 0.16, 6.0), wood, Art.xform(b + Vector3(0, 1.55, 3.6), -0.12), self)
	# The wherry, on a slipway rather than floating: the ferry is gone, and the boat is the memory.
	var f: Vector3 = anchors.lake_ferry
	Art.mesh_node(Art.box(1.5, 0.8, 5.2), wood, Art.xform(f + Vector3(0, 0.5, 0)), self)
	Art.mesh_node(Art.box(1.7, 0.24, 5.4), wood_old, Art.xform(f + Vector3(0, 0.95, 0)), self)
	Art.mesh_node(Art.box(0.16, 0.7, 5.0), wood_old, Art.xform(f + Vector3(0.78, 1.25, 0)), self)
	Art.mesh_node(Art.box(0.16, 0.7, 5.0), wood_old, Art.xform(f + Vector3(-0.78, 1.25, 0)), self)
	Art.mesh_node(Art.cyl(0.07, 0.07, 4.2, 6), wood_old, Art.xform(f + Vector3(0, 2.9, 0.4)), self)
	Art.mesh_node(Art.box(1.9, 0.1, 2.6), canvas, Art.xform(f + Vector3(0, 3.4, 0.2), -0.1), self)
	# Stilt walk: high planks on worn piles, with the third plank missing, because someone always
	# knows which plank goes.
	var w: Vector3 = anchors.lake_stilt_walk
	for i in range(11):
		var off := Vector3(0.0, 0.0, float(i) * 1.7)
		Art.mesh_node(Art.box(1.5, 0.14, 1.55), wood, Art.xform(w + off + Vector3(0, 1.15, 0)), self)
		if i % 2 == 0:
			for sx in [-0.6, 0.6]:
				Art.mesh_node(Art.cyl(0.1, 0.12, 2.2, 5), wood_old,
					Art.xform(w + off + Vector3(sx, 0.05, 0)), self)
	Art.mesh_node(Art.box(0.1, 0.9, 1.7), wood_old,
		Art.xform(w + Vector3(0.7, 1.6, 8.5), 0.0, 1.0, Vector3(0.0, 0.0, 0.35)), self)
	# Net shed and the nets themselves: hoops, and a mesh suggested by crossed battens.
	var m: Vector3 = anchors.lake_mending_net
	Art.mesh_node(Art.box(2.6, 1.8, 2.2), wood_old, Art.xform(m + Vector3(0, 0.9, 0)), self)
	Art.mesh_node(Art.box(2.9, 0.2, 2.5), stone_dark, Art.xform(m + Vector3(0, 1.9, 0), 0.0, 1.0, Vector3(0.0, 0.0, 0.06)), self)
	for i in range(4):
		Art.mesh_node(Art.cyl(0.05, 0.05, 2.2, 5), wood,
			Art.xform(m + Vector3(-1.8 + float(i) * 1.2, 1.1, 1.8), 0.0, 1.0, Vector3(0.0, 0.0, 0.5)), self)
	Art.mesh_node(Art.box(4.4, 0.06, 0.06), wood, Art.xform(m + Vector3(0.0, 2.0, 1.8)), self)
	# The springs: a ring of stones where the lake boils up cold and clear.
	var sp: Vector3 = anchors.lake_spring_holes
	for i in range(7):
		var a := TAU * float(i) / 7.0
		Art.mesh_node(Art.sph(0.34, 7, 5), stone,
			Art.xform(sp + Vector3(cos(a) * 1.5, 0.1, sin(a) * 1.5)), self)
	# Drowned fence: five stubs in a line under the water, third one still having its bar.
	var df: Vector3 = anchors.lake_drowned_fence
	for i in range(5):
		var off := Vector3(cos(0.7) * float(i) * 1.6, 0.0, sin(0.7) * float(i) * 1.6)
		Art.mesh_node(Art.box(0.16, 1.1, 0.16), wood_old, Art.xform(df + off + Vector3(0, -0.35, 0)), self)
		if i == 2:
			Art.mesh_node(Art.box(1.7, 0.1, 0.1), wood_old, Art.xform(df + off + Vector3(0.8, -0.1, 0)), self)
	# The locksmith's slip: a stone apron, a ring, and a bench worn by sitting on it.
	var lk: Vector3 = anchors.lake_locksmith
	Art.mesh_node(Art.box(3.0, 0.3, 2.2), stone, Art.xform(lk + Vector3(0, 0.2, 0)), self)
	Art.mesh_node(Art.cyl(0.3, 0.3, 0.12, 10), iron,
		Art.xform(lk + Vector3(0.6, 0.52, 0.4), 0.0, 1.0, Vector3(1.57, 0.0, 0.0)), self)
	Art.mesh_node(Art.box(1.6, 0.16, 0.5), wood, Art.xform(lk + Vector3(-0.4, 0.75, 0.6)), self)
	_post_lake_marker(anchors.post_lake, stone, iron)
	var reeds := _water_spots(760, Island.LAKE, Island.LAKE_R - 3.0, -0.9, 1.1)
	_multi_mesh(Art.cone(0.09, 1.5, 4), reed_mat, reeds, 0.62, false, true)
	var pads := _water_spots(120, Island.LAKE, Island.LAKE_WATER_R - 1.0, -4.0, -1.2)
	_multi_mesh(Art.cyl(0.42, 0.42, 0.05, 7), pad, pads, 0.7, false, false)
	print("LAKE landmarks=8 reeds=%d lily=%d" % [reeds.size(), pads.size()])


func _post_lake_marker(at: Vector3, stone, iron) -> void:
	# One of the five old survey posts, so the four of them out here look like the same hands made
	# them: a stone stub, a brass cap, and a sighting notch facing the same way every time.
	Art.mesh_node(Art.box(0.5, 1.5, 0.5), stone, Art.xform(at + Vector3(0, 0.75, 0)), self)
	Art.mesh_node(Art.box(0.62, 0.14, 0.62), iron, Art.xform(at + Vector3(0, 1.56, 0)), self)
	Art.mesh_node(Art.box(0.2, 0.1, 0.7), iron, Art.xform(at + Vector3(0, 1.3, 0)), self)


## Old Peak: the finale. A cave you need a lamp for, a path that runs out into a climb, and the
## observatory on a plateau above the cloud line. Nothing here is a wall or a menu: the gate at the
## top is a door with a reason on it, and the reason is the survey you have been doing all game.
func _build_peak() -> void:
	var stone := Art.mat(Color(0.46, 0.46, 0.46))
	var stone_dark := Art.mat(Color(0.30, 0.30, 0.32))
	var rock := Art.mat(Color(0.40, 0.39, 0.40))
	var wood := Art.mat(Color(0.38, 0.29, 0.20))
	var bronze := Art.mat(Color(0.62, 0.46, 0.22), 0.9, Color(0.2, 0.13, 0.05))
	var iron := Art.mat(Color(0.29, 0.28, 0.28), 0.8)
	var needed := ["peak_observatory", "peak_tide_mouth", "peak_ledger_wall", "peak_summit_path",
		"post_peak", "peak_cloud_box", "peak_north_bench", "peak_cold_chimney"]
	for id in needed:
		if not anchors.has(id):
			printerr("PEAK missing anchor %s" % id)
			return
	# The observatory: a drum, a dome with its slit, and the tube still pointing at the gap.
	var o: Vector3 = anchors.peak_observatory
	Art.mesh_node(Art.cyl(2.6, 2.8, 4.6, 14), stone, Art.xform(o + Vector3(0, 2.3, 0)), self)
	Art.mesh_node(Art.sph(2.7, 14, 8), stone_dark,
		Art.xform(o + Vector3(0, 4.35, 0), 0.0, 0.86), self)
	Art.mesh_node(Art.box(0.7, 2.4, 0.3), iron, Art.xform(o + Vector3(0, 5.6, 1.4), -0.5), self)
	Art.mesh_node(Art.cyl(0.26, 0.3, 3.4, 8), bronze, Art.xform(o + Vector3(0, 5.2, 0.6), -0.9), self)
	Art.mesh_node(Art.box(1.3, 2.2, 0.2), wood, Art.xform(o + Vector3(0, 1.1, 2.62)), self)
	Art.mesh_node(Art.box(3.4, 0.24, 3.4), stone_dark, Art.xform(o + Vector3(0, 0.12, 0)), self)
	# The cave: the height field dug the room, this puts the roof back over it and frames the
	# mouth, so it reads as walking into rock rather than down a hole in the ground.
	var cm: Vector3 = anchors.peak_tide_mouth
	# PEAK_CAVE is a Vector2 on the map, and the roof wants a height, so the three parts are put
	# together explicitly rather than added: this line is the roof over the room you walk into.
	var roof_y := Island.height(Island.PEAK_CAVE.x, Island.PEAK_CAVE.y) + 0.55
	Art.mesh_node(Art.box(23.0, 1.0, 21.0), rock,
		Art.xform(Vector3(Island.PEAK_CAVE.x, roof_y, Island.PEAK_CAVE.y)), self)
	for sx in [-2.6, 2.6]:
		Art.mesh_node(Art.box(1.1, 4.2, 1.4), rock, Art.xform(cm + Vector3(sx, 2.1, 0.0)), self)
	Art.mesh_node(Art.box(6.4, 1.0, 1.4), rock, Art.xform(cm + Vector3(0, 4.4, 0.0)), self)
	# Inside: a bench, a crate of the spare lens, and a lamp that is the reason anyone can see.
	var inb := cm + Vector3(0, 0, -6.0)
	Art.mesh_node(Art.box(2.2, 0.2, 0.8), wood, Art.xform(inb + Vector3(-2.2, 0.8, 0)), self)
	Art.mesh_node(Art.box(1.5, 1.1, 1.5), wood, Art.xform(inb + Vector3(2.4, 0.55, 0.6), 0.3), self)
	var clamp := OmniLight3D.new()
	clamp.position = inb + Vector3(0.0, 2.4, 0.0)
	clamp.omni_range = 11.0
	clamp.light_color = Color(1.0, 0.74, 0.42)
	clamp.light_energy = 1.15
	add_child(clamp)
	lamps.append(clamp)
	# The ledger wall: a shelf of cut shelves in the rock, where someone wrote the weather down.
	var lw: Vector3 = anchors.peak_ledger_wall
	for i in range(4):
		Art.mesh_node(Art.box(3.2, 0.18, 0.5), stone_dark,
			Art.xform(lw + Vector3(0, 0.7 + float(i) * 0.85, -float(i) * 0.1)), self)
	# The summit path: cut steps and a handrail wire, until the steps stop and the climb starts.
	var st: Vector3 = anchors.peak_summit_path
	for i in range(9):
		# Steps cut along the line to the observatory, each one sitting on the ground it was cut
		# into rather than on a straight line between two points, which would float over the slope.
		var xy := st.lerp(anchors.peak_observatory, float(i) / 16.0)
		var p := Vector3(xy.x, Island.height(xy.x, xy.z), xy.z)
		Art.mesh_node(Art.box(1.6, 0.2, 0.8), stone, Art.xform(p + Vector3(0, 0.12, 0)), self)
		if i % 3 == 0:
			Art.mesh_node(Art.cyl(0.07, 0.07, 1.2, 5), iron, Art.xform(p + Vector3(1.0, 0.7, 0)), self)
	# The keepers' shelter, the cairn with its log book, the bench facing north, and the vent that
	# never stopped breathing.
	Art.mesh_node(Art.box(2.6, 1.6, 2.2), stone,
		Art.xform(anchors.peak_north_bench + Vector3(2.6, 0.8, 0.0)), self)
	Art.mesh_node(Art.box(1.4, 0.16, 0.5), wood, Art.xform(anchors.peak_north_bench + Vector3(0, 0.55, 0)), self)
	var cb: Vector3 = anchors.peak_cloud_box
	for i in range(4):
		Art.mesh_node(Art.sph(0.4 - float(i) * 0.06, 7, 5), stone_dark,
			Art.xform(cb + Vector3(0, 0.3 + float(i) * 0.5, 0)), self)
	Art.mesh_node(Art.box(0.5, 0.3, 0.34), wood, Art.xform(cb + Vector3(0, 2.1, 0), 0.2), self)
	var ch: Vector3 = anchors.peak_cold_chimney
	Art.mesh_node(Art.box(1.2, 3.0, 1.2), stone_dark, Art.xform(ch + Vector3(0, 1.5, 0)), self)
	Art.mesh_node(Art.box(0.7, 0.2, 0.7), iron, Art.xform(ch + Vector3(0, 3.05, 0)), self)
	_post_lake_marker(anchors.post_peak, stone, bronze)
	print("PEAK landmarks=8 cave_roof=1 observatory=1 lamps=%d" % lamps.size())


func _build_hollow() -> void:
	var stone := Art.mat(Color(0.47, 0.47, 0.44))
	var stone_dark := Art.mat(Color(0.33, 0.33, 0.33))
	var wood := Art.mat(Color(0.42, 0.31, 0.21))
	var wood_old := Art.mat(Color(0.33, 0.26, 0.19))
	var rust := Art.mat(Color(0.45, 0.27, 0.17))
	var leaf := _foliage_mat(Color(0.31, 0.44, 0.24), 0.55)
	var leaf_dark := _foliage_mat(Color(0.24, 0.35, 0.20), 0.45)
	var bracken := _foliage_mat(Color(0.30, 0.42, 0.20), 0.55, 0.04, 1.0)
	var needed := ["hollow_mill", "hollow_pool", "hollow_pins", "hollow_forge", "hollow_orchard",
		"hollow_owl", "hollow_well", "hollow_bridge", "hollow_staithe"]
	for id in needed:
		if not anchors.has(id):
			printerr("HOLLOW missing anchor %s" % id)
			return
	# The mill: a wall, a wheel pit, a sluice, and the race still carrying water to nothing.
	# M14c rank 3: the blank grey box got the GRAPHICS-10 treatment - a gabled roof with
	# eaves, exposed timber framing on the stone, a darker plinth line and two warm recessed
	# windows. Everything is placed on the SAME wall bounds (5.4 x 3.0 x 4.0 around the
	# anchor), so no saved coordinate that used to be outside a wall is inside one now.
	var m: Vector3 = anchors.hollow_mill
	Art.ao_node(Art.box(5.4, 3.0, 4.0), Color(0.47, 0.47, 0.44),
		Art.xform(m + Vector3(0, 1.5, 0)), self, -1.5, 0.6)
	Art.mesh_node(Art.box(5.8, 0.4, 4.4), stone_dark,
		Art.xform(m + Vector3(0, 0.2, 0)), self)
	# The gable: two slabs meeting at a ridge that stands proud of the walls on every side,
	# which is what the overhang (the eaves) actually is. The old tilted single slab read
	# as a fallen lid, and the first pass at these two crossed above the ridge and drew an
	# X over the roof: both mirrored panels spanned the WHOLE depth (the Ry(90) basis put
	# the 3.5 m slope on Z and the 5.0 m width on X), each one rising toward a different
	# side, so neither stopped at the centerline. The geometry now says what it means:
	# a ridge along X (the long wall), each panel covering its own half of the depth from
	# eave (z +-2.3, y 3.0) to ridge (z 0, y 3.0 + rise), rotated about X so the maths is
	# readable, and both panels 5.8 m long so the eaves overhang the gable ends too.
	var roofwood := Art.mat(Color(0.48, 0.30, 0.20))
	var rise := 1.5
	var half_run := 2.3
	var tilt := atan2(rise, half_run)
	var slope := sqrt(half_run * half_run + rise * rise) + 0.15
	for sz in [-1.0, 1.0]:
		Art.mesh_node(Art.box(5.8, 0.24, slope), roofwood,
			Transform3D(Basis(Vector3.RIGHT, sz * tilt),
				m + Vector3(0, 3.0 + rise * 0.5, sz * half_run * 0.5)), self)
	Art.mesh_node(Art.box(6.0, 0.3, 0.3), wood_old, Art.xform(m + Vector3(0, 3.0 + rise, 0)), self)
	# The gable ends: one triangle per side, so the roof encloses the loft instead of leaving
	# a V-shaped slot open to the weather. Flat stone, same wall tone, facing out along X.
	# SurfaceTool rather than a raw ArrayMesh because a hand-written vertex list has no
	# normals, and an unlit-looking black wall would be worse than the open slot.
	for sx in [-2.9, 2.9]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var apex := Vector3(sx, 3.0 + rise - 0.12, 0.0)
		var a := Vector3(sx, 3.0, -2.4)
		var b := Vector3(sx, 3.0, 2.4)
		# Wound so the face normal points away from the building on both ends.
		if sx > 0.0:
			st.add_vertex(a); st.add_vertex(b); st.add_vertex(apex)
		else:
			st.add_vertex(b); st.add_vertex(a); st.add_vertex(apex)
		st.generate_normals()
		var gable_end := MeshInstance3D.new()
		gable_end.mesh = st.commit()
		gable_end.material_override = Art.mat(Color(0.52, 0.50, 0.47))
		add_child(gable_end)
	# Timber framing: four corner posts and a mid-height tie beam, the two members a
	# storybook mill always shows. Same cached wood, four draws' worth of silhouette.
	for sx in [-2.62, 2.62]:
		for sz in [-1.92, 1.92]:
			Art.mesh_node(Art.box(0.2, 3.0, 0.2), wood_old,
				Art.xform(m + Vector3(sx, 1.5, sz)), self)
	Art.mesh_node(Art.box(5.5, 0.18, 0.18), wood_old, Art.xform(m + Vector3(0, 2.1, 2.02)), self)
	# Warm recessed windows: a dark reveal box behind, the glowing pane a hand's width in
	# front of it, so the light sits INSIDE the wall instead of painted on its face.
	for sx in [-1.6, 1.6]:
		Art.mesh_node(Art.box(0.9, 0.8, 0.14), wood_old,
			Art.xform(m + Vector3(sx, 1.9, 1.97)), self)
		Art.mesh_node(Art.box(0.62, 0.52, 0.1),
			Art.mat(Color(1.0, 0.85, 0.5), 1.4, Color(1.0, 0.8, 0.45)),
			Art.xform(m + Vector3(sx, 1.9, 2.05)), self)
	Art.mesh_node(Art.box(1.2, 2.0, 0.3), wood, Art.xform(m + Vector3(-1.1, 1.0, 2.06)), self)
	Art.mesh_node(Art.box(1.6, 0.28, 0.4), stone_dark, Art.xform(m + Vector3(-1.1, 2.15, 2.06)), self)
	# The wheel stands off the road side, turned through 90 degrees so its face is visible from the
	# approach, with paddles on the rim and spokes across the face - a box with a disc bolted to it
	# is not a mill, which is exactly what the first device frame showed.
	var wheel := Node3D.new()
	wheel.position = m + Vector3(3.3, 2.02, 0.0)
	# A wheel off the ground with nothing under it reads as floating, so the pit it was built over
	# stays in: stone cheeks either side and a dark, dry bed between them. The wheel turns over an
	# empty pit, which is the whole point of the place.
	Art.mesh_node(Art.box(0.5, 2.2, 2.6), stone, Art.xform(m + Vector3(3.3, 1.05, -1.35)), self)
	Art.mesh_node(Art.box(0.5, 2.2, 2.6), stone, Art.xform(m + Vector3(3.3, 1.05, 1.35)), self)
	Art.mesh_node(Art.box(0.9, 0.3, 2.4), stone_dark, Art.xform(m + Vector3(3.3, 0.32, 0.0)), self)
	add_child(wheel)
	# The wheel's face is the node's YZ plane: an axle along X, spokes spun about X, paddles on
	# the rim. A box with a disc bolted to it is not a mill, which is what the first frame showed.
	Art.mesh_node(Art.cyl(0.28, 0.28, 1.2, 8), wood_old,
		Art.xform(Vector3.ZERO, 0.0, 1.0, Vector3(0.0, 0.0, PI * 0.5)), wheel)
	for i in 4:
		var a := float(i) / 4.0 * PI
		Art.mesh_node(Art.box(0.13, 3.45, 0.13), wood_old,
			Art.xform(Vector3.ZERO, 0.0, 1.0, Vector3(a, 0.0, 0.0)), wheel)
	for i in 8:
		# Every other rim slot is empty: the discovery text says half the paddles are gone, and a
		# complete wheel standing under that sentence would make the writing a lie on screen.
		if i % 2 == 1:
			continue
		var b := float(i) / 8.0 * TAU
		Art.mesh_node(Art.box(0.14, 0.34, 0.5), wood, Art.xform(
			Vector3(0.0, sin(b) * 1.72, cos(b) * 1.72), 0.0, 1.0,
			Vector3(0.0, 0.0, PI * 0.5)), wheel)
	Art.mesh_node(Art.box(0.55, 0.5, 3.4), wood_old, Art.xform(m + Vector3(2.0, 0.35, 2.8)), self)
	# The staithe: four posts and two planks, leaned over the water at an angle nobody intended.
	var st: Vector3 = anchors.hollow_staithe
	for i in 4:
		var q := st + Vector3(float(i % 2) * 3.0 - 1.5, 0.0, float(i / 2) * 2.6 - 1.3)
		q.y = Island.height(q.x, q.z)
		Art.mesh_node(Art.cyl(0.13, 0.15, 2.0, 6), wood_old,
			Art.xform(q + Vector3(0, 1.0, 0), 0.0, 1.0, Vector3(0.05, 0.0, 0.06)), self)
	Art.mesh_node(Art.box(3.6, 0.18, 1.1), wood,
		Art.xform(st + Vector3(0, 2.0, 0.0), 0.0, 1.0, Vector3(0.0, 0.0, -0.13)), self)
	# Nine Pins: a ring that is not quite a ring, with the gap where the cart track goes through.
	var pn: Vector3 = anchors.hollow_pins
	for i in 9:
		if i == 4:
			continue
		var a := float(i) / 9.0 * TAU
		var hh := 1.5 + float((i * 5) % 3) * 0.5
		var q := pn + Vector3(cos(a) * 5.2, 0.0, sin(a) * 5.2)
		q.y = Island.height(q.x, q.z)
		Art.mesh_node(Art.box(0.75, hh, 0.55), stone,
			Art.xform(q + Vector3(0, hh * 0.5, 0), a * 0.6, 1.0, Vector3(0.04, 0.0, 0.03)), self)
	# The cold forge: a chimney, an anvil, and a heap of slag rusted into one grey cake.
	var f: Vector3 = anchors.hollow_forge
	Art.mesh_node(Art.box(1.5, 3.4, 1.5), stone_dark, Art.xform(f + Vector3(0, 1.7, 0)), self)
	Art.mesh_node(Art.box(2.4, 0.7, 1.1), stone_dark, Art.xform(f + Vector3(0, 0.35, 2.2)), self)
	Art.mesh_node(Art.box(0.9, 0.5, 0.4), rust, Art.xform(f + Vector3(0, 0.95, 2.2)), self)
	Art.mesh_node(Art.sph(1.1, 6, 4), rust, Art.xform(
		f + Vector3(2.4, 0.25, 0.6), 0.0, 1.4, Vector3(1.0, 0.45, 1.0)), self)
	# The Wren Orchard: nine sour apples, each one cropped every September by somebody.
	var o: Vector3 = anchors.hollow_orchard
	for i in 9:
		var a := float(i) * 2.399963
		var rr := 3.0 + sqrt(float(i) / 9.0) * 7.5
		var q := o + Vector3(cos(a) * rr, 0.0, sin(a) * rr)
		q.y = Island.height(q.x, q.z)
		Art.mesh_node(Art.cyl(0.20, 0.30, 1.7, 6), wood_old, Art.xform(q + Vector3(0, 0.85, 0)), self)
		Art.mesh_node(Art.sph(1.15, 7, 5), leaf, Art.xform(q + Vector3(0, 2.3, 0), a, 1.0,
			Vector3(1.0, 0.85, 1.0)), self)
		Art.mesh_node(Art.sph(0.13, 5, 4), Art.mat(Color(0.62, 0.20, 0.16)),
			Art.xform(q + Vector3(0.55, 2.05, 0.35)), self)
	# The owl oak: one big split trunk with a boarded box in the split.
	var ow: Vector3 = anchors.hollow_owl
	Art.mesh_node(Art.cyl(0.75, 1.05, 4.6, 8), wood_old, Art.xform(ow + Vector3(0, 2.3, 0)), self)
	Art.mesh_node(Art.cyl(0.30, 0.42, 2.6, 6), wood_old,
		Art.xform(ow + Vector3(0.9, 4.4, 0.2), 0.0, 1.0, Vector3(0.0, 0.0, -0.6)), self)
	Art.mesh_node(Art.sph(2.3, 8, 6), leaf_dark,
		Art.xform(ow + Vector3(0, 5.4, 0), 0.0, 1.0, Vector3(1.1, 0.8, 1.1)), self)
	Art.mesh_node(Art.box(0.8, 1.0, 0.5), wood, Art.xform(ow + Vector3(0.25, 3.1, 0.55)), self)
	# The well head: a stone lip, a post, and a tin cup on a string nobody takes.
	var wl: Vector3 = anchors.hollow_well
	Art.mesh_node(Art.cyl(0.95, 1.05, 0.6, 10), stone, Art.xform(wl + Vector3(0, 0.3, 0)), self)
	Art.mesh_node(Art.cyl(0.10, 0.12, 1.7, 5), wood, Art.xform(wl + Vector3(0.95, 0.85, 0)), self)
	Art.mesh_node(Art.box(1.9, 0.12, 0.14), wood, Art.xform(wl + Vector3(0, 1.62, 0)), self)
	Art.mesh_node(Art.cyl(0.16, 0.13, 0.24, 6), rust, Art.xform(wl + Vector3(-0.5, 1.25, 0)), self)
	# The log bridge: one tree over the outflow, half a foot above the water.
	var bg: Vector3 = anchors.hollow_bridge
	var dirn := (Island.HOLLOW - Vector2(bg.x, bg.z)).normalized()
	var y := Island.height(bg.x, bg.z)
	Art.mesh_node(Art.cyl(0.26, 0.26, 5.2, 7), wood_old, Art.xform(
		Vector3(bg.x, y + 0.32, bg.z), 0.0, atan2(dirn.x, dirn.y), Vector3(PI * 0.5, 0.0, 0.0)), self)
	for k in 2:
		var q := bg + Vector3(dirn.x, 0.0, dirn.y) * (2.2 if k == 0 else -2.2)
		q.y = Island.height(q.x, q.z)
		Art.mesh_node(Art.cyl(0.14, 0.16, 1.2, 5), wood_old, Art.xform(q + Vector3(0, 0.6, 0)), self)
	# The tarn shore: stones where the water meets peat, so the pool reads as a edge and not a hole.
	for i in 14:
		var a := float(i) / 14.0 * TAU
		var rr := Island.HOLLOW_POND_R + 1.1 + float(i % 3) * 0.8
		var sx := Island.HOLLOW_POND.x + cos(a) * rr
		var sz := Island.HOLLOW_POND.y + sin(a) * rr
		var hh := Island.height(sx, sz)
		if hh < 0.15:
			continue
		Art.mesh_node(Art.sph(0.5, 6, 4), stone,
			Art.xform(Vector3(sx, hh + 0.08, sz), a, 0.8 + float(i % 3) * 0.2), self)
	# Alder carr: dark crowns on the wet ground ringing the tarn, so the middle of the hollow is
	# wood and water and you cannot see across it.
	var carr := []
	for i in 150:
		var a := float(i) * 2.399963
		var rr := Island.HOLLOW_POND_R + 3.0 + sqrt(float(i) / 150.0) * 13.0
		var x := Island.HOLLOW_POND.x + cos(a) * rr
		var z := Island.HOLLOW_POND.y + sin(a) * rr
		var h := Island.height(x, z)
		if h < 0.2 or h > 5.0 or Island.slope(x, z) > 1.0:
			continue
		carr.append({pos = Vector3(x, h, z), s = 0.85 + float(i % 4) * 0.22, yaw = a})
	_multi_mesh(Art.sph(1.5, 7, 5), leaf_dark, carr, 1.7, true, true)
	# Bracken, because a hollow you cannot see across is a hollow you want to walk into.
	# M14b rank 2: tall blade tufts replace the 5-segment cones (same mesh as the island's
	# grass, scaled up by the instance), so the hollow floor reads as grass, not pins.
	var tufts := []
	for i in 900:
		var a := float(i) * 2.399963
		var rr := sqrt(float(i) / 900.0) * 36.0
		var x := Island.HOLLOW.x + cos(a) * rr
		var z := Island.HOLLOW.y + sin(a) * rr
		if Vector2(x - Island.HOLLOW_POND.x, z - Island.HOLLOW_POND.y).length() < Island.HOLLOW_POND_R + 1.0:
			continue
		var h := Island.height(x, z)
		if h < 0.9 or Island.slope(x, z) > 1.2:
			continue
		tufts.append({pos = Vector3(x, h, z), s = 0.7 + float(i % 5) * 0.18, yaw = a})
	_multi_mesh(_blade_tuft_mesh(0.75, 1.0), bracken,
			tufts, 0.02, false, true)
	_contact_add(tufts, 0.5)
	print("HOLLOW landmarks=%d bracken=%d tufts alder=%d crowns" % [9, tufts.size(), carr.size()])


## Region membership is checked every frame from the player's feet, because that is the only
## honest definition: no trigger volumes to place wrong, and it cannot disagree with the
## validator, which asks the same function.
## What the player can do, and how much of each region they have mapped. Printed at boot and
## again by the ending check, so a device test can prove the gate state without a debug command.
func progression_report() -> void:
	var parts := PackedStringArray()
	for r in Island.REGIONS:
		parts.append("%s=%.0f%%" % [String(r.id), 100.0 * Atlas.region_pct(String(r.id))])
	print("PROGRESS abil=%d swim=%d lantern=%d climb=%d glide=%d mapped %s" % [
		SaveService.ability_count(), int(player.can_swim), int(player.has_lantern),
		int(player.can_climb), int(player.can_glide), " ".join(parts)])


## The one rule the ending depends on: every region mapped past the survey line, and the lamp in
## hand. Kept as a single function because the summit gate, the atlas footer and the boot report
## all have to agree about it, and a second copy of the rule is how a gate gets quietly loosened.
func survey_complete() -> bool:
	for r in Island.REGIONS:
		if Atlas.region_pct(String(r.id)) < SUMMIT_SURVEY:
			return false
	return player.has_lantern


func _ability_ready(need: String) -> bool:
	match need:
		"survey":
			return survey_complete()
		"night":
			return day_k < 0.34
		"swim":
			return player.can_swim
		"lantern":
			return player.has_lantern
		"climb":
			return player.can_climb
		"glide":
			return player.can_glide
	return true


func _hint_need(need: String) -> void:
	if float(_need_hint.get(need, 0.0)) > 0.0:
		return
	_need_hint[need] = 14.0
	ui.show_toast(tr(NEEDED_HINTS.get(need, "hint.unknown")))
	if need == "survey":
		# Say which country is short, in the atlas's own language: a locked door with no reason on
		# it is a bug the player cannot tell apart from a wall.
		var worst := ""
		var low := 2.0
		for r in Island.REGIONS:
			var f := Atlas.region_pct(String(r.id))
			if f < low:
				low = f
				worst = String(r.id)
		print("GATE survey short=%s at=%d%% need=%d%% lantern=%d" % [
			worst, int(low * 100.0), int(SUMMIT_SURVEY * 100.0), int(player.has_lantern)])
	print("GATE need=%s missing=1 at=%s" % [need, str(player.global_position)])


# ---------------------------------------------------------------- M13 onboarding
## Seconds since the process launched: Godot's tick clock starts with the
## process, which is the clock every ONBOARD line and the M13 bar count on,
## so all three lines share it by construction.
func _ob_elapsed() -> float:
	return float(Time.get_ticks_msec()) / 1000.0


func _onboard(kind: String, id: String) -> void:
	## The one place ONBOARD lines are printed: once per kind per lane (the flags
	## start set from the loaded save, so an event already in the save prints
	## nothing), on the shipped print channel, on the launch clock.
	var seen := {"find": _ob_find, "resident": _ob_res, "ritual": _ob_rit}
	if bool(seen[kind]):
		return
	if kind == "find":
		_ob_find = true
	elif kind == "resident":
		_ob_res = true
	else:
		_ob_rit = true
	print("ONBOARD %s=%s t=%.2f" % ["first_" + kind, id, _ob_elapsed()])
	# "Faded on the action they ask for": the beat this event completes, if it is
	# the hint on screen, retires now rather than sitting out its full hold.
	var done_key: String = String({"find": ONBOARD_KEYS.walk, "resident": ONBOARD_KEYS.talk,
		"ritual": ONBOARD_KEYS.pot}.get(kind, ""))
	if done_key != "" and ui != null and ui.toast_shows_key(done_key):
		ui.hide_toast()


func _onboard_found(id: String) -> void:
	_onboard("find", id)


func _onboard_seed() -> void:
	## Called once at boot with the loaded save in place: an event the island
	## already holds is not this lane's first, and a lane with any progress is
	## not living its first five minutes, so the hint engine stays silent there.
	_ob_find = SaveService.found_count() > 0
	_ob_res = SaveService.met_count() > 0
	for rid in Rituals.all_ids():
		if SaveService.ritual_count(String(rid)) > 0:
			_ob_rit = true
			break
	_ob_fresh_lane = not (_ob_find or _ob_res or _ob_rit)


func _onboard_step(delta: float) -> void:
	if not _ob_fresh_lane or _ob_beat >= ONBOARD_BEATS.size():
		return
	if ui == null or player == null or ui.dialogue_open() or ui.ritual_open() or ui.panel_open():
		return   # a hint behind a panel is a toast nobody read; wait for clear air
	_ob_cooldown = maxf(0.0, _ob_cooldown - delta)
	if _ob_cooldown > 0.0:
		return
	var t := _ob_elapsed()
	# --ob shortens the waits to a few seconds for the headless proof line; the
	# shipped beats carry the measured pacing (the spawn-to-dock walk is 20 m,
	# about 5 s at walk speed, so 12 s is "still standing at the spawn").
	var retires := {
		"walk": _ob_find or _ob_res,        # they have started moving through the island
		"talk": _ob_res,
		"pot": _ob_rit,
	}
	var fires := {
		"walk": not _ob_find and not _ob_res and t > (2.0 if _dev_ob else 12.0),
		"talk": _ob_find and not _ob_res and t > (4.0 if _dev_ob else 40.0),
		"pot": _ob_res and not _ob_rit
				and SaveService.ritual_state(Rituals.SOUP_ID, day) == "available"
				and t > (6.0 if _dev_ob else 100.0),
	}
	while _ob_beat < ONBOARD_BEATS.size():
		var beat := String(ONBOARD_BEATS[_ob_beat])
		if bool(retires[beat]):
			_ob_beat += 1   # the event happened on its own; this beat can no longer ask
			continue
		if not bool(fires[beat]):
			return          # still too early: stay parked on this beat, decide next frame
		_ob_beat += 1
		_ob_beat_seen[beat] = t
		# Never two at once: the cooldown outlives the toast (2.2 s hold + 1.2 s
		# fade), so a beat cannot stack on the one before it.
		_ob_cooldown = 6.0
		ui.show_toast(tr(String(ONBOARD_KEYS[beat])), String(ONBOARD_KEYS[beat]))
		print("OBNOTE hint=%s t=%.2f" % [beat, t])
		return


func _obdemo_step(delta: float) -> void:
	if not _dev_obdemo:
		return
	# Each event fires one second after its beat hint appears: inside the 2.2 s hold,
	# which is exactly the moment the hint is supposed to retire on. Driving off
	# OBNOTE's own timestamp instead of a wall beat keeps the sample honest.
	var beats := ["walk", "talk", "pot"]
	var now := _ob_elapsed()
	while _obdemo_i < beats.size():
		var beat := String(beats[_obdemo_i])
		if not _ob_beat_seen.has(beat) or now < float(_ob_beat_seen[beat]) + 1.0:
			return
		_obdemo_fade[beat] = ui.toast_shows_key(String(ONBOARD_KEYS[beat]))
		match _obdemo_i:
			0:
				_on_content_body(player, "hut")          # the walk-up discover handler
			1:
				var e = null
				for r in residents:
					if String(r.res.id) == "res_maren":
						e = r
				talk_res = e
				talk_line = 0
				var conv := _conversation(e.res)
				talk_lines = conv.lines
				talk_key = String(conv.key)
				talk_step = conv.step
				talk_finish = bool(conv.finish)
				_finish_talk()                            # the real dismissal path
			2:
				_rit_finish()                             # the real ritual completion
		_obdemo_i += 1
	if now < float(_ob_beat_seen.get("pot", 0.0)) + 2.0:
		return
	print("OBDEMO fade=%d/%d/%d (1 = the beat was on screen and retired on its event)" % [
		int(_obdemo_fade.get("walk", false)), int(_obdemo_fade.get("talk", false)),
		int(_obdemo_fade.get("pot", false))])
	var good: bool = _ob_find and _ob_res and _ob_rit
	print("OBDEMO done flags=%d/%d/%d verdict=%s" % [
		int(_ob_find), int(_ob_res), int(_ob_rit), "PASS" if good else "FAIL"])
	get_tree().quit()


func _lantern_wanted() -> bool:
	if not player.has_lantern:
		return false
	var p: Vector3 = player.global_position
	if Island.depth(p.x, p.z) > 0.2:
		return true
	if p.y < -1.0:
		return true                      # under a roof: a cave floor is below the daylight line
	return day_k < 0.34                  # dusk: the lamp earns its keep before it is properly dark


func region_boot_report() -> void:
	var parts := PackedStringArray()
	for r in Island.REGIONS:
		parts.append("%s=%d" % [String(r.id), Island.region_count(String(r.id))])
	print("REGIONS %s" % [" ".join(parts)])


func _update_region() -> void:
	if player == null:
		return
	var reg := Island.region_at(player.global_position.x, player.global_position.z)
	if reg == region_now:
		return
	region_now = reg
	var nm := Island.region_name(reg)
	if world_time > 1.0:
		ui.show_toast(tr("ui.toast.region") % [tr(nm)])
	ui.set_region_legend(reg)
	print("REGION here=%s name=%s found=%d/%d" % [
		reg, tr(nm), region_found(reg), Island.region_count(reg)])


func region_found(region: String) -> int:
	var n := 0
	for e in Island.DISCOVERABLES:
		if String(e.get("region", "isle")) == region and SaveService.is_found(String(e.id)):
			n += 1
	return n


# ------------------------------------------------------------- phase 3 row 2: the feeltest
# --feeltest measures the three feel numbers (coyote window, stick deadzone, run threshold) on the
# engine's own clock. It exists because adb-injected taps cannot hit a 0.10 s window reliably
# (~30 ms jitter each way); this runs the same scenario deterministically on any build, feel armed
# or not, on desktop headless or the tablet. One FT line per probe, then FEELTEST done.
# The coyote scenario steps the player 1.3 m above spawn ground: with GRAVITY 24 and the -0.6
# ground-stick velocity that is a ~0.31 s fall, longer than jump-buffer(0.15) + press-at(0.06),
# so the no-coyote arm CANNOT land-jump from a surviving buffer and fake a pass.
# Phases after the leave-floor instant tick on PHYSICS time, not _process time: headless _process
# can run ~1800 fps and would sail through the 0.10 s coyote window between two physics ticks.
var _ft_on := false
var _runwalk_on := false    # M8: scripted run-latch walk (--runwalk)
var _rw_t := 0.0
var _rw_phase := 0
var _ft_phase := 0
var _ft_t := 0.0
var _ft_vy := 0.0
var _ft_jumped := false

func _physics_process(_delta: float) -> void:
	_feeltest_physics_step(_delta)
	if _padtest_on and ui != null:
		ui._padtest_step(_delta)

func _feeltest_physics_step(delta: float) -> void:
	if _ft_phase < 4:
		return
	_ft_t += delta
	match _ft_phase:
		4:
			if not player.is_on_floor():
				_ft_phase = 5
				_ft_t = 0.0
			elif _ft_t > 0.3:
				print("FT coyote_probe skipped=never_left_floor")
				print("FEELTEST done")
				_ft_on = false
				_ft_phase = 9
		5:
			if _ft_t >= 0.06:  # press inside the 0.10 s coyote window
				player.ui_jump = true
				_ft_phase = 6
				_ft_t = 0.0
		6:
			player.ui_jump = false  # two physics frames of ui_jump = exactly one jump_press
			_ft_phase = 7
			_ft_t = 0.0
		7:
			if player.velocity.y > _ft_vy:
				_ft_vy = player.velocity.y
			if _ft_vy > 1.0:  # only an applied jump goes positive; free fall never does
				_ft_jumped = true
			if player.is_on_floor() or _ft_t > 1.5:
				print("FT coyote_probe jumped=%d press_airtime=%.2f vy_peak=%.1f" % [
					1 if _ft_jumped else 0, 0.06, _ft_vy])
				print("FEELTEST done")
				_ft_on = false
				_ft_phase = 9

func _feeltest_step(delta: float) -> void:
	if not _ft_on or _ft_phase >= 4:
		return
	_ft_t += delta
	match _ft_phase:
		0:
			if _ft_t > 2.0:  # world assembled, nothing else steering the player
				player.ui_move = Vector2(0.80, 0.0)
				_ft_phase = 1
				_ft_t = 0.0
		1:
			# 55.0 accel reaches the target velocity well inside 0.7 s.
			if _ft_t > 0.7:
				print("FT run_probe v_in=0.80 speed=%.2f running=%d" % [
					Vector2(player.velocity.x, player.velocity.z).length(),
					1 if player.running else 0])
				player.ui_move = Vector2(0.10, 0.0)
				_ft_phase = 2
				_ft_t = 0.0
		2:
			if _ft_t > 0.7:
				print("FT deadzone_probe v_in=0.10 speed=%.2f" %
					Vector2(player.velocity.x, player.velocity.z).length())
				player.ui_move = Vector2.ZERO
				_ft_phase = 3
				_ft_t = 0.0
		3:
			if _ft_t > 0.6:  # let the released stick stop the body first
				player.global_position += Vector3(0.0, 1.3, 0.0)
				_ft_phase = 4
				_ft_t = 0.0


# ------------------------------------------------- M8: scripted run-latch walk (--runwalk)
# Pushes the virtual stick past the run threshold, holds, pulls back, pushes again, and
# prints the player's run state after each beat. In run_mode=toggle the log must read
# RUNTOGGLE latched=1, RUNNING s1 run=1, RUNNING s2 run=1 (latched, stick back at walk
# depth), RUNTOGGLE latched=0, RUNNING s3 run=0. In the shipped hold mode the same walk
# reads RUNNING s1 run=1, RUNNING s2 run=0, RUNNING s3 run=0 with no RUNTOGGLE line at
# all: the latch is opt-in and the default stays byte-identical.
func _runwalk_step(delta: float) -> void:
	if not _runwalk_on or _rw_phase >= 6:
		return
	_rw_t += delta
	match _rw_phase:
		0:
			if _rw_t > 2.0:   # world assembled; nothing else steers the player
				player.ui_move = Vector2(0.97, 0.0)
				_rw_phase = 1
				_rw_t = 0.0
		1:
			if _rw_t > 0.5:
				print("RUNNING s1 v=%.2f run=%d" % [
					Vector2(player.velocity.x, player.velocity.z).length(),
					1 if player.running else 0])
				player.ui_move = Vector2(0.40, 0.0)   # walk depth: past run threshold? no
				_rw_phase = 2
				_rw_t = 0.0
		2:
			if _rw_t > 0.8:
				print("RUNNING s2 v=%.2f run=%d" % [
					Vector2(player.velocity.x, player.velocity.z).length(),
					1 if player.running else 0])
				player.ui_move = Vector2(0.97, 0.0)   # second push: unlatch (toggle) / hold
				_rw_phase = 3
				_rw_t = 0.0
		3:
			if _rw_t > 0.5:
				print("RUNNING s3 v=%.2f run=%d" % [
					Vector2(player.velocity.x, player.velocity.z).length(),
					1 if player.running else 0])
				player.ui_move = Vector2.ZERO
				_rw_phase = 4
				_rw_t = 0.0
		4:
			if _rw_t > 0.8:
				print("RUNNING s4 v=%.2f run=%d" % [
					Vector2(player.velocity.x, player.velocity.z).length(),
					1 if player.running else 0])
				print("RUNWALK done mode=%s" % str(SaveService.setting("run_mode")))
				_rw_phase = 6   # done; harness quits


# ---------------------------------------------------------------- M5: two-pointer Talk
# The Phase-3 injector proved a jump tap fires under a held walk finger, but it could never
# stage an NPC in earshot, so the TALK half of that path stayed "same Button class, unmeasured"
# (POLISH-REPORT row-1 close). --npc closes the staging gap; --twotalk turns it into a
# deterministic case that runs anywhere: the player is dropped beside resident 0, then two
# synthesized fingers press the SHIPPED routing - stick DOWN+drag on pointer 0 (walk held),
# press+release over the live TALK Button on pointer 1, twice. The verdict is the conversation
# state (opened, then one line advanced past the 300 ms double-arrival guard), never an input
# event. Headless desktop and the tablet run the same phases; quits on done like every other
# scripted dev mode.
var _tt_on := false
var _tt_phase := 0
var _tt_t := 0.0
var _tt_walk := 0.0
var _tt_lines := 0
var _tt_press := Vector2.ZERO
var _tt_rest := Vector2.ZERO


func _tt_touch(idx: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = idx
	e.position = pos
	e.pressed = down
	Input.parse_input_event(e)


func _tt_drag(idx: int, pos: Vector2, from: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = idx
	e.position = pos
	e.relative = pos - from
	Input.parse_input_event(e)


func _tt_fail(why: String) -> void:
	print("TWOTALK done pass=0 fail=%s phase=%d walk=%.2f target=%s" % [
		why, _tt_phase, _tt_walk, "none" if talk_res == null else String(talk_res.res.id)])
	_tt_on = false
	get_tree().quit()


func _tt_step(delta: float) -> void:
	if not _tt_on:
		return
	_tt_t += delta
	match _tt_phase:
		0:
			# Stage first: --npc drops the player beside resident 0, and the Button only
			# exists once it is in earshot. 10 s of grace covers a slow tablet boot.
			if ui != null and ui.talk_btn != null and ui.talk_btn.visible and talk_res != null:
				_tt_press = ui._screen_pt(ui.talk_btn)   # the space real touches arrive in
				_tt_rest = ui.stick_rest_ev()
				print("TWOTALK geom rest=%d,%d press=%d,%d scale=%.3f joy_r=%.0f" % [
					int(_tt_rest.x), int(_tt_rest.y), int(_tt_press.x), int(_tt_press.y),
					ui._ui_scale(), ui.joy_r])
				_tt_phase = 1
				_tt_t = 0.0
			elif _tt_t > 10.0:
				_tt_fail("never_in_earshot")
		1:
			if _tt_t > 0.1:
				_tt_touch(0, _tt_rest, true)
				_tt_phase = 2
				_tt_t = 0.0
		2:
			if _tt_t > 0.05:
				# Push the stick to the injector's scripted walk: ui_move 0.78, rescaled to
				# exactly the 0.75 run threshold, so the held finger walks and never runs.
				# joy_r is authored px; parse_input_event positions are window px, so the
				# offset joins the rest point in the SAME space the events travel in
				# (measured: Controls receive ev.position / _ui_scale, headless and tablet).
				var p: Vector2 = _tt_rest + Vector2(0.78 * ui.joy_r, 0.0) * ui._ui_scale()
				_tt_drag(0, p, _tt_rest)
				_tt_rest = p
				_tt_phase = 3
				_tt_t = 0.0
		3:
			# "Stick held" only counts if the game is actually walking on it.
			_tt_walk = player.ui_move.length()
			if _tt_walk > 0.5:
				_tt_phase = 4
				_tt_t = 0.0
			elif _tt_t > 1.0:
				_tt_fail("stick_never_walked")
		4:
			# One short step of the scripted walk: the finger-B target was captured standing
			# still, and a strafe of ~0.3 s keeps the resident well inside the 4.2 m earshot.
			if _tt_t > 0.15:
				_tt_touch(1, _tt_press, true)
				_tt_phase = 5
				_tt_t = 0.0
		5:
			# Two frames of held press, then release inside the Button - what a thumb does.
			_tt_touch(1, _tt_press, false)
			_tt_phase = 6
			_tt_t = 0.0
		6:
			if ui.dialogue_open():
				print("TWOTALK open=1 target=%s walk=%.2f" % [
					String(talk_res.res.id), _tt_walk])
				_tt_lines = talk_lines.size()
				_tt_phase = 7
				_tt_t = 0.0
			elif _tt_t > 1.0:
				_tt_fail("press1_no_dialogue")
		7:
			# Past the 300 ms double-arrival guard, tap again: the verdict is a conversation
			# that advances, not a panel that opened and froze.
			if _tt_t > 0.5:
				_tt_touch(1, _tt_press, true)
				_tt_phase = 8
				_tt_t = 0.0
		8:
			_tt_touch(1, _tt_press, false)
			_tt_phase = 9
			_tt_t = 0.0
		9:
			if _tt_t > 0.3:
				var adv := 1 if talk_line == 1 else 0
				print("TWOTALK advance=%d line=%d/%d" % [adv, talk_line + 1, _tt_lines])
				_tt_touch(0, _tt_rest, false)  # release the walk last: the stick held throughout
				if adv == 1:
					print("TWOTALK done pass=1 pointers=2 walk=%.2f lines=%d (stick on 0, TALK taps on 1)" % [
						_tt_walk, _tt_lines])
					_tt_on = false
					get_tree().quit()
				else:
					_tt_fail("press2_no_advance")
		_:
			if _tt_t > 5.0:
				_tt_fail("stalled")


# ---------------------------------------------------------------- phase 3 row 3: gamepad
# InputMap registration happens at RUNTIME (not in project.godot) for one reason: --nopad can
# then arm the exact key/touch-only build back for attribution - an InputMap baked into the
# project file could not be A/B-ed away. Godot 4 unified pad indices were PROBED against this
# engine build, not assumed from Xbox layout: A/B/X/Y = 0/1/2/3, BACK=4, GUIDE=5, START=6,
# LEFT_SHOULDER(L1)=9, RIGHT_SHOULDER(R1)=10, dpad 11-14.
var pad_enabled := true
var _dev_print := false     # M10b: --devprint arms STARS/MARK/PERF; release builds print none
var _hud_classic := false
var _map_classic := false
var _stam_pin := -1.0
var _glyph_on := true          # --noglyph pins prompts to touch wording (row 4 back-arm)
var _padtest_on := false
var _pt_phase := 0

# --- phase 4 item 1: who owns the video memory (measured, not hypothesised) --------------
# The finding Phase 3 left behind: hiding the HUD drops reported video memory 212.7 -> 79.9
# MB, and nobody had said WHAT inside the CanvasLayer holds it. This harness samples the three
# counters this engine actually exposes (the full/static/dynamic/vertex split the report asked
# for does not exist in 4.7.2 - probed, recorded), takes a texture census of the HUD subtree,
# then hides the HUD and re-samples, so "what the CanvasLayer holds" is a delta, and the
# census says which textures inside it are big enough to matter.
var _vrep_on := false
var _vrep_t := 0.0
var _vrep_phase := 0
var _vrep_video0 := 0.0
var _vrep_deep0 := 0.0
var _vrep_freed_at := 0

func _vram_sample(tag: String) -> float:
	# The `Rendering` singleton is not exposed to GDScript in this engine build (parse error;
	# AGENTS rule: probe, never assume). The Performance monitors carry the same three counters.
	var vid: float = Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)
	var tex: float = Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)
	var buf: float = Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED)
	print("VRAM %s video=%.1fMB texture=%.1fMB buffer=%.1fMB" % [
		tag, vid / 1048576.0, tex / 1048576.0, buf / 1048576.0])
	return vid

func _vramreport_step(delta: float) -> void:
	if not _vrep_on:
		return
	_vrep_t += delta
	match _vrep_phase:
		0:
			if _vrep_t > 3.0:
				_vrep_t = 0.0
				_vrep_phase = 1
				_vrep_video0 = _vram_sample("full")
				var rows := []
				_vram_walk(ui, {}, rows)
				rows.sort_custom(func(a, b) -> bool: return int(a[0]) > int(b[0]))
				for i in mini(rows.size(), 12):
					print("VRAM tex %s" % rows[i][1])
				var tot := 0
				for r in rows:
					tot += int(r[0])
				print("VRAM census n=%d est_total=%.1fMB (estimate = w*h*4; imported textures may be VRAM-compressed smaller)" % [
					rows.size(), tot / 1024.0 / 1024.0])
		1:
			if _vrep_t > 1.0:
				ui.hide()
				_vrep_t = 0.0
				_vrep_phase = 2
		2:
			if _vrep_t > 2.5:
				var v := _vram_sample("nohud")
				print("VRAM hud_holds=%.1fMB (video %.1f -> %.1f)" % [
					(_vrep_video0 - v) / 1048576.0, _vrep_video0 / 1048576.0, v / 1048576.0])
				ui.show()
				_vrep_t = 0.0
				_vrep_phase = 3
		3:
			if _vrep_t > 2.5:
				_vram_sample("reshown")
				# The old 133 MB finding was made deep in a session, not at spawn. Fonts get
				# rasterised into atlases and panels upload styleboxes on first use, so a 3 s
				# sample cannot see them: open everything heavy, then wait out a session.
				ui._toggle_journal()
				ui._toggle_fullmap()
				_vrep_t = 0.0
				_vrep_phase = 4
		4:
			if _vrep_t > 2.0:
				var v4 := _vram_sample("panels_open")
				var rows4 := []
				_vram_walk(ui, {}, rows4)
				rows4.sort_custom(func(a, b) -> bool: return int(a[0]) > int(b[0]))
				for i in mini(rows4.size(), 12):
					print("VRAM tex4 %s" % rows4[i][1])
				var bt: Texture2D = ui.base_tex
				if bt != null:
					print("VRAM atlas_base %dx%d est=%.2fMB (read from ui.base_tex, not the walk: the walk's reach depends on what has materialised when it runs)" % [
						bt.get_width(), bt.get_height(), bt.get_width() * bt.get_height() * 4.0 / 1048576.0])
				ui._toggle_journal()
				ui._toggle_fullmap()
				_vrep_t = 0.0
				_vrep_phase = 5
				_vrep_deep0 = v4
		5:
			if _vrep_t > 25.0:
				_vram_sample("t30")
				ui.hide()
				_vrep_t = 0.0
				_vrep_phase = 6
		6:
			if _vrep_t > 2.5:
				var v6 := _vram_sample("nohud_t30")
				print("VRAM hud_holds_t30=%.1fMB (video %.1f -> %.1f)" % [
					(v6 - _vrep_deep0) * -1.0 / 1048576.0, _vrep_deep0 / 1048576.0, v6 / 1048576.0])
				ui.show()
				# The old 133 MB finding may have measured FREEING (which drops theme/font
				# references), not hiding. Measure that difference too, last, since it is
				# irreversible: after this there is no HUD to put back.
				_vrep_freed_at = Time.get_ticks_msec()
				ui.queue_free()
				ui = null
				_vrep_t = 0.0
				_vrep_phase = 7
		7:
			if _vrep_t > 3.0:
				var v7 := _vram_sample("ui_freed")
				print("VRAM ui_freed_delta=%.1fMB vs panels_open baseline" % [
					(_vrep_deep0 - v7) / 1048576.0])
				print("VRAM done")
				_vrep_on = false

func _vram_walk(n: Node, seen: Dictionary, rows: Array) -> void:
	# Every texture the HUD subtree can reach: node properties typed Texture2D (image, icon,
	# fog, base ...), StyleBox textures on theme overrides, and SubViewport render targets.
	if n is SubViewport:
		var vt: Texture2D = (n as SubViewport).get_texture()
		if vt != null:
			var vkb := vt.get_width() * vt.get_height() * 4 / 1024.0
			rows.append([int(vkb), "VIEWPORT %s %dx%d est=%.1fMB" % [
				n.get_path(), vt.get_width(), vt.get_height(), vkb / 1024.0]])
	if n is CanvasItem:
		for p in n.get_property_list():
			if p.type != TYPE_OBJECT or p.usage == PROPERTY_USAGE_NONE or int(p.usage) & 0x80000000:
				continue
			var v = n.get(p.name)
			if v is Texture2D and not seen.has(v.get_instance_id()):
				seen[v.get_instance_id()] = true
				var kb: int = v.get_width() * v.get_height() * 4 / 1024
				rows.append([kb, "%s@%s.%s %dx%d est=%.2fMB" % [
					v.get_class(), n.get_path(), p.name, v.get_width(), v.get_height(), kb / 1024.0]])
		for ov in ["normal", "hover", "pressed", "panel", "disabled", "focus"]:
			var sb := _theme_override_sb(n, ov)
			if sb != null:
				for sp in sb.get_property_list():
					if sp.type == TYPE_OBJECT and not String(sp.get("class", "")).is_empty():
						var st = sb.get(sp.name)
						if st is Texture2D and not seen.has(st.get_instance_id()):
							seen[st.get_instance_id()] = true
							var kb2: int = st.get_width() * st.get_height() * 4 / 1024
							rows.append([kb2, "%s@%s[sb:%s].%s %dx%d est=%.2fMB" % [
								st.get_class(), n.get_path(), ov, sp.name, st.get_width(), st.get_height(), kb2 / 1024.0]])
	for c in n.get_children():
		_vram_walk(c, seen, rows)

func _theme_override_sb(n: Node, which: String) -> StyleBox:
	if not (n is Control):
		return null
	var c := n as Control
	if c.has_theme_stylebox_override(which):
		# NB: get_theme_stylebox_override does not exist in this build (measured); the
		# effective getter is get_theme_stylebox, reached only when an override exists.
		return c.get_theme_stylebox(which) as StyleBox
	return null

func _pt_axis(axis: int, val: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = val
	Input.parse_input_event(e)

func _pt_jb(idx: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = idx
	e.pressed = down
	Input.parse_input_event(e)

func _register_pad_maps() -> void:
	var jm := func(axis: int, val: float) -> InputEventJoypadMotion:
		var e := InputEventJoypadMotion.new()
		e.device = -1
		e.axis = axis
		e.axis_value = val
		return e
	var jb := func(idx: int) -> InputEventJoypadButton:
		var e := InputEventJoypadButton.new()
		e.device = -1
		e.button_index = idx
		return e
	var jk := func(code: int) -> InputEventKey:
		var e := InputEventKey.new()
		e.keycode = code
		return e
	var add := func(action: String, evs: Array) -> void:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for e in evs:
			InputMap.action_add_event(action, e)
	# Left stick joins the existing keyboard movement actions, so player.gd needs no pad branch.
	add.call("move_forward", [jm.call(1, -1.0)])
	add.call("move_back", [jm.call(1, 1.0)])
	add.call("move_left", [jm.call(0, -1.0)])
	add.call("move_right", [jm.call(0, 1.0)])
	add.call("jump", [jb.call(JOY_BUTTON_A)])      # hold off-ground = glide, same as touch
	add.call("run", [jb.call(JOY_BUTTON_X)])
	add.call("talk", [jk.call(KEY_E), jb.call(JOY_BUTTON_Y)])
	add.call("journal", [jk.call(KEY_J), jb.call(JOY_BUTTON_LEFT_SHOULDER)])
	add.call("atlas", [jk.call(KEY_TAB), jb.call(JOY_BUTTON_RIGHT_SHOULDER)])
	add.call("pad_settings", [jb.call(JOY_BUTTON_START)])
	# Right stick look; consumed by ui_layer's pad poll (rad/s conversion lives there).
	add.call("look_left", [jm.call(2, -1.0)])
	add.call("look_right", [jm.call(2, 1.0)])
	add.call("look_up", [jm.call(3, -1.0)])
	add.call("look_down", [jm.call(3, 1.0)])
	# Menu navigation: dpad + A/B join the built-in ui_* actions the manual focus model reads.
	add.call("ui_accept", [jb.call(JOY_BUTTON_A)])
	add.call("ui_cancel", [jb.call(JOY_BUTTON_B)])
	add.call("ui_up", [jb.call(JOY_BUTTON_DPAD_UP)])
	add.call("ui_down", [jb.call(JOY_BUTTON_DPAD_DOWN)])
	add.call("ui_left", [jb.call(JOY_BUTTON_DPAD_LEFT)])
	add.call("ui_right", [jb.call(JOY_BUTTON_DPAD_RIGHT)])

# --------------------------------------------------------------------------- rituals
# M11: the slice-of-life layer (docs/SLICE-OF-LIFE.md). One ritual ships: Pell's soup
# pot at the harbour. This section owns the world props and the three-step state
# machine; availability itself lives ONLY in SaveService.ritual_state/can_do/do_ritual,
# so no UI path can double-spend a day. The grammar the other four rituals will copy:
# prompt -> panel -> machine -> one line + one journal note + one object for today.

const RIT_REACH := 3.4   # metres to the pot that raise the prompt


func _build_rituals() -> void:
	rit_pot = Node3D.new()
	add_child(rit_pot)
	var base := Vector3(INF, 0.0, INF)
	for e in residents:
		if String(e.res.id) == "res_pell":
			var p: Vector3 = e.node.global_position
			# A few steps along +X from his post, snapped to the same kind of ground a
			# resident stands on, so tending the pot never blocks his story post.
			base = Island.snap_to_land(p.x + 3.4, p.z + 1.2, 1.2, 20.0)
			if not is_inf(base.x):
				_rit_park_dir = (Vector3(base.x - p.x, 0.0, base.z - p.z).normalized()
					if base != p else Vector3(1.0, 0.0, 0.0))
			break
	if is_inf(base.x):
		push_warning("ritual pot has no ground; the daily layer stays silent this run")
		print("FAIL ritual pot has no landing; prompts suppressed")
		rit_pot.queue_free()
		rit_pot = null   # every reader below guards on this: no props, no prompt, no crash
		return
	rit_pot.position = base
	_rit_pot_pos = base
	Art.mesh_node(Art.cyl(1.05, 1.05, 0.12, 12), Art.mat(Color(0.48, 0.46, 0.44)),
		Art.xform(Vector3(0, 0.06, 0)), rit_pot)                       # hot stone circle
	for a in range(6):
		Art.mesh_node(Art.box(0.34, 0.22, 0.34), Art.mat(Color(0.56, 0.52, 0.48)),
			Art.xform(Vector3(cos(a * TAU / 6.0) * 0.78, 0.20, sin(a * TAU / 6.0) * 0.78)),
			rit_pot)
	Art.mesh_node(Art.cyl(0.62, 0.52, 0.72, 12), Art.mat(Color(0.26, 0.24, 0.23)),
		Art.xform(Vector3(0, 0.62, 0)), rit_pot)                       # the pot
	Art.mesh_node(Art.cyl(0.50, 0.50, 0.06, 12), Art.mat(Color(0.85, 0.80, 0.70)),
		Art.xform(Vector3(0, 1.00, 0)), rit_pot)                       # chalk-marked lid
	# Today's object: a bowl by the pot, only ever visible on a shared day.
	_rit_bowl = Node3D.new()
	Art.mesh_node(Art.cyl(0.30, 0.18, 0.20, 10), Art.mat(Color(0.80, 0.62, 0.36)),
		Art.xform(Vector3(0, 0.24, 1.15)), _rit_bowl)
	Art.mesh_node(Art.cyl(0.24, 0.24, 0.03, 10), Art.mat(Color(0.93, 0.78, 0.52), 0.35,
		Color(1.0, 0.85, 0.55)), Art.xform(Vector3(0, 0.34, 1.15)), _rit_bowl)
	_rit_bowl.visible = false
	rit_pot.add_child(_rit_bowl)
	# The habit mark (done_before): worn scuffs around the stones once count > 0.
	_rit_worn = Node3D.new()
	for a in range(4):
		Art.mesh_node(Art.box(0.5, 0.02, 0.16), Art.mat(Color(0.36, 0.32, 0.28)),
			Art.xform(Vector3(cos(a * 1.7) * 1.35, 0.13, sin(a * 1.7) * 1.35), a * 1.7),
			_rit_worn)
	_rit_worn.visible = false
	rit_pot.add_child(_rit_worn)
	# The warm glow the design promises for a shared day: the same evening-warm family
	# the harbour lamps use, kept small so the light budget barely notices it.
	_rit_glow = OmniLight3D.new()
	_rit_glow.position = Vector3(0, 1.1, 0.6)
	_rit_glow.light_energy = 0.7
	_rit_glow.light_color = Color(1.0, 0.78, 0.45)
	_rit_glow.omni_range = 4.0
	_rit_glow.visible = false
	rit_pot.add_child(_rit_glow)
	# M12: the four regional stands, same build pass, same prop grammar (today's
	# object + the habit mark), built off each ritual's discoverable anchor.
	_build_ritual_stands()


## One small prop cluster per new ritual, each with the soup pot's two persistent
## children: `today` (visible on a shared day) and `worn` (visible once ever done).
## Anchors are found-table positions of the ritual's discoverable, nudged so the
## stand never sits on the find trigger itself.
func _build_ritual_stands() -> void:
	for def in Rituals.all_rituals():
		var id := String(def.id)
		if id == Rituals.SOUP_ID:
			continue
		if not anchors.has(String(def.anchor)):
			print("FAIL ritual stand %s anchor %s missing; stand skipped" % [id, String(def.anchor)])
			continue
		var a: Vector3 = anchors[String(def.anchor)]
		var base := Island.snap_to_land(a.x + 2.0, a.z + 1.4, 1.2, 20.0)
		if is_inf(base.x):
			base = a
		var node := Node3D.new()
		node.position = base
		add_child(node)
		var kind := String(def.kind)
		if kind == "peat":
			for lv in 3:
				Art.mesh_node(Art.box(0.9 - float(lv) * 0.15, 0.24, 0.7 - float(lv) * 0.1),
					Art.mat(Color(0.30, 0.21, 0.16)),
					Art.xform(Vector3(0, 0.14 + float(lv) * 0.25, 0), float(lv) * 0.7), node)
		elif kind == "log":
			Art.mesh_node(Art.box(0.7, 0.9, 0.7), Art.mat(Color(0.48, 0.47, 0.46)),
				Art.xform(Vector3(0, 0.45, 0)), node)
			Art.mesh_node(Art.box(0.8, 0.06, 0.55), Art.mat(Color(0.62, 0.60, 0.56)),
				Art.xform(Vector3(0, 0.94, 0), 0.0, 1.0, Vector3(0.5, 0.0, 0.0)), node)
		elif id == Rituals.LOAF_ID:
			Art.mesh_node(Art.box(1.2, 1.0, 1.0), Art.mat(Color(0.52, 0.40, 0.30)),
				Art.xform(Vector3(0, 0.5, 0)), node)
			Art.mesh_node(Art.box(0.7, 0.6, 0.10), Art.mat(Color(0.16, 0.12, 0.10)),
				Art.xform(Vector3(0, 0.5, 0.55)), node)
		else:
			Art.mesh_node(Art.cyl(0.10, 0.13, 1.5, 7), Art.mat(Color(0.40, 0.30, 0.20)),
				Art.xform(Vector3(0, 0.75, 0)), node)
			Art.mesh_node(Art.box(0.6, 0.07, 0.16), Art.mat(Color(0.34, 0.26, 0.18)),
				Art.xform(Vector3(0.2, 1.35, 0)), node)
		# Today's object: the same warm family as the pot's bowl, per kind.
		var today := Node3D.new()
		match kind:
			"peat":
				Art.mesh_node(Art.box(1.0, 0.3, 0.8), Art.mat(Color(0.95, 0.55, 0.20), 0.9,
					Color(1.0, 0.62, 0.22)), Art.xform(Vector3(0, 0.9, 0)), today)
			"log":
				Art.mesh_node(Art.box(0.5, 0.03, 0.36), Art.mat(Color(0.93, 0.90, 0.80)),
					Art.xform(Vector3(0, 1.0, 0.05), 0.0, 0.4), today)
			_:
				if id == Rituals.LOAF_ID:
					Art.mesh_node(Art.sph(0.24, 8, 6), Art.mat(Color(0.80, 0.58, 0.32)),
						Art.xform(Vector3(0, 1.08, 0.30), 0.0, 1.0, Vector3(1.5, 0.0, 0.0)), today)
				else:
					Art.mesh_node(Art.sph(0.15, 8, 6), Art.mat(Color(1.0, 0.82, 0.45), 0.5,
						Color(1.0, 0.8, 0.4)), Art.xform(Vector3(0.48, 1.25, 0.0)), today)
		today.visible = false
		node.add_child(today)
		# The habit mark: scuffs once the place has ever been used.
		var worn := Node3D.new()
		for sc in 2:
			Art.mesh_node(Art.box(0.42, 0.02, 0.13), Art.mat(Color(0.36, 0.32, 0.28)),
				Art.xform(Vector3(cos(sc * 2.6) * 0.9, 0.02, sin(sc * 2.6) * 0.9), sc * 2.6), worn)
		worn.visible = false
		node.add_child(worn)
		# The peat fire is the only stand that gets a real light on a shared day:
		# the design's warmth, at the price of one OmniLight in the whole pass.
		var glow: OmniLight3D = null
		if kind == "peat":
			glow = OmniLight3D.new()
			glow.position = Vector3(0, 1.2, 0.4)
			glow.light_energy = 0.6
			glow.light_color = Color(1.0, 0.66, 0.35)
			glow.omni_range = 3.5
			glow.visible = false
			node.add_child(glow)
		_rit5_stands[id] = {node = node, pos = base, today = today, worn = worn, glow = glow}
		# A ritual ever kept belongs on the atlas where it is kept from; the stamp
		# itself only lands on the day it is completed (see _rit5_finish).
		if SaveService.ritual_count(id) > 0:
			Atlas.register_landmark(id, base.x, base.z, Rituals.title_key(id), String(def.region))
		_rit5_update_props(id)


func _rit_state() -> Dictionary:
	var st := SaveService.ritual_state(Rituals.SOUP_ID, day)
	return {"id": Rituals.SOUP_ID,
		"state": "done_today" if st == "done_today" else "available",
		"want": Rituals.soup_want(day),
		"stir": _rit_stir,
		"phase": _rit_phase,
		"count": SaveService.ritual_count(Rituals.SOUP_ID)}


func _rit_update_props() -> void:
	if rit_pot == null:
		return
	var done_today := SaveService.ritual_state(Rituals.SOUP_ID, day) == "done_today"
	_rit_bowl.visible = done_today
	_rit_glow.visible = done_today
	_rit_worn.visible = SaveService.ritual_count(Rituals.SOUP_ID) > 0
	# The acceptance bar says "the world object changes"; this line is its receipt at
	# boot, at the finish and at dawn, so the evidence files can prove the props moved.
	print("RITPROP bowl=%d glow=%d worn=%d day=%d" % [
		int(done_today), int(done_today), int(_rit_worn.visible), day])


func _rit_boot_report() -> void:
	if rit_pot == null:
		return
	var st := _rit_state()
	print("RITUAL harbor_soup state=%s day=%d count=%d" % [
		String(st.state), day, int(st.count)])
	_rit_update_props()


func _update_ritual(delta: float) -> void:
	if rit_pot != null and _dev_rit_tp > 0.0:
		# --ritwalk: hold the player on the far side of the pot (clear of Pell's earshot,
		# inside the pot's reach) until the prompt is provably on screen, then release.
		_dev_rit_tp -= delta
		var pk := _rit_pot_pos + _rit_park_dir * 2.2
		pk.y = _rit_pot_pos.y
		player.global_position = pk
		rig.face_dir((_rit_pot_pos - player.global_position))
		if not _rit_walk_ab and ui.rit_btn.visible:
			_rit_walk_ab = true
			var pp: Vector2 = ui.ritual_prompt_pt()
			print("AB ritwalk=1 stage=pot prompt=%d,%d verdict=prompt_visible" % [
				int(pp.x), int(pp.y)])
		elif _dev_rit_tp <= 0.0 and not _rit_walk_ab:
			_rit_walk_ab = true   # report the failure once; the gate reads it as FAIL
			print("FAIL ritwalk prompt never appeared (near=%d dlg=%d)" % [
				int(_rit_near), int(ui.dialogue_open())])
	elif _dev_rit_tp > 0.0 and _rit5_stands.has(_dev_rit_target):
		# M12: the same hold at any of the four new stands.
		_dev_rit_tp -= delta
		var sp: Vector3 = _rit5_stands[_dev_rit_target].pos
		var raw := sp + Vector3(2.0, 0.0, 2.0)
		var park := Island.snap_to_land(raw.x, raw.z, 1.6, 26.0)
		if is_inf(park.x) or park.distance_to(sp) > RIT_REACH - 0.3:
			park = raw   # the stand itself is on land; stay inside reach
		player.global_position = park
		rig.face_dir(sp - player.global_position)
		if not _rit_walk_ab and ui.rit_btn.visible:
			_rit_walk_ab = true
			var pp5: Vector2 = ui.ritual_prompt_pt()
			print("AB ritwalk=1 stage=%s prompt=%d,%d verdict=prompt_visible" % [
				_dev_rit_target, int(pp5.x), int(pp5.y)])
		elif _dev_rit_tp <= 0.0 and not _rit_walk_ab:
			_rit_walk_ab = true
			print("FAIL ritwalk prompt never appeared (target=%s dlg=%d)" % [
				_dev_rit_target, int(ui.dialogue_open())])
	# The five stands share one prompt anchor; only the nearest one within reach may
	# raise it, so TEND never points at two places at once.
	var near_id := ""
	var near_d := RIT_REACH + 0.01
	if rit_pot != null:
		var ds := player.global_position.distance_to(_rit_pot_pos)
		if ds <= RIT_REACH:
			near_id = Rituals.SOUP_ID
			near_d = ds
	for id in _rit5_stands:
		var d5: float = player.global_position.distance_to(_rit5_stands[id].pos)
		if d5 < near_d:
			near_id = String(id)
			near_d = d5
	if ui.dialogue_open() or ui.ritual_open():
		near_id = ""
	_near_rit_id = near_id
	if near_id == Rituals.SOUP_ID:
		var near: bool = true
		if near != _rit_near:
			_rit_near = near
			print("RIT near pot dist=%.1f" % near_d)
		ui.set_ritual(true, String(_rit_state().state))
		if not _rit_prompt_reported():
			var pp2: Vector2 = ui.ritual_prompt_pt()
			_rit_prompt_mark()
			print("RITPROMPT tend=%d,%d state=%s day=%d count=%d" % [
				int(pp2.x), int(pp2.y), String(_rit_state().state), day,
				SaveService.ritual_count(Rituals.SOUP_ID)])
	elif near_id != "":
		_rit_near = false
		var st5 := _rit5_state(near_id)
		ui.set_ritual(true, String(st5.state))
		var key5 := "%d:%s" % [day, String(st5.state)]
		if String(_rit5_prompt_keys.get(near_id, "")) != key5:
			_rit5_prompt_keys[near_id] = key5
			var pp3: Vector2 = ui.ritual_prompt_pt()
			print("RITPROMPT id=%s tend=%d,%d state=%s day=%d count=%d" % [
				near_id, int(pp3.x), int(pp3.y), String(st5.state), day, int(st5.count)])
	else:
		if rit_pot == null:
			return
		var d := player.global_position.distance_to(_rit_pot_pos)
		var near2: bool = d <= RIT_REACH and not ui.dialogue_open()
		if near2 != _rit_near:
			_rit_near = near2
			# M13: both edges print. "RIT near pot" is the harness contract for "the pill
			# just came up"; its twin "RIT far pot" says "the pill just went down", so a
			# walker whose stride crossed the ring mid-step can tell it has walked off
			# again (batch 12 tapped an already-vanished pill six times) and back up into
			# it. The gate's [25] leg reads neither line, only RITPROMPT/RITPANEL.
			print("RIT %s pot dist=%.1f" % ["near" if near2 else "far", d])
		ui.set_ritual(_rit_near, String(_rit_state().state))
		if _rit_near and not _rit_prompt_reported():
			var pp4: Vector2 = ui.ritual_prompt_pt()
			_rit_prompt_mark()
			print("RITPROMPT tend=%d,%d state=%s day=%d count=%d" % [
				int(pp4.x), int(pp4.y), String(_rit_state().state), day,
				SaveService.ritual_count(Rituals.SOUP_ID)])
	_rit_test_step(delta)


var _rit_prompt_key := ""


func _rit_prompt_reported() -> bool:
	return _rit_prompt_key == "%d:%s" % [day, SaveService.ritual_state(Rituals.SOUP_ID, day)]


func _rit_prompt_mark() -> void:
	_rit_prompt_key = "%d:%s" % [day, SaveService.ritual_state(Rituals.SOUP_ID, day)]


func on_ritual_pressed() -> void:
	if ui.ritual_open() or _near_rit_id == "":
		return
	if _near_rit_id == Rituals.SOUP_ID:
		if rit_pot == null:
			return
		var st := _rit_state()
		print("RITUAL open state=%s want=%s skip=%d day=%d count=%d" % [
			String(st.state), String(st.want),
			1 if int(st.count) > 0 and st.state == "available" else 0,
			day, int(st.count)])
		ui.open_ritual(st, {
			pick = Callable(self, "ritual_pick"),
			stir = Callable(self, "ritual_stir"),
			ladle = Callable(self, "ritual_ladle"),
			skip = Callable(self, "ritual_skip")})
		return
	# M12: one sheet for the four regional rituals; the open line keeps RITUAL open's
	# prefix so any grep for the soup's line still finds a ritual opening.
	var id := _near_rit_id
	var st5 := _rit5_state(id)
	print("RITUAL open id=%s state=%s kind=%s day=%d count=%d" % [
		id, String(st5.state), String(st5.kind), day, int(st5.count)])
	ui.open_ritual(st5, {press = Callable(self, "ritual5_press").bind(id)})


func ritual_pick(ing: String) -> void:
	var st := _rit_state()
	if st.state != "available" or _rit_phase != "choose":
		return
	var ok: bool = ing == String(st.want)
	print("RITUAL pick ok=%d want=%s got=%s" % [int(ok), String(st.want), ing])
	if not ok:
		# Resets the ritual, punishes nothing: back to step one, chalk still there,
		# no state written anywhere.
		_rit_phase = "choose"
		_rit_stir = 0
		print("RITUAL mistake -> reset phase=choose day=%d" % day)
		ui.refresh_ritual(_rit_state())
		return
	_rit_phase = "stir"
	_rit_stir = 0
	ui.refresh_ritual(_rit_state())


func ritual_stir() -> void:
	var st := _rit_state()
	if st.state != "available" or _rit_phase != "stir":
		return
	_rit_stir += 1
	print("RITUAL stir n=%d" % _rit_stir)
	if _rit_stir >= 3:
		_rit_phase = "ladle"
	ui.refresh_ritual(_rit_state())


func ritual_ladle() -> void:
	if _rit_state().state != "available" or _rit_phase != "ladle":
		return
	_rit_finish()


func ritual_skip() -> void:
	# The courtesy, not the gate: one press runs the whole day, and only once the pot
	# is a habit (count > 0), which is why the panel only ever offers it then.
	if _rit_state().state != "available":
		return
	print("RITUAL skip day=%d count=%d" % [day, SaveService.ritual_count(Rituals.SOUP_ID) + 1])
	_rit_finish()


func _rit_finish() -> void:
	if not SaveService.do_ritual(Rituals.SOUP_ID, day):
		return   # the service refused (already done today); it logged why
	var count := SaveService.ritual_count(Rituals.SOUP_ID)
	print("RITUAL done id=harbor_soup day=%d count=%d journal=1" % [day, count])
	_onboard("ritual", Rituals.SOUP_ID)
	_rit_phase = "choose"
	_rit_stir = 0
	ui.close_ritual()
	_rit_update_props()
	# The ritual's one line of dialogue, then the toast, exactly as designed. The
	# dialogue carries the sentence; NEXT retires it (see on_talk_pressed's guard).
	_rit_line_open = true
	ui.open_dialogue(tr("res.res_pell.name"), tr(Rituals.soup_line(count)), true)
	ui.show_toast(tr("ui.toast.ritual"))
	_vibrate("talk", 25)
	ui.set_ritual(_rit_near, "done_today")


func _ritual_dawn() -> void:
	if rit_pot == null:
		return
	_rit_phase = "choose"
	_rit_stir = 0
	_rit_update_props()   # the bowl and glow go dark; availability derives from the day
	print("RITUAL dawn day=%d available=harbor_soup" % day)
	# M12: the same dawn reset for the four new stands - one day, one roll, one line
	# each, appended after the soup's byte-identical row.
	for id in _rit5_stands:
		_rit5_press[id] = 0
		_rit5_update_props(String(id))
		print("RITUAL dawn day=%d available=%s" % [day, String(id)])


# ---------------------------------------------------------------- M12: the four
# regional rituals. The state machine is one shared press path: the panel draws, the
# press lands here, SaveService decides (it already refuses a second same-day write for
# any id), and the reward grammar is the soup pot's: one journal note (its rows), one
# line of dialogue, one persistent world change, one toast, one atlas stamp.

func _rit5_state(id: String) -> Dictionary:
	var def := Rituals.def_of(id)
	return {"id": id,
		"state": "done_today" if SaveService.ritual_state(id, day) == "done_today" else "available",
		"kind": String(def.get("kind", "")),
		"press": int(_rit5_press.get(id, 0)),
		"wants": Rituals.presses_wanted(id),
		"count": SaveService.ritual_count(id)}


func _rit5_update_props(id: String) -> void:
	if not _rit5_stands.has(id):
		return
	var s: Dictionary = _rit5_stands[id]
	var done_today := SaveService.ritual_state(id, day) == "done_today"
	s.today.visible = done_today
	s.worn.visible = SaveService.ritual_count(id) > 0
	if s.glow != null:
		s.glow.visible = done_today
	print("RITPROP id=%s today=%d worn=%d day=%d" % [
		id, int(done_today), int(s.worn.visible), day])


func _rit5_boot_report() -> void:
	for id in _rit5_stands:
		print("RITUAL %s state=%s day=%d count=%d" % [String(id),
			String(_rit5_state(String(id)).state), day, SaveService.ritual_count(String(id))])


func ritual5_press(id: String) -> void:
	if not _rit5_stands.has(id) or not ui.ritual_open():
		return
	var st := _rit5_state(id)
	if st.state != "available":
		return
	var n := int(_rit5_press.get(id, 0)) + 1
	_rit5_press[id] = n
	print("RITUAL press id=%s n=%d wants=%d" % [id, n, int(st.wants)])
	if n >= Rituals.presses_wanted(id):
		_rit5_finish(id)
		return
	ui.refresh_ritual(_rit5_state(id))


func _rit5_finish(id: String) -> void:
	if not SaveService.do_ritual(id, day):
		return   # the service refused (already done today); it logged why
	var count := SaveService.ritual_count(id)
	print("RITUAL done id=%s day=%d count=%d journal=1" % [id, day, count])
	_onboard("ritual", id)
	_rit5_press[id] = 0
	ui.close_ritual()
	_rit5_update_props(id)
	# One line of dialogue from the resident who lives there, then the toast: the
	# soup pot's grammar, unchanged in shape for all four new rituals. The prompt
	# flip to LOOK waits for _update_ritual's next frame: ui.set_ritual is owned by
	# the per-frame pass, and calling it here would fight it.
	var who := Rituals.speaker_key(id)
	if who != "":
		_rit_line_open = true
		ui.open_dialogue(tr(who), tr(Rituals.line_key(id, count)), true)
	ui.show_toast(tr(Rituals.toast_key(id)))
	_vibrate("talk", 25)
	var s: Dictionary = _rit5_stands.get(id, {})
	if not s.is_empty():
		Atlas.register_landmark(id, float(s.pos.x), float(s.pos.z), Rituals.title_key(id),
			String(Rituals.def_of(id).get("region", "isle")))
		Atlas.stamp_landmark(float(s.pos.x), float(s.pos.z), Color(0.85, 0.32, 0.2, 1.0))


# --ritualtest <mode>: the scripted desktop walk. Every action presses the REAL Button
# the panel just built (Signal.emit, the same signal a thumb raises), with a beat between
# steps so RITPANEL reports each layout the way the device gate will see it.
const RIT_TEST_BEAT := 0.45


func _rit_test_step(delta: float) -> void:
	if _rit_test == "":
		return
	if not _rit_test_ready:
		if not is_instance_valid(ui) or ui.rit_btn == null:
			return
		_rit_test_ready = true
		var steps: PackedStringArray = PackedStringArray()
		match _rit_test:
			"full":
				steps = PackedStringArray(
					["open", "pick.want", "stir", "stir", "stir", "ladle", "line",
						"journal", "save", "quit"])
			"wrong":
				steps = PackedStringArray(
					["open", "pick.wrong", "pick.want", "stir", "stir", "stir", "ladle",
						"line", "save", "quit"])
			"skip":
				steps = PackedStringArray(["open", "skip", "line", "journal", "save", "quit"])
			"look":
				steps = PackedStringArray(["open", "close", "save", "quit"])
			_:
				print("RITTEST FAIL unknown mode=%s (known: full wrong skip look)" % _rit_test)
				_rit_test = ""
				return
		_rit_test_steps = steps
		_rit_test_i = 0
		_rit_test_t = RIT_TEST_BEAT
	_rit_test_t -= delta
	if _rit_test_t > 0.0:
		return
	_rit_test_t = RIT_TEST_BEAT
	if _rit_test_i >= _rit_test_steps.size():
		return
	var step := String(_rit_test_steps[_rit_test_i])
	_rit_test_i += 1
	_rit_test_act(step)


func _rit_test_act(step: String) -> void:
	var want := Rituals.soup_want(day)
	match step:
		"open":
			on_ritual_pressed()
			print("RITTEST step=open panel=%d" % int(ui.ritual_open()))
		"pick.want":
			_press_rit_button("pick_" + want, step)
		"pick.wrong":
			var bad := "kelp"
			for ing in Rituals.SOUP_INGREDIENTS:
				if String(ing) != want:
					bad = String(ing)
					break
			_press_rit_button("pick_" + bad, step)
		"stir":
			_press_rit_button("stir", step)
		"ladle":
			_press_rit_button("ladle", step)
		"skip":
			_press_rit_button("skip", step)
		"line":
			if ui.dlg_next != null and ui.dialogue_open():
				ui.dlg_next.pressed.emit()
				print("RITTEST step=line ok=1")
			else:
				print("RITTEST FAIL step=line dialogue was not open")
		"journal":
			ui.open_journal()
			print("RITTEST step=journal open=%d" % int(ui.journal.visible))
		"close":
			ui.close_ritual()
			print("RITTEST step=close open=%d" % int(ui.ritual_open()))
		"save":
			SaveService.save_now()
			print("RITTEST step=save flushed")
		"quit":
			print("RITTEST done mode=%s verdict=done_line" % _rit_test)
			_rit_test = ""
			get_tree().quit()


func _press_rit_button(name: String, step: String) -> void:
	var b: Button = ui.ritual_button(name)
	if b == null:
		print("RITTEST FAIL step=%s button=%s absent (panel state wrong)" % [step, name])
		return
	b.pressed.emit()
	print("RITTEST step=%s button=%s pressed=1" % [step, name])


# ============================================================ M12b: the warmth pass
# Fifteen micro-interactions (three per region), readable keepsakes (the shelf's
# provenance lines), ten letters that arrive at the hut door after a story ends, and
# one gull that keeps harbour company. The grammar stays the slice-of-life one the
# rituals proved: one prompt, one short line, no journal entry, no reward, no state
# beyond the animation and the line. Letters are the only saved thing here, through
# the additive `flag:letter:<res>` key, restored to props at boot exactly like the
# keepsakes are.

const WARM_REACH := 3.2      # metres to a warmth prop that raise its prompt


## One authored prop per micro-interaction, within reach of its discoverable anchor's
## ground, and never on the find trigger itself (the stands' nudge rule). The prompt's
## proximity is measured to the PROP, so what the validator proves standable is exactly
## what the player walks to.
func _build_warmth() -> void:
	var wood := Art.mat(Color(0.50, 0.36, 0.22))
	var stone := Art.mat(Color(0.52, 0.50, 0.48))
	for def in Island.WARMTH:
		var id := String(def.id)
		var kind := String(def.kind)
		if not anchors.has(String(def.anchor)):
			print("FAIL warmth %s anchor %s missing; spot skipped" % [id, String(def.anchor)])
			continue
		var a: Vector3 = anchors[String(def.anchor)]
		var base := Island.snap_to_land(a.x + float(def.get("dx", 2.2)),
			a.z + float(def.get("dz", 1.6)), 1.4, 22.0)
		if is_inf(base.x):
			print("FAIL warmth %s has no standable ground near its anchor; spot skipped" % id)
			continue
		var node := Node3D.new()
		node.position = base
		add_child(node)
		match kind:
			"sit":
				Art.mesh_node(Art.box(1.1, 0.14, 0.42), wood, Art.xform(Vector3(0, 0.44, 0)), node)
				Art.mesh_node(Art.box(0.12, 0.44, 0.36), wood, Art.xform(Vector3(-0.42, 0.22, 0)), node)
				Art.mesh_node(Art.box(0.12, 0.44, 0.36), wood, Art.xform(Vector3(0.42, 0.22, 0)), node)
			"lean":
				Art.mesh_node(Art.box(0.34, 1.7, 0.24), stone,
					Transform3D(Basis(Vector3.RIGHT, -0.14), Vector3(0, 0.85, 0)), node)
				Art.mesh_node(Art.box(1.5, 0.3, 1.0), stone, Art.xform(Vector3(0, 0.15, 0)), node)
			"ring":
				Art.mesh_node(Art.cyl(0.06, 0.06, 1.7, 6), stone, Art.xform(Vector3(0, 0.85, 0)), node)
				var bell := Node3D.new()
				bell.position = Vector3(0, 1.62, 0)
				node.add_child(bell)
				Art.mesh_node(Art.cone(0.24, 0.40, 8), Art.mat(Color(0.62, 0.50, 0.28), 0.4,
					Color(0.30, 0.22, 0.10)), Art.xform(Vector3(0, -0.18, 0)), bell)
				node.set_meta("bell", bell)
			"feed":
				Art.mesh_node(Art.cyl(0.34, 0.26, 0.20, 8), wood, Art.xform(Vector3(0, 0.10, 0)), node)
				for k in 3:
					Art.mesh_node(Art.sph(0.06, 6, 4), Art.mat(Color(0.86, 0.72, 0.42)),
						Art.xform(Vector3(cos(k * 2.1) * 0.14, 0.24, sin(k * 2.1) * 0.14)), node)
			"light":
				Art.mesh_node(Art.cyl(0.05, 0.07, 1.5, 6), stone, Art.xform(Vector3(0, 0.75, 0)), node)
				var lamp := OmniLight3D.new()
				lamp.position = Vector3(0, 1.6, 0)
				lamp.omni_range = 7.0
				lamp.light_energy = 0.0
				lamp.light_color = Color(1.0, 0.8, 0.5)
				node.add_child(lamp)
				Art.mesh_node(Art.box(0.20, 0.26, 0.20),
					Art.mat(Color(1.0, 0.88, 0.55), 1.6, Color(1.0, 0.82, 0.5)),
					Art.xform(Vector3(0, 1.62, 0)), node)
				node.set_meta("lamp", lamp)
			_:
				push_warning("warmth kind unknown; spot skipped")
		_warm_rows[id] = {"def": def, "node": node, "pos": base}
	print("WARMTH built=%d regions=%d" % [_warm_rows.size(), Island.WARMTH.size()])


## The harbour gull: one companion that keeps you company at a distance. No meter, no
## mechanics, no prompt, no collision — it follows a lagged point behind you and bobs
## on a wing-beat; stand still and it folds its wings and lands beside you. It never
## blocks anything because it is nothing a tap can reach.
func _build_gull() -> void:
	if not anchors.has("dock"):
		print("FAIL gull has no dock anchor; skipped")
		return
	var body := Art.mat(Color(0.93, 0.93, 0.90))
	var tip := Art.mat(Color(0.30, 0.32, 0.36))
	gull = Node3D.new()
	gull.name = "HarbourGull"
	var d: Vector3 = anchors["dock"]
	gull.position = Vector3(d.x - 6.0, maxf(Island.height(d.x - 6.0, d.z), 0.0) + 2.0, d.z)
	add_child(gull)
	# M14e defect 1/3: a 40 cm bird throwing a hard black silhouette onto open sand is
	# one of the grey plates the media pass called out (shadowoff A/B: the plate under
	# the gull lifts with the shadow pass), so its parts stop casting. The rest pose
	# sits on the ground line, which is where its contact reads from now on.
	# M14e defect 3 (docs/evidence/m14e/gull-rig-note.md): the deflated ellipse with
	# two boards became a bird - a longer, taller body on a 0.10 rad nose-up tilt and
	# a tail wedge behind, so the silhouette has a head and a tail at play distance.
	var frame := Node3D.new()
	frame.rotation.x = -0.10
	gull.add_child(frame)
	Art.mesh_node(Art.sph(0.24, 8, 6), body, Art.xform(Vector3(0, 0, 0), 0.0, 1.0,
		Vector3(1.35, 0.85, 0.95)), frame, false)
	Art.mesh_node(Art.sph(0.11, 6, 5), body, Art.xform(Vector3(0, 0.14, 0.30)), frame, false)
	Art.mesh_node(Art.cone(0.045, 0.16, 6), Art.mat(Color(0.85, 0.62, 0.25)),
		Art.xform(Vector3(0, 0.13, 0.44), 1.5708, 1.0, Vector3.ONE), frame, false)
	Art.mesh_node(Art.cone(0.09, 0.24, 5), body,
		Transform3D(Basis.from_euler(Vector3(-1.5708, 0.0, 0.0))
			.scaled(Vector3(1.0, 1.0, 0.55)), Vector3(0, 0.04, -0.40)), frame, false)
	_gull_wing_l = Node3D.new()
	_gull_wing_l.position = Vector3(-0.16, 0.06, 0)
	gull.add_child(_gull_wing_l)
	# M14c rank 3: the stiff T-cross became an arched wing - the same two boxes, but the
	# outer panel droops and sweeps back from a shoulder pivot, so the beat in _update_gull
	# arcs the whole wing instead of tilting a plank. M14e: the same two boxes fold into a
	# perched pose; _update_gull drives each panel's own transform (see the fold comment).
	_gull_panel_l = Art.mesh_node(Art.box(0.72, 0.035, 0.30), body,
		Transform3D(Basis(Vector3.UP, -0.35), Vector3(-0.36, -0.05, 0)), _gull_wing_l, false)
	_gull_tip_l = Art.mesh_node(Art.box(0.20, 0.03, 0.22), tip,
		Transform3D(Basis(Vector3.UP, -0.55) * Basis(Vector3.RIGHT, -0.3), Vector3(-0.70, -0.13, -0.06)), _gull_wing_l, false)
	_gull_wing_r = Node3D.new()
	_gull_wing_r.position = Vector3(0.16, 0.06, 0)
	gull.add_child(_gull_wing_r)
	_gull_panel_r = Art.mesh_node(Art.box(0.72, 0.035, 0.30), body,
		Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.36, -0.05, 0)), _gull_wing_r, false)
	_gull_tip_r = Art.mesh_node(Art.box(0.20, 0.03, 0.22), tip,
		Transform3D(Basis(Vector3.UP, 0.55) * Basis(Vector3.RIGHT, 0.3), Vector3(0.70, -0.13, -0.06)), _gull_wing_r, false)
	print("GULL built at=%s" % str(gull.position))


func _update_gull(delta: float) -> void:
	if gull == null:
		return
	_gull_t += delta
	# A lagged point 7 m behind the player: the gull keeps company without ever
	# standing in a walk line or covering a prompt.
	var yaw: float = player.facing_yaw()
	var back := Vector3(-sin(yaw), 0.0, -cos(yaw)) * 7.0
	var want := player.global_position + back
	var ground := maxf(Island.height(want.x, want.z), 0.0)
	# M14e defect 3: the bird was a glider only - it never landed, and its bob dipped a
	# hard-edged box wing through the sand. Standing still folds the wings and sets it
	# down on the ground line; the flight path gains a floor so the wings can never
	# reach below it again.
	var moved := player.global_position.distance_to(_gull_last_pp)
	_gull_last_pp = player.global_position
	var near := gull.global_position.distance_to(player.global_position) < 14.0
	if moved < 0.05 * delta and near:
		_gull_still += delta
	else:
		_gull_still = 0.0
	_gull_rest = clampf(_gull_rest + (1.0 if _gull_still > 2.5 else -1.0) * delta * 1.4, 0.0, 1.0)
	var rest_y := ground + 0.22
	var fly_y := ground + 1.6 + 0.35 * sin(_gull_t * 2.2)
	want.y = lerpf(fly_y, rest_y, _gull_rest)
	gull.position = gull.position.lerp(want, minf(1.0, 1.1 * delta * motion_k))
	var gnow := maxf(Island.height(gull.global_position.x, gull.global_position.z), 0.0)
	if gull.global_position.y < gnow + 0.22:
		gull.position.y = gnow + 0.22
	var flat := Vector2(want.x - gull.position.x, want.z - gull.position.z)
	if flat.length() > 0.2:
		gull.rotation.y = lerp_angle(gull.rotation.y, atan2(flat.x, flat.y), 5.0 * delta)
	var beat := 0.55 * sin(_gull_t * 7.5) * (1.0 - _gull_rest)
	if _gull_wing_l != null:
		_gull_wing_l.rotation.z = beat
		_gull_wing_r.rotation.z = -beat
	if _gull_panel_l != null:
		# Fold: a perched gull lies its wings along the back, long axis aft, tips past the
		# tail. Yaw +-PI/2 turns each panel's 0.72 m axis from across the body to straight
		# aft (Basis(UP, PI/2) maps X to -Z) and lays its 0.30 m chord across the back.
		# The wing pivots sit at x +-0.16, so local x keeps the resting wings outboard of
		# the body crown (world |x| ~ 0.2 against a 0.228 half-width) - the fold was tried
		# flush first and roofed the back into one white blob. The tips continue the line
		# past the tail as primaries. At r = 0 every panel transform equals its build
		# transform, so the spread wings and beat in flight are exactly what M14d built;
		# the body envelope above is the redrafted one.
		var r := _gull_rest
		_gull_panel_l.position = Vector3(lerpf(-0.36, -0.15, r), lerpf(-0.05, 0.13, r), lerpf(0.0, -0.06, r))
		_gull_panel_l.rotation.y = lerpf(-0.35, 1.5708, r)
		_gull_panel_r.position = Vector3(lerpf(0.36, 0.15, r), lerpf(-0.05, 0.13, r), lerpf(0.0, -0.06, r))
		_gull_panel_r.rotation.y = lerpf(0.35, -1.5708, r)
		_gull_tip_l.position = Vector3(lerpf(-0.70, -0.01, r), lerpf(-0.13, 0.11, r), lerpf(-0.06, -0.52, r))
		_gull_tip_l.rotation.y = lerpf(-0.55, 1.5708, r)
		_gull_tip_r.position = Vector3(lerpf(0.70, 0.01, r), lerpf(-0.13, 0.11, r), lerpf(-0.06, -0.52, r))
		_gull_tip_r.rotation.y = lerpf(0.55, -1.5708, r)


## The shelf sheet: keepsakes with their provenance, letters with a READ row. Built
## from the same restored rows the props come from, so the page and the shelf cannot
## disagree.
func open_shelf_sheet() -> void:
	ui.open_shelf(_keepsake_rows.duplicate(true), _letter_rows())


func _letter_rows() -> Array:
	var out := []
	for l in Island.LETTERS:
		if SaveService.flag_on("letter:" + String(l.res)):
			out.append({"key": String(l.res), "header": String(l.header)})
	return out


## Proximity pass for the warmth spots and the shelf. The prompt anchor is shared and
## exclusive: the world raises at most one of TALK (residents), TEND (a stand) and the
## act prompt (warmth / shelf) at a time, and any open dialogue or sheet hides them
## all — the gull, by design, is never in this competition.
func _update_warmth(_delta: float) -> void:
	if _dev_warmth_tp > 0.0:
		_dev_warmth_tp -= _delta
		if _dev_warmth_target == "shelf" and hut_shelf != null:
			player.global_position = hut_shelf.global_position + Vector3(0.0, 1.2, 1.5)
		elif _warm_rows.has(_dev_warmth_target):
			var sp: Vector3 = _warm_rows[_dev_warmth_target].pos
			player.global_position = sp + Vector3(0.0, 1.0, 1.6)
		if ui.act_btn != null and ui.act_btn.visible and not _warm_test:
			var pp: Vector2 = ui.act_prompt_pt()
			print("AB warmth=1 spot=%s prompt=%d,%d verdict=prompt_visible" % [
				_dev_warmth_target, int(pp.x), int(pp.y)])
			_dev_warmth_tp = 0.0
		elif _dev_warmth_tp <= 0.001:
			print("FAIL warmth spot %s unknown or unplaced; prompt never raised" % _dev_warmth_target)
	if ui.dialogue_open() or ui.shelf_open() or ui.ritual_open():
		ui.set_act(false, "ui.hud.sit")
		_act_id = ""
		return
	var best_id := ""
	var best_d := WARM_REACH
	for id in _warm_rows:
		var d: float = Vector2(player.global_position.x - (_warm_rows[id] as Dictionary).pos.x,
			player.global_position.z - (_warm_rows[id] as Dictionary).pos.z).length()
		if d < best_d:
			best_id = id
			best_d = d
	var shelf_at: Vector3 = hut_shelf.global_position if hut_shelf != null else Vector3(INF, 0.0, INF)
	var shelf_d: float = Vector2(player.global_position.x - shelf_at.x,
		player.global_position.z - shelf_at.z).length()
	if shelf_d < best_d:
		best_id = "shelf"
	if best_id != _act_id:
		_act_id = best_id
		if best_id == "":
			ui.set_act(false, "ui.hud.sit")
		elif best_id == "shelf":
			ui.set_act(true, "ui.hud.read")
		else:
			ui.set_act(true, "ui.hud." + String((_warm_rows[best_id] as Dictionary).def.kind))
		if best_id != "" and not _act_reported.has(best_id):
			_act_reported[best_id] = true
			var pp2: Vector2 = ui.act_prompt_pt()
			print("ACTPROMPT id=%s pt=%d,%d" % [best_id, int(pp2.x), int(pp2.y)])
	# The ring animation decays on its own clock; a rung bell swings for a second.
	for id in _bell_swing.keys():
		_bell_swing[id] -= _delta
		var row: Dictionary = _warm_rows.get(id, {})
		if row.is_empty():
			continue
		var bell: Node3D = (row.node as Node3D).get_meta("bell", null) as Node3D
		if bell != null:
			(bell as Node3D).rotation.z = 0.35 * sin(world_time * 14.0) \
				* clampf(float(_bell_swing[id]), 0.0, 1.0)
		if float(_bell_swing[id]) <= 0.0:
			if bell != null:
				(bell as Node3D).rotation.z = 0.0


## The one handler for the act pill (touch, pad, and the harness all land here). A
## micro-interaction is one animation plus one short line in the dialogue panel: no
## journal, no toast, no reward, nothing saved.
func on_act_pressed() -> void:
	if _act_id == "":
		return
	if _act_id == "shelf":
		print("SHELF open=%d keeps=%d letters=%d" % [1, _keepsake_rows.size(), _letter_rows().size()])
		open_shelf_sheet()
		_vibrate("talk", 25)
		return
	var row: Dictionary = _warm_rows.get(_act_id, {})
	if row.is_empty():
		push_warning("act prompt with no spot; skipped")
		return
	var kind := String((row.def as Dictionary).kind)
	if kind == "sit" or kind == "lean":
		player.show_warm_gesture(kind)
	else:
		player.show_talk_gesture()   # the arm the ring, feed and light actions use
	if kind == "ring":
		_bell_swing[_act_id] = 1.0
	if kind == "light":
		var lamp: OmniLight3D = (row.node as Node3D).get_meta("lamp", null) as OmniLight3D
		if lamp != null:
			(lamp as OmniLight3D).light_energy = 0.9
	print("ACT id=%s kind=%s" % [_act_id, kind])
	_warm_line = true
	ui.open_dialogue(tr("ui.hud." + kind), tr(String((row.def as Dictionary).line)), true)
	_vibrate("talk", 25)


## A READ row on the shelf sheet: the letter's text in the dialogue panel, and the
## envelope moves off the door onto the shelf (its flag gains ".read"). The sheet
## repaints with the row retired, so a letter cannot be read from two places at once.
func on_letter_read(res_id: String) -> void:
	var l := Island.letter_for(res_id)
	if l.is_empty() or not SaveService.flag_on("letter:" + res_id):
		print("FAIL READ letter %s is not delivered; ignored" % res_id)
		return
	if not SaveService.flag_on("letter:" + res_id + ".read"):
		SaveService.set_flag("letter:" + res_id + ".read")
		if _door_letters.has(res_id):
			(_door_letters[res_id] as Node3D).queue_free()
			_door_letters.erase(res_id)
		print("LETTER read=%s kept=1" % res_id)
	_letter_open = res_id
	ui.close_shelf()
	ui.open_dialogue(tr(String(l.header)), tr(String(l.text)), true)
	_vibrate("talk", 25)


## The letter post: an envelope by the hut door, hung the morning a story ended. Once
## read it hangs on the shelf instead. Restored from the save before the first frame,
## so a returning player finds unread mail exactly where they left it.
func _envelope(at: Vector3, parent: Node) -> Node3D:
	var e := Node3D.new()
	Art.mesh_node(Art.box(0.26, 0.18, 0.03), Art.mat(Color(0.93, 0.88, 0.74), 0.2,
		Color(0.60, 0.52, 0.38)), Art.xform(at), e)
	parent.add_child(e)
	return e


func _deliver_letter(res_id: String) -> void:
	var l := Island.letter_for(res_id)
	if l.is_empty():
		return   # the four new neighbours never post; that is their choice
	if not SaveService.set_flag("letter:" + res_id):
		return   # already delivered; one letter, one flag
	_hang_door_letter(res_id)
	ui.show_toast(tr("ui.toast.letter"))
	print("LETTER delivered=%s at=hut-door" % res_id)


func _hang_door_letter(res_id: String) -> void:
	if hut_node == null or _door_letters.has(res_id):
		return
	var e := _envelope(Vector3(0.62, 1.35, 2.46), hut_node)
	_door_letters[res_id] = e


func _restore_letters() -> void:
	for l in Island.LETTERS:
		var res_id := String(l.res)
		if not SaveService.flag_on("letter:" + res_id):
			continue
		if SaveService.flag_on("letter:" + res_id + ".read"):
			_hang_shelf_envelope()
			print("LETTER restore=%s at=shelf" % res_id)
		else:
			_hang_door_letter(res_id)
			print("LETTER restore=%s at=hut-door" % res_id)


func _hang_shelf_envelope() -> void:
	if hut_shelf == null:
		return
	_envelope(Vector3(0.95, 0.12, 0.02), hut_shelf)


## Everything a story's end pays out goes through here (the keepsake line is M2/M12's
## existing shape). M12b adds the letter, which arrives only when the LAST step of an
## original resident's story is the one that just settled.
func _maybe_deliver_letter(res_id: String, st: Dictionary) -> void:
	var l := Island.letter_for(res_id)
	if l.is_empty():
		return
	if String(st.get("id", "")) != String(l.step):
		return   # a mid-story step; letters come when the story is done, not before
	_deliver_letter(res_id)


## --warmthtest: the shipped-handler walk of all fifteen micro-interactions plus the
## shelf, headless. Each press is the real on_act_pressed; each line is retired through
## the real dialogue handler; the shelf opens, presses a real READ Button and closes.
## No `await`: the harness advances one step per beat (the SCHEDULEDTEST precedent), so
## proximity and prompt state settle exactly the way a walking thumb's do. Self-
## verifying: every step prints WARMTHTEST, the last carries the verdict, then quits.
func _warmthtest_step(delta: float) -> void:
	if not _warm_test:
		return
	if not is_instance_valid(ui) or ui.act_btn == null or hut_shelf == null:
		return
	if _warm_test_i == -1:
		if _warm_rows.is_empty():
			print("WARMTHTEST FAIL no warmth spots built")
			print("WARMTHTEST done spots=0 bad=1 verdict=FAIL")
			_warm_test = false
			get_tree().quit()
			return
		_warm_test_i = 0
		# Seed one keepsake and TWO letters on the throwaway lane so the sheet proves its
		# provenance row and its READ rows against real delivered state. The FIRST
		# resident's letter is READ by the shelf step below (proving the read path and,
		# next boot, the shelf-retired state); the SECOND stays unread so a later leg
		# can tap a real door letter after the process restarts.
		var st0: Dictionary = (Island.RESIDENTS[0] as Dictionary).steps.back()
		_add_keepsake(String(st0.keepsake))
		_deliver_letter(String(Island.LETTERS[0].res))
		_deliver_letter(String(Island.LETTERS[1].res))
		print("WARMTHTEST step=seed ok=%d keeps=%d letters=%d" % [
			int(_keepsake_rows.size() == 1 and _letter_rows().size() == 2),
			_keepsake_rows.size(), _letter_rows().size()])
		return
	_warm_test_t -= delta
	if _warm_test_t > 0.0:
		return
	_warm_test_t = 0.35
	if _warm_test_i < Island.WARMTH.size():
		var def: Dictionary = Island.WARMTH[_warm_test_i]
		var id := String(def.id)
		if ui.dialogue_open():
			on_talk_pressed()   # retire the previous line through the real handler
		if not _warm_rows.has(id):
			print("WARMTHTEST FAIL step=%s spot missing" % id)
			_warm_test_bad += 1
		else:
			var pos: Vector3 = (_warm_rows[id] as Dictionary).pos
			player.global_position = pos + Vector3(0.0, 1.0, 1.2)
			# The beat above already gave _update_warmth a frame on the previous tick;
			# drive one here so the prompt is live BEFORE the press, like a thumb's.
			_update_warmth(0.35)
			var near_ok := _act_id == id
			on_act_pressed()
			var line_ok: bool = bool(ui.dialogue_open())
			print("WARMTHTEST step=%s ok=%d kind=%s near=%d line=%d" % [
				id, int(near_ok and line_ok), String(def.kind), int(near_ok), int(line_ok)])
			if not (near_ok and line_ok):
				_warm_test_bad += 1
		_warm_test_i += 1
		return
	if _warm_test_i == Island.WARMTH.size():
		if ui.dialogue_open():
			on_talk_pressed()
		var hp: Vector3 = hut_shelf.global_position
		player.global_position = hp + Vector3(0.0, 1.2, 1.4)
		_update_warmth(0.35)
		var shelf_near: bool = bool(_act_id == "shelf")
		on_act_pressed()
		var rid := String(Island.LETTERS[0].res)
		var rb: Button = ui.shelf_button("read_" + rid)
		var ok: bool = bool(shelf_near and ui.shelf_open() and rb != null)
		print("WARMTHTEST step=shelf ok=%d near=%d open=%d read_row=%d keeps=%d letters=%d" % [
			int(ok), int(shelf_near), int(ui.shelf_open()), int(rb != null),
			_keepsake_rows.size(), _letter_rows().size()])
		if not ok:
			_warm_test_bad += 1
		if rb != null:
			rb.pressed.emit()   # the shipped READ handler: shelf keeps the letter
			var kept: bool = bool(SaveService.flag_on("letter:" + rid + ".read") and not ui.shelf_open() \
				and ui.dialogue_open())
			print("WARMTHTEST step=read ok=%d kept=%d" % [int(kept), int(kept)])
			if not kept:
				_warm_test_bad += 1
		# One more beat as a follow trial: the gull lags toward a point 7 m behind the
		# player at about 1.1/s, and the walk just teleported the player across the
		# island, so give it six seconds of leash time, then measure the company.
		_warm_test_t = 6.0
		_warm_test_i += 1
		return
	if _warm_test_i == Island.WARMTH.size() + 1:
		if gull == null or not is_instance_valid(gull):
			print("WARMTHTEST step=gull ok=0 no gull")
			_warm_test_bad += 1
		else:
			var gd: float = player.global_position.distance_to(gull.position)
			var gk: bool = gd <= 12.0
			print("WARMTHTEST step=gull ok=%d dist=%.1f" % [int(gk), gd])
			if not gk:
				_warm_test_bad += 1
		_warm_test_i += 1
		return
	# Done: retire any line, flush, verdict, quit.
	if ui.dialogue_open():
		on_talk_pressed()
	SaveService.save_now()
	print("WARMTHTEST done spots=%d bad=%d verdict=%s" % [Island.WARMTH.size(),
		_warm_test_bad, "PASS" if _warm_test_bad == 0 else "FAIL"])
	_warm_test = false
	get_tree().quit()


## --lettertest: finish every original resident's story through the real conversation
## engine so all ten letters post through the real _complete_step, then flush so the
## next launch of the same lane proves the restore. Find-hungry steps get their finds
## recorded dev-style (the atlas tests' own channel); the two night steps get a real
## dark clock and a teleport to their post (the --npc precedent). Verdict: LETTERS done.
func _lettertest_step(delta: float) -> void:
	if not _letter_test:
		return
	if residents.is_empty() or not is_instance_valid(ui):
		return
	_letter_test_t -= delta
	if _letter_test_t > 0.0:
		return
	_letter_test_t = 0.2
	if _letter_test_phase == 0:
		# Record every find a story condition asks for, plus eight per region for the
		# >=N steps, through the same recorder the atlas harness uses.
		for r in Island.RESIDENTS:
			for st in r.get("steps", []):
				var cond := String(st.get("condition", ""))
				if cond.begins_with("found_discovery:"):
					_dev_find_id(cond.substr(len("found_discovery:")))
		var per := {}
		for e in Island.DISCOVERABLES:
			var reg := String(e.get("region", "isle"))
			var n := int(per.get(reg, 0))
			if n < 8:
				_dev_find_id(String(e.id))
				per[reg] = n + 1
		_letter_test_phase = 1
		return
	if _letter_test_phase <= 3:
		# Day sweeps: each _meet_all pass settles one pending step per resident,
		# through the engine's own conversation walk. Three passes carry every
		# day-satisfiable step to its end (the longest day-only chain is three).
		_meet_all()
		_letter_test_phase += 1
		return
	if _letter_test_phase == 4 or _letter_test_phase == 5:
		# Night pass: pin the clock dark (the day counter untouched) and stand at the
		# night_and_at posts in turn. --npc's rule with a teleport instead of a walk.
		world_time = Island.DAY_SECONDS * (22.0 / 24.0)
		day_k = 0.0
		var post := "lighthouse" if _letter_test_phase == 4 else "peak_observatory"
		var e := Island.entry_by_id(post)
		if not e.is_empty():
			player.global_position = Vector3(float(e.x),
				maxf(Island.height(float(e.x), float(e.z)), 0.5) + 0.4, float(e.z))
		_meet_all()   # completes the night step of whoever is standing there
		_letter_test_phase += 1
		return
	if _letter_test_phase <= 8:
		# Back into the daylight for the last steps (a chart pin is not a night errand).
		world_time = Island.DAY_SECONDS * (10.0 / 24.0)
		day_k = 1.0
		_meet_all()
		_letter_test_phase += 1
		return
	var delivered := 0
	for l in Island.LETTERS:
		if SaveService.flag_on("letter:" + String(l.res)):
			delivered += 1
	var pending := 0
	for r in Island.RESIDENTS:
		if _pending_step(String(r.id)) != "":
			pending += 1
	var shelf := _letter_rows().size()
	SaveService.save_now()
	print("LETTERS done delivered=%d shelf=%d pending=%d verdict=%s" % [
		delivered, shelf, pending,
		"PASS" if delivered == Island.LETTERS.size() and pending == 0 else "FAIL"])
	_letter_test = false
	get_tree().quit()
