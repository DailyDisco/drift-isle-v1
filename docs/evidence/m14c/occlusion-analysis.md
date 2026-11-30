# Hollow-mill occlusion: what the numbers say

Static read of `world.gd`, no device needed. The frame in question is
`docs/evidence/m14c/after/hollow-mill.png`, shot at `--at -76.4,47.5 --face -76.8,60.0`.

## Geometry

- Mill anchor (`Island.DISCOVERABLES` entry `hollow_mill`): **(-76.8, 60.0)**, discovery radius 12 m.
- Camera: **(-76.4, 47.5)**, so **12.5 m** from the anchor, facing it.
- That puts the camera **inside the mill's 12 m discovery ring**, 0.5 m inside its edge.

## Which scatter is allowed to land there

| layer | exclusion rule | can it stand at the camera? |
|---|---|---|
| trees (`_tree_spots`) | skipped within **14 m** of any anchor (`_near_anchor(x,z,14.0)`) | **no**, 12.5 < 14 |
| willows | the 14 m branch allows hollow/lake, then a tighter **7 m** clear of anchors | no, 12.5 > 7 but the tree gate above already refused |
| rocks | 5 m of anchors | yes |
| sage shrubs | 3 m of anchors | **yes** |
| grass tufts | 2 m of anchors | **yes** |
| flowers | 2 m of anchors | yes |

So the wall of canopy in the AFTER frame should **not** be trees: the tree layer refuses anything
within 14 m of the mill. The candidates that can legally stand on the camera are shrubs and tufts,
and a 1.5-scale sage lobe is 1.5 to 2 m tall, which at 1 to 2 m from a 1.6 m camera fills the
frame exactly the way the frame shows.

## What that means

1. **The camera is fine; the approach is not cleared.** Foliage exclusion is anchor-relative and
   tight (3 m), so every path that is not itself an anchor can be planted over. A player walking
   up to the hollow mill sees the same thing the camera sees.
2. **The fix is a clearing on the approach, not a new camera angle.** Two options, in order of
   preference:
   - Exclude shrubs (and tufts) within a corridor: a point-to-segment distance from the player's
     natural approach line to the anchor, say 6 m wide. Reuses the existing `_near_anchor` idea
     with a line instead of a disc.
   - Or raise the sage/tuft keep for **region anchors with a building** (mill, lighthouse) to 8 m,
     which is cheaper but clears a circle rather than the path.
3. **Verify with the same frame.** Re-shoot `hollow-mill` at the same coordinates after the change
   and confirm the mill is in frame and that the mill is still visible from where the player
   actually stands, which is the acceptance that matters.

## One thing to check on the device

If the AFTER frame is genuinely trees rather than shrubs, then `anchors` does not contain
`hollow_mill` at the time `_tree_spots()` runs, and the 14 m rule never applied. That is worth one
`--devprint` boot with a count of instances within 3 m of that point, rather than another guess.
