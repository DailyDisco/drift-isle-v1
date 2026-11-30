# The seam fix, copy-pasteable

Both sites are in `game/scenes/world.gd`, `SKY_SHADER`. Replace the old lines with the new ones
verbatim. `cos/sin` of the azimuth is continuous, so the noise no longer meets itself across a line.

## 1. Milky way

Old:

```
	float along = atan(dir.z, dir.x) * 2.0 + b * 1.5;
	float n = n2(vec2(along * 1.6, b * 3.0)) * 0.62 + n2(vec2(along * 4.3, b * 7.0)) * 0.38;
```

New:

```
	// atan wraps at +/- pi, so sampling it directly leaves a world-fixed seam at that meridian.
	// Feed the circle instead: cos and sin are continuous all the way round the horizon.
	vec2 aring = vec2(cos(atan(dir.z, dir.x)), sin(atan(dir.z, dir.x)));
	float n = n2(aring * 3.2 + vec2(b * 1.5, 0.0)) * 0.62 + n2(aring * 8.6 + vec2(0.0, b * 7.0)) * 0.38;
```

## 2. Aurora

Old:

```
		float az = atan(dir.z, dir.x);
		float c1 = n2(vec2(az * 2.4 + aurora_t * 0.05, y * 5.0 - aurora_t * 0.03));
		float c2 = n2(vec2(az * 5.1 - aurora_t * 0.07, y * 9.0));
		float curtain = smoothstep(0.42, 0.82, c1 * 0.7 + c2 * 0.5);
		float ray = 0.65 + 0.35 * n2(vec2(az * 14.0, 3.7));   // the vertical striation
```

New:

```
		vec2 aring_a = vec2(cos(atan(dir.z, dir.x)), sin(atan(dir.z, dir.x)));
		float c1 = n2(vec2(aring_a.x * 4.8 + aurora_t * 0.05, y * 5.0 - aurora_t * 0.03));
		float c2 = n2(vec2(aring_a.y * 10.2 - aurora_t * 0.07, y * 9.0));
		float curtain = smoothstep(0.42, 0.82, c1 * 0.7 + c2 * 0.5);
		float ray = 0.65 + 0.35 * n2(aring_a * 14.0);   // the vertical striation
```

Frequencies are chosen to keep the density close, not to match pixel for pixel; the milestone
acceptance is a frame check, not a diff.

## Verify

1. `build/m14e_seam_scan.py` on the lake dusk frame: `none`, or under 6.
2. Eight yaw steps around the player, same scan on each: no step reports a spike.
3. One ending frame with the aurora on: the curtain must read as a curtain, with no straight edge.
4. Read the gradient: the sky must not gain a bright band where the seam used to be.
