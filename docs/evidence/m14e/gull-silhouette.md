# Gull silhouette, measured

`build/m14e_gull_scan.py` isolates the gull (near-white, low saturation) in a crop and reports its
bounding box, aspect and fill. Probe script under `build/`, gitignored by design.

## Baseline, harbour noon (`build/media/harbour-noon.png`)

Crop `0 950 460 1260`:

```
GULL bbox=281x145 aspect=1.94 fill=0.38 px=15346
```

Aspect 1.94 means it is twice as wide as tall: the splayed wing planks. Fill 0.38 means the bbox is
mostly empty, which is what thin horizontal boards and a squashed ellipsoid produce. Negative
control on empty sand (`900 1100 1300 1400`) returns `none`, so the threshold is not catching sand.

## Target after the rest-pose fix

Same crop, same threshold:

- aspect under **1.55** (folded wings make the bird taller relative to its length)
- fill over **0.50** (body and folded wings fill their box)
- bbox present, so the gull did not vanish

Anything else means the wings did not fold, or the body grew without gaining height.

## Also check

- A frame at 3 to 6 m distance, where the player actually sees it, since the crop here is a hero
  distance.
- No ground clipping: the lowest white pixel must sit above the sand line, not inside it.
