# M14 soak analysis: the second-half miss is a place, not a decay

Two 30-minute soaks were measured on `05f745b` (game code unchanged from the M13 gate commit).

| run | environment | half 1 fps median | half 2 fps median | evidence |
|---|---|---|---|---|
| 1 | unplugged, 21% -> 13%, thermally throttled before the start | 44 | 43 | `soak/soak-report.txt` |
| 2 | charging (AC), 21% -> 25%, pre-soak sanity run first at 60 fps | **58 (PASS)** | **51 (FAIL)** | `../m14-soak2/soak/soak-report.txt` |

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

## What this means for the frame contract

- The floor is not met over a 30-minute walk, because 10 of those minutes are spent in the south-west
  corner. This is a real gap in the shipped experience, not a harness artefact: a player can walk there.
- The water arms (`wade/`) showed the water path moving primitives (8,450) and not the median, so water is
  not implicated by that instrument. The corner is worth an overdraw or shader A/B before any art change:
  a fixed-camera park at `-150,-90` facing the open sea and one facing inland, three repeats each, with
  `--wateroff` as one of the arms, would say whether the cost is the water plane filling that view.
- No optimisation was made in M14, and none should be made from this file alone: the milestone boundary
  is "fix only a demonstrated cause", and the cause here is located but not identified.
