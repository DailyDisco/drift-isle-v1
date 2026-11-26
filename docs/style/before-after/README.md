# Before / after board (desktop comparison)

The eight Phase-4 shots, captured at the **polish baseline `756cc41`** and at the
Phase-4 commit shown in each caption, side by side.

**These frames are desktop captures** - `scripts/run_desktop.sh` in SNAPSHOT mode
(windowed 1280x720, headless-ish launch/kill loop). They document the *look* delta
between the two commits; they are not tablet evidence. The tablet surface for the
same build is the `docs/tablet-*.jpg` gate shots and `docs/evidence/polish/`.

Each frame pair uses identical harness arguments - `--fresh --lane boardlane`, the
same `--hour`, and `--at x,z` + `--face x,z` so position AND heading match (the
pair check on `peak.jpg` confirms pixel-for-pixel alignment). Time-of-day differs
per scene by design: harbour noon 12.0, harbour dusk 19.3, night 23.0, aerial day
12.0, moor/hollow 17.0, lake shore 18.5 (drinking-at-dusk), peak 12.0.

| board | scene |
| --- | --- |
| `harbour-noon.jpg` | spawn shelf toward the dock head, noon |
| `harbour-dusk.jpg` | same view at dusk |
| `night.jpg` | same view at 23:00 |
| `aerial-day.jpg` | fixed `--aerial` crane over the whole island |
| `moor.jpg` | Greydown Moor table, facing the pass |
| `hollow.jpg` | Wren Hollow bowl, facing the lake |
| `lake-shore.jpg` | the reed channel shore, dusk |
| `peak.jpg` | Old Peak below the observatory slope |

`capture-before.txt` / `capture-after.txt` record the exact commit each side was
shot at. The after side was refreshed at the final close-out commit `9f5d404`
(look-neutral commits since the first board: the after frames are re-shot, not
carried over). The before-half frames for the refresh were cut from the previous
composed board (the loose before pngs were not kept in the repo), and the boards
were recomposed with `magick` (900x502 frames, flush join, 40 px black caption
strip; left label tan `#d8c08a`, right label grey-green `#7c8a6c`, 22 pt). Regenerate either side with `scripts/board_shots.sh`
(`SIDE=before BEFORE=756cc41` checks the baseline out and returns to the branch
even on failure; `SIDE=after` shoots HEAD). The after side is refreshed at the
final close-out commit so the board always names the shipped build.

Convenient deltas to look for: the warmer colour grade and fog pass (all scenes),
the chart-on-paper atlas and its now-visible minimap terrain (compare minimap
panels in `night.jpg`), the round drawn-icon HUD buttons replacing the text pills,
and the day/time text on its dark pill instead of floating on the sky.