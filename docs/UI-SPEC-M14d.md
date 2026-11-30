# M14d UI specification

Rank 5 of `docs/GRAPHICS-1.0.md`, with the numbers already worked out so the lane spends its turns
on pixels rather than on decisions. Every value below is measured from the current tree, and every
deprecation of a value is deliberate.

Coordinates are in the HUD's authored 1280x720 space. The panel is 2944x1840 at `scale=2.300`,
so **48 dp = 110.4 px of authored space** and that is the floor for anything a thumb must hit.

## 1. The settings sheet must fit (this is what unblocks gate leg `[16d]`)

- Twelve M8 rows sit above five audio bus rows. On the tablet the sheet's last rows fall under
  the thumb cluster, and a row that is clipped never reports `SPOTB`, so no amount of injected
  scrolling can reach it. Five gate runs and one manual probe produced zero `SPOTB` lines for the
  bottom row, which is what clipping looks like.
- **Fix by layout, not by more swipes.** Either shorten the row pitch so all seventeen rows fit
  in the visible sheet above the cluster, or give the scroll view a bottom inset equal to the
  cluster's top edge minus 12 px, so its last row can be scrolled clear of the discs.
- **Verification:** with the sheet open and scrolled to its end, the engine must report `SPOTB`
  for `vol_master1`, `muted1`, `vol_music1`, `vol_amb3`, `vol_sfx4` and `vol_ui3`, and a tap on
  each must produce its `SETTINGS set` line. That is exactly the gate's `[16d]` assertion; the
  point is that it now passes because the sheet fits.

## 2. Thumb cluster and buttons

- Current discs are 96x96 authored px, which is 41.7 dp: **too small**. They must be at least
  110 px, and this milestone's brief says shrink them about 20 percent, which cannot both be true
  of the same disc. Resolve in this order: raise the disc to 110 px, then reclaim the label pills
  and gaps around them so the cluster's footprint does not grow. A smaller disc is not an option.
- Pills: one per disc, `custom_minimum_size` sized to their text (currently 84 px wide and 64 px
  tall), sitting 8 px above the disc, never overlapping a neighbouring pill. `TEND` overlapping
  `JOURNAL` is the recorded bug.
- Corner HUD (clock, counter, minimap) hides while any modal is open: journal, atlas, dialogue,
  settings, pause.

## 3. Text contrast

- Ink on parchment is already good: `HUD_INK (0.25, 0.18, 0.10)` on `HUD_PARCH (0.94, 0.89, 0.76)`
  measures **10.16:1**, and a real frame samples at 8.95:1.
- The failing pair is cream on parchment: `(0.97, 0.94, 0.86)` on parchment is **1.12:1**, which
  is what `NEXT` looks like over bright sand. `NEXT` and any pill that floats over gameplay must
  use `HUD_INK` on a parchment plate, not cream text on the world.
- Verify with `scripts/contrast_check.py`:

  ```
  ./scripts/contrast_check.py --fg 0.25,0.18,0.10 --bg 0.94,0.89,0.76
  ./scripts/contrast_check.py --frame docs/evidence/m14d/panel-journal.png --rect 40,80,600,200
  ```

  Named-colour mode answers "is this pair allowed"; sampled mode answers "does this region read",
  taking the darkest 5 percent and brightest 95 percent inside the rectangle and reporting the
  worse case. Exit code 0 means the target cleared.

## 4. Journal and atlas

- Every text control already sets `AUTOWRAP_WORD_SMART` (`dlg_line`, `region_legend`, row labels),
  so clipping is a **width or container** problem, not a wrap flag. Give the entry body a fixed
  inner width equal to the panel's width minus 2 × 16 px padding, and let its height grow.
- Remove the horizontal scrollbar entirely: the panel scrolls vertically only. Any entry that
  wraps to six lines is still proof that nothing is cut, so use the longest journal entry in the
  content table as the test case.

## 5. Minimap ink

- Contours are cream-on-cream today. Draw them in `HUD_INK` at 0.55 alpha, 1.5 px, and keep the
  discovery dots and the north tick unchanged. Sampled contrast on the map plate must clear 4.5:1
  against the parchment, which `HUD_INK` does at 10.16:1 before alpha and still near 6:1 after.

## 6. Clouds

- `world.gd` already builds `clouds_a = _build_clouds(18, …)` and a second layer, so the count is
  in range (12 to 18 for the near layer). What is wrong is the shape: they are faceted ellipsoids.
- Replace the mesh with a soft-edged card: one 128x64 RGBA texture, radial falloff over its outer
  third, tinted by hour, opacity 0.55 to 0.75, no shadow, no glow, no fullscreen pass. Keep the
  existing drift speeds and heights so the sky's motion does not change.

## 7. Out of scope, repeated because it is easy to drift

No post effects of any kind: `WorldEnvironment` glow measured -27 fps and one blended
2944x1840 vignette quad cost +12 to +33 points of under-55 dips. No `DIFFUSE_LAMBERT_WRAP`, no
AgX, no new shadow casters, no geometry, no character work, no save or gameplay change.
