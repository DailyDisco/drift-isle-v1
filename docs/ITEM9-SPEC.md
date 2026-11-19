# Item 9 spec: authored trees, and bloom worth paying for

Not built. Written 2026-11-19 after items 1-8 were committed and device-verified, because the
remaining time could not fit an art change plus the 17-check device gate without shipping it half
finished. Nothing in this file is a claim about the current build beyond the measurements quoted.

## Where things stand now (measured, this build)

- Trees are MultiMesh primitives: `Art.cyl(0.22, 0.34, 2.4, 6)` trunks plus cone canopies, scattered
  by `_scatter_spots(TREE_COUNT, 3.0, 13.5, 0.55, 14.0)` and split into two silhouette groups so the
  forest is not one repeated shape. Rocks and heather are the same kind of primitive kit.
- The gate's own numbers on the tablet: harbour 57-58 fps daytime, 57-60 draw calls at night,
  274k-306k primitives, ~208 MB VRAM, FSR 0.78 at 2944x1840.
- `docs/STATUS.md` lists both gaps plainly: no authored meshes, no bloom or SSAO, lantern and window
  lights stay dim at night.

## Measured verdict, 2026-11-19: bloom is rejected on this renderer

Done since this spec was written: `--glow` exists as a dev-only flag (`game/scenes/world.gd`, off
unless asked for, never used by the shipped look) and `scripts/measure_glow.sh` measures it against
the same `PERF` self-report and the same `check_frame.sh` the gate uses. Two runs on the tablet,
minutes apart, identical arguments (`--lookmoon --hour 24.0`), one with `--glow` and one without:

| night run, same args | fps samples | min fps | median fps | draw | VRAM | star blobs | moon blob px |
|---|---|---|---|---|---|---|---|
| no glow (control) | 19 | 44 | 56 | 117 | 218.8 MB | 881 | 850,801 |
| glow on | 21 | 42 | 49 | 136 | 259.8 MB | 94 | 23,678 |

`FRAMECHECK night` returns OK for the control and FAIL for the glow frame: the star count drops under
the 100 the gate demands and the moon stops being a disc, dissolving into a wash that also lifts the
zenith band until the horizon-to-zenith ramp is worthless. So bloom loses on both tests at once: 7 fps
off a 55 gate, and the night sky - the thing that was just rebuilt - stops measuring as a night sky.
Frames: `docs/tablet-night-noglow-control.jpg` and `docs/tablet-glow-on-night.jpg`.

That settles the question this section was written to ask. Do not re-litigate it by turning glow on
and squinting at it; if lamps still need a read, build the cheap emissive sprite described at the end
of the old plan below and leave `Environment.glow_enabled` false.

## The bloom decision, and what has to be measured first

Godot 4.7's Mobile backend has a reduced, downsample-based glow; the full Forward+ glow pipeline is
not what this project runs. The cost is not free at this resolution, and the failure mode is
specific and ugly: bloom on 8-bit-ish bright surfaces turns the pale terrain, the specular sea and
the discovery light shafts into a milky haze, which is the opposite of the "clean and readable"
direction the sky pass was built around.

So the first step is a measurement, not a feature:

1. Add a dev-only flag `--glow` that sets `Environment.glow_enabled` plus a small
   `glow_bloom`/`glow_intensity` and leaves everything else alone.
2. Run `verify_adhoc.sh`'s fps gates with it on, unmodified thresholds. The harbour must still be
   55+, and the night `check_frame.sh night` must still report 100+ star blobs and a ramp that does
   not invert - bloom that washes the star field out is a regression, not a style choice.
3. Capture `docs/tablet-glow-on.jpg` against `docs/tablet-night-after-starfix.jpg` and judge it
   against one question: does the lighthouse lamp read as a light source now, without the horizon
   turning grey?
4. If fps drops below 55 or the star count check fails, the honest outcome is "no bloom on this
   renderer at this resolution", recorded in `docs/STATUS.md`, and the effort moves to the cheaper
   trick: a small unquoted emissive sprite/additive quad on lamps and the peat fire, which costs
   almost nothing and gets most of the read.

Budget if attempted: 40 minutes to the measurement, and stop there if it is not obviously better.

## Authored trees: build them from the kit, do not import meshes

Two reasons not to add glTF assets: the look was built from primitives and the brief says finish the
existing direction rather than redesign it, and a mesh pipeline means binary assets, import settings
and a new way for the validator to be wrong about standable ground.

What "authored" has to mean here is *per-species silhouettes with structure*, assembled in
`_build_foliage()`:

- Three species with different geometry instead of two cone variants: a broadleaf with a tapered
  trunk and 3 offset canopy blobs at unequal heights; a conifer with 3 stacked cones of decreasing
  radius and a visible trunk below the lowest skirt; a pollarded willow by the water with a short
  fat trunk and a flat wide crown.
- Per-species placement rules that come from the terrain, not from a scatter count: willow within
  ~14 m of the tarn and the loch, conifers above a height threshold and on steeper ground, broadleaf
  on the mid slopes. The helpers already exist (`Island.height`, `Island.slope`, the region
  constants), so this is a few lines of selection per species.
- Keep MultiMesh: one MultiMeshInstance3D per species per part (trunk, crown 1, crown 2), which keeps
  draw calls inside the 57-60 budget the gate currently reports.
- Keep the region reads distinct: the moor stays nearly treeless (it is heather upland), the hollow
  gets the carr and the orchard, the island keeps the mixed slope forest.

The check that proves it is not filler: `check_frame.sh` has no tree criterion, so add one -
a day frame at the hollow must show N dark canopy blobs above the horizon line, or the gate fails.
Without that, "we added trees" is unfalsifiable, and this project has already been bitten once by a
gate that measured intent instead of pixels (see "Correction to the first night-sky claim" in
`docs/STATUS.md`).

Budget if attempted: 75 minutes, including one full device run. If the canopy placement fights the
height field or draw calls climb past ~90, stop and record the gap rather than committing a forest
that reads as a mushroom field.