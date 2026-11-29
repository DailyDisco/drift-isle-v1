# M14 soak analysis: the second-half miss is a place, not a decay

Two 30-minute soaks were measured on `05f745b` (game code unchanged from the M13 gate commit).

| run | environment | half 1 fps median | half 2 fps median | evidence |
|---|---|---|---|---|
| 1 | unplugged, 21% -> 13%, thermally throttled before the start | 44 | 43 | `soak/soak-report.txt` |
| 2 | charging (AC), 21% -> 25%, pre-soak sanity run first at 60 fps | **58 (PASS)** | **51 (FAIL)** | `soak2/soak/soak-report.txt` |

Run 1 is unusable as a frame reading for reasons recorded in `acceptance.md` (throttled start, and two
120 s clips recorded inside its window by the `seq` bug). Run 2 is the measurement to reason from: it ran
on a charging tablet that had just done a 5-minute sanity soak at 60 fps, its thermal clause passed
(worst status SEVERE for a single sample, `Thermal Status` MODERATE otherwise, battery 21% -> 25%, AC
powered, battery temperature peak 33.1 C), and its first half met the floor at 58.

## The second half fails because of where the walker is standing

Per minute (`scripts/minute_table.py ../m14-soak2/session/engine.log`): minutes 0-18 alternate 53-60 fps
while the player crosses the island; from minute 19 the position pins to roughly `x=-130, z=-75` and fps
sits at 46-55 with 20-100% of samples under 55, for the rest of the run. It never recovers because the
walker stays there.

Attribution by 30 m cell over that log (samples placed by their own `pos=`):

| cell (x, z) | samples | under-55 | fps median | prim median | draw median |
|---|---|---|---|---|---|
| (-150, -90) | 188 | 90.4% | 48 | 138,082 | 134 |
| (-150, -60) | 28 | 100.0% | 45 | 140,093 | 128 |
| (-120, 60) | 11 | 90.9% | 47 | 202,260 | 178 |
| (-30, 120) | 22 | 90.9% | 49 | 168,187 | 165 |
| (-150, 0) | 28 | 78.6% | 47 | 152,001 | 115 |

Split by elapsed time: 0-19 min reads fps median 58, prim median 199,742, draw 178, 34% under 55;
19-30 min reads fps median 50, prim median **141,055** (LOWER), draw 145 (LOWER), 77% under 55.

**The slow place is cheap in the terms this project has been budgeting.** 48 fps median at 138k
primitives and 134 draw calls rules out geometry and draw-call count as the cause; the same build holds
58-60 at 200-250k primitives elsewhere. What is left is per-pixel cost: fill, overdraw, or a shader term
that only this corner exercises. That is a hypothesis, not a measurement: nothing here samples overdraw.

## The corner is slow only while the camera sweeps: a fixed park there reads 56-60

The next measurement the note above asked for was run in the same cell: three paired 120 s parks at
`--at -150,-90` (the engine snaps to `-132.0, 4.1, -95.5`) facing `-150,-160`, arms `base` against
`--wateroff`, evidence `corner/` (`arms.tsv`, per-run `ab/attribution.tsv`, `run*-*.log`).

| arm | fps median (3 runs) | fps min (3 runs) | prim median | draw | vram |
|---|---|---|---|---|---|
| base | 56-60 | 52-58 | 118,626 | 86 | 221.2 MB |
| `--wateroff` | 60-60 | 57-59 | 110,176 | 85 | 221.2 MB |

Medians overlap, so the water plane is not shown to set this place's level; its minimum sat 1-5 fps below
base's in all three pairs (report-only), consistent with the cove arms.

The disagreement is the finding. In the same cell the walking session's samples carry draw median 117-155
and read fps median 46-53 (138 of those 216 samples are wading, `y=-1`, at fps median 46 with 100% under
55), while a fixed park carries draw 86 and reads 56-60. Roughly 40-80% more draw calls per frame during
the walk, and the frame cost arrives with them. That points at what a moving, sweeping camera pulls into
view (and at the wading state) rather than at the corner's static geometry or at the water shader alone.
It is still a hypothesis: nothing here counts objects entering the frustum, and the park is one heading.

## The dominant term is camera motion, and the shadow pass is part of it

Parks at the slow cell read 59-60 at noon (`inland/`) and 57 at night (`night/corner/`), so neither the
place nor the hour reproduces the walk's 48. What the walk has that no park has is a camera being dragged
- `creep_talky` swipes the look every 1-3 s. One spot, one build, hour pinned, one logcat collector:
60 s with the camera held, then 60 s dragging it every 1.2 s (`sweep/sweep.log`).

| run | still | sweeping | under-55 still -> sweep | draw median still -> sweep |
|---|---|---|---|---|
| base | 57 | **50** (min 40) | 10% -> 90% | 637 -> 101 |
| `--shadowoff` | 59 | **54** (min 45) | 0% -> 52% | 599 -> 83 |

The drop arrives with camera motion and with *fewer* draw calls and primitives in frame, so it is not what
the camera ends up looking at. Shadows are a measured share of it: with the shadow pass off the sweep
holds 54 instead of 50 and the under-55 share halves, which is consistent with the project's standing
note that the shadow pass bills ~64% of in-frame primitives. About 3 fps of the ~7 fps motion cost remains
when shadows are off and is not attributed here.

This reframes the carried question. The session's sub-55 share is dominated by a cost that every player
pays continuously (moving the camera), not by the water path, the time of day, or one bad corner; the
corner only made it visible because the walker sat there. The water arms and the corner arms both read
56-60 because both hold the camera still.

## What this means for the frame contract

- The floor is not met over a 30-minute walk, because 10 of those minutes are spent in the south-west
  corner. This is a real gap in the shipped experience, not a harness artefact: a player can walk there.
- Both water instruments (`wade/` at the cove and `corner/` here) move primitives by 8,450 and the median
  by nothing, so the water path is not implicated by either.
- The motion cost has one measured component (the shadow pass, ~4 of ~7 fps) and one unattributed
  remainder (~3 fps). Every lever on the shadow pass is a look decision - shadow distance, atlas quality,
  which casters survive at range - so it belongs to the owner, not to an agent acting under "no art
  changes". Until that decision is made the 30-minute floor stays unmet and M14 stays open.
- No optimisation was made in M14, and none should be made from this file alone: the milestone boundary
  is "fix only a demonstrated cause", and the cause here is located but not identified.
