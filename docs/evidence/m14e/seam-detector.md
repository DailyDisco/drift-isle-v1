# Seam detector, and its verdict on the dusk frame

`build/m14e_seam_scan.py shot.png` (a probe script: `build/` is gitignored on purpose, so it
lives with the other throwaway probes) prints the strongest narrow vertical discontinuity in the sky
band, excluding the HUD and the minimap. A seam is a one-column spike that decays within a few
columns; wide bands and star pixels do not qualify.

```
SEAM x=... v=...   (or "none")
```

## Results

| frame | verdict |
| --- | --- |
| flat 60,80,140 sky | none |
| synthetic 100 px sliver | x=901 v=15.0 |
| `build/media/lake-dusk.png` | none (max 3.9) |
| `build/media/harbour-noon.png` | x=1396 v=3.9, noise |

The lake dusk frame carries **no narrow vertical seam** in its sky band. That is independent
confirmation of `streak-is-a-pillar.md`: the column there is the find's pillar and crystal, not a
shader edge.

## Use it

- Before and after the `atan` fix: if a seam exists at the ±π meridian, this reports it.
- Proves the *absence* claim for the 360 degree sweep: run it on each of eight yaw steps and require
  `none` (or a value under 6) at every azimuth.
