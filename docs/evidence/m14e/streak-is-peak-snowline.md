# The dusk column is the peak's snowlit flank. The pillar note is falsified.

`streak-is-a-pillar.md` (earlier this session's predecessor) concluded the column over the lake was
a discovery pillar. Four measurements falsify that and name the object:

1. **Ray-march through the streak pixels.** Casting from the camera at the dusk rig
   (`--at 12,110 --face -2,96 --hour 19.3`) through column x=768, rows 10..30: the ray hits terrain
   at 213-225 m at (-91,-73), h 27-34, i.e. the Old Peak's flank (PEAK=(-90,-95)). Rays through the
   neighbouring column (x=500) clear to 6 km: the column is exactly the massif's silhouette edge.
2. **A screen-space picker finds no shaft there.** A temporary probe projected every visible
   `MeshInstance3D`/`MultiMeshInstance3D` whose origin lands in the streak box. The hits are the
   summit props and peak rocks (world z ~ -60..-97, the massif); no `shafts[]` node lands in the
   sky rows. The pillar and crystal that DO stand 12 m ahead of that camera sit low in the frame
   (screen y ~ 330 of 720), nowhere near the sky column. The pillar note conflated the two objects.
3. **Hiding the directional light removes the column** (temporary probe arm): the terrain stays,
   the white pillar goes. An unlit shaft pillar could not do that; a sunlit snowface does.
4. **The fix confirms it.** The snowline in `_terrain_color` was height-only
   (`smoothstep(20, 24.5, h)`), so the near-vertical flank carried the full (0.93, 0.95, 0.97) the
   walkable plateau carries. Gating the snow weight by the same cliff-slope ramp the rock lerp uses
   - `* (1.0 - smoothstep(0.55, 0.95, s))` - turns the flanks to dusk-toned rock. Matched rig,
   sky-band column excess over a moving 81-column average (rows 10-60): **before +12.6, after +4.3
   grey**; the streak pixel itself 169 -> 131, below the 153 sky beside it. Visually the skyline
   reads as rock under snow again (`before/lake-dusk.png` vs `after/lake-dusk.png`,
   `peak.png` keeps the plateau cap at noon).

## Consequences

- Not a shaft, not the moon, not the milky-way seam: `nomoon`, `nosunterm` (sky-disc term),
  `nogl`, `nofog`, `wateroff`, `skioff` arms all failed to remove it; only the sun and the terrain
  colour did. The moon already reads as a disc at night (`moon-disc.png`, gate [11]).
- The `atan` seam in the milky-way/aurora noise (streak-analysis.md) is real but separate; the
  seam detector reports no narrow seam in the shipped dusk frame (max 3.9, noise). Left as the
  recorded separate item; out of this milestone's acceptance.
- No heightmap change, no post, no new content: one vertex-colour rule, "snow sits on flats,
  cliffs stay rock", the same storybook rule the cliff lerp already uses.