# The dusk sky streak is a branch cut, not a light shaft

Evidence chain from the M14e session, plus the shader read that explains it:

- The streak survives `--skioff`, `--nofog` and `--wateroff`.
- It vanishes when the camera faces north.
- It is world-fixed: rotating the camera moves it, and it does not hold its screen position.

That rules out water, fog, sky objects and mesh-based discovery shafts. It points at `SKY_SHADER`.

## Confidence

The seam is real: `atan(z, x)` does wrap at ±π and both the milky way and the aurora sample noise
across it, so a world-fixed line at that meridian is a genuine defect and must be fixed either way.
But it does **not** explain the column seen dead centre over the lake at 19:18 while facing +Z: the
seam sits at azimuth ±π, which in that shot is off to the side. Treat the seam as a separate bug and
let the shader bisect name the column. Do not close the column on this note alone.

## Cause

`game/scenes/world.gd`, `SKY_SHADER`:

```
float along = atan(dir.z, dir.x) * 2.0 + b * 1.5;
float n = n2(vec2(along * 1.6, b * 3.0)) * 0.62 + n2(vec2(along * 4.3, b * 7.0)) * 0.38;
col += mw_col * exp(-b * b * 3.5) * (0.35 + 0.65 * smoothstep(0.16, 0.52, n)) * mw_k;
```

`atan(z, x)` wraps at ±π. At that meridian the value jumps by 2π, so `along` jumps by 4π, and
the noise is sampled on the far side of its domain. Two different values meet across an
infinitely thin line: a **visible vertical seam** that is world-fixed and vanishes when the camera
turns away from it. `--skioff` cannot hide it because it is drawn in the sky shader, and
`--wateroff` cannot either.

The aurora block repeats the pattern:

```
float az = atan(dir.z, dir.x);
float c1 = n2(vec2(az * 2.4 + aurora_t * 0.05, y * 5.0 - aurora_t * 0.03));
```

Same seam, only visible once `aurora_k` is on, which is why it has not been seen in normal play.

## Fix

Sample the noise from a seam-free direction rather than an angle. Two options, both small:

1. Feed the direction itself: `n2(vec2(dir.x * 2.2 + dir.z * 1.3, b * 3.0))`. No wrap, no seam, and
   the band structure comes from the `exp(-b*b*3.5)` term that already exists.
2. If the band needs azimuth continuity, use `vec2(cos(az), sin(az))` as the noise domain, which is
   periodic and has no discontinuity.

Apply the same change to the aurora's `c1`/`c2` so the ending cannot show a seam either.

## Verify

- Match the same lake dusk frame (`--at -60,120 --face -60,170 --hour 19.3` at 19:18): no vertical
  line, and the sky reads as a gradient with stars.
- Rotate the camera 360 degrees in 8 steps and confirm no seam appears at any azimuth.
- Then the ending frame with `aurora_k` on, so the aurora path is proven too.

## Not a defect

The discovery pillars (`shafts[]`) are deliberate. If a frame shows a pillar over a find, that is
the game working; re-frame the shot instead of changing the renderer.
