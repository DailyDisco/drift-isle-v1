# Store assets: what to shoot and what it must show

Play's minimum for a game is two screenshots per device type; this project ships eight for the
tablet and four for phones, plus a feature graphic and an icon. All of it comes from the
shipping build on the tablet, never from the desktop.

## Screenshots

Tablet, 2560x1600 or larger, landscape, no letterboxing, no added text or frames:

1. Harbour at noon, the dock and the boat in frame, parchment HUD visible.
2. The first discovery and its journal page, both legible.
3. A resident's dialogue with their portrait line.
4. The soup pot ritual mid-stir, steam visible.
5. The atlas with fog cleared around the harbour.
6. The keepsake shelf with provenance lines readable.
7. Dusk over the lake.
8. Night on the peak with stars and the observatory.

Phone, 1080x2400 or larger, portrait, four shots:

1. Harbour at noon.
2. Journal page.
3. Dialogue.
4. Dusk over the lake.

The 2400x1080 phone layout is a smoke check, not a tuned layout, so prefer shots where the
touch controls sit clear of the subject.

## Feature graphic

- 1024x500, no text smaller than 40 px, the title not cropped at the edges.
- Show the harbour at dusk with the lighthouse lit; it reads at thumbnail size better than the
  noon pastel.

## Icon

- 512x512 PNG, 32-bit, no transparency in the outer 8 px.
- A single readable silhouette: the gull over the dark harbour, or the lighthouse alone. Do not
  put the title on the icon.

## Capture recipes that worked (2026-11-30, version code 100)

The device frames in this pass were taken with `files/dev_args.txt` on the installed debug
build, then cropped to drop the system navigation pill only:

```
# harbour noon, the dock and the boat
--lane store-1 --hour 12.0 --skip-title
# journal, first discovery and its stamp
--lane store-2 --hour 12.0 --skip-title      then tap JOURNAL
# atlas with the harbour revealed
--lane store-5 --hour 12.0 --skip-title      then tap ATLAS
# keepsake shelf with provenance lines (needs a staged save: ten keepsakes and letters)
--warmthspot shelf --lane store-6-shelf --hour 12.0 --skip-title
# dusk over the harbour with the lighthouse, a gull and the fireflies
--lane store-fg --hour 18.2 --skip-title --at -25,-24 --face -25,-92
```

`--at x,z --face x,z` places the player and sets the camera yaw, so frames repeat. The shelf
sheet scrolls: before the M14 fix a full save pushed its title and CLOSE button off the
tablet screen, so shoot it only on a build at or after that fix. The lake dusk frame came
from the gate's capture leg; the peak night frame needs a re-shoot under the arch, because
the pass that ran first stood outside it with the sky hidden by the mountain.

## How to capture

1. `scripts/board_shots.sh` for the dialogue, journal and settings panels.
2. The gate's capture legs (`verify_adhoc.sh`) for day and night HUD frames.
3. `scripts/m14b_frames.sh` and the earlier `m10b_capture.sh` for matched-pose frames.
4. Archive originals under `docs/evidence/store/` with the build hash in the file name, and put
   only the cropped exports under `docs/store/`.

## Checks before upload

- No frame from a build with debug text, `--devprint` lines or a visible fps counter.
- No save-lane name visible anywhere.
- Every frame matches what a fresh install shows: no cheats, no injected progress.
- Filenames carry the version code, so a later rebuild cannot be confused with these.
