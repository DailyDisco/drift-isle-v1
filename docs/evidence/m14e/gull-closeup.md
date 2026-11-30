# The gull close-up, read literally

`build/gullv_rest12_zoom.png` is the clearest evidence yet. What it shows:

- A single white mass fills the frame. The body sphere squashed to `(1.5, 0.8, 0.9)` has no waist,
  no shoulder and no tail, so it reads as a wedge, not a bird.
- The two wing panels are drawn as **detached grey slates** behind and above the body, with a
  visible gap between the panel and the body. At this zoom the connection is simply missing.
- The head is a bump at the front with an orange beak angled **down and forward**, so the bird looks
  like it is face-planting.

## Numbers

```
rest12 zoom   bbox=356x176 aspect=2.02 fill=0.56
rest16 zoom   bbox=356x176 aspect=2.02 fill=0.56
fly5   zoom   bbox=360x172 aspect=2.09 fill=0.57
```

`rest12` and `rest16` measure **identically**, so those two "variants" differ in shading or beak
angle, not in pose. Do not treat them as a successful A/B: nothing in the silhouette changed, and
the rest aspect is still 2.02 against a 1.94 baseline, so the fold has not happened yet.

## What to change, in order

1. Connect the wings: overlap the tip panel into the inner panel by at least 0.06 m, and move the
   pivot so the inner panel starts inside the body radius (`|x| <= 0.26`), not at 0.36.
2. Give the body a waist: two spheres, front `(0.30, 0.22, 0.26)` and rear `(0.22, 0.16, 0.20)`, or
   scale one sphere to `(1.25, 0.85, 0.85)` and add a tail cone behind.
3. Level the beak: rotate it to about 0.15 rad down instead of pointing at the floor.
4. Then re-measure: aspect under 1.55 and fill over 0.50 in the same crop.

## Resolution (v6, the shipped rig)

The detached slates were the fold still being tuned; the note above was written mid-iteration.
The shipped fold (`_update_gull`, `gull-rest.png`) lies each panel along the back with
yaw +-PI/2, tips (primaries) continuing past the tail, body on a 0.10 rad nose-up tilt with a tail
wedge behind. At the harbour noon rig the perched bird reads head, body, folded wings, primaries
and tail; nothing reaches below `Island.height + 0.22`, and the parts stop casting shadows
(`slab-attribution.md`). Flight is unchanged: at `_gull_rest = 0` every panel transform equals the
build transform.
