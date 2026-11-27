# M8 checkpoint 1: desktop HUD text contrast (day + night)

Scope: desktop HUD only (clock, Found counter, movement hint) on the two M8 desktop
captures. This is not acceptance of all M8. No tablet, no APK, no HUD change was needed.

## Verdict

Real contrast, measured from verified glyph-interior pixels against the worst verified
plate-backing pixel beside them: **6.35:1 minimum across all six samples**
(threshold 4.5:1). ✅ The previously reported HUD failure of 2.25:1 was a broken
sampler, not a broken HUD. No HUD change and no recapture: the frames measured are
the original M8 captures (`build/m8/m8_hud_*.png`), archived byte-identical next to
this report and pinned by SHA-256 in `hud-contrast.csv`.

## Root cause of the false 2.25:1

The old `--frames` mode in `scripts/contrast_audit.py` sampled "the brightest pixel
whose luminance sat under a cap of 0.42" inside broad region rectangles. Two defects:

1. **Region overhang.** The rects were wider/taller than the actual rendered plates:
   - clock/counter rect `(16,12)-(236,108)` vs the real plate `(16,12)-(204,107)`
     (measured at pixel level in both frames),
   - hint rect `(16,640)-(656,708)` vs the real plate `(16,654)-(764,707)`.
   The bands sticking out of the plate are bare world: midday sand/sky at L≈0.417
   and grass at L≈0.42, which sit just *under* the 0.42 glyph cap and were therefore
   accepted as "backdrop".
2. **Wrong quantity.** The chosen pixel was never checked to be the plate behind the
   text; a bright grass/sky pixel beside the plate was graded as if the glyphs sat on it.
   `ratio(white, pixel at L=0.417)` is exactly `(1.05)/(0.417+0.05) = 2.25`, matching
   every old HUD row (day and night alike, because both frames expose a bright band).

While reworking the sampler a third, latent bug surfaced in the same file: frame
pixels (8-bit 0–255) were passed to `lum()`, which expects 0–1 floats, so every
frame-mode luminance was ~255²× inflated. Fixed with an explicit `lum8()`.

## What the new sampler does (measure-time, per run box)

- **Foreground**: the most frequent *glyph-core* colour inside the run box
  (pixel luminance ≥ 0.55): clock white `(255,255,255)`, counter cream `(255,237,166)`,
  hint near-white `(237,237,237)/(236,236,236)`, all confirmed interior runs of 460–2400 px.
- **Backdrop candidates** (worst case = brightest verified plate pixel): inside the
  *measured* plate rect, and
  - ≥ 4 px (Chebyshev) from every glyph/AA pixel of **any** HUD text run on the frame
    (anti-aliased halos and the label shadow blend are text coverage, not backing),
  - outside the 20 px rounded-corner zones (corner blends mix in whatever world pixel
    sits behind the plate),
  - a physically valid plate blend: the plate is `0.72·(0.05,0.08,0.10) + 0.28·world`,
    so even over a pure-white world every channel caps at `0.72·26 + 0.28·255 ≈ 90`;
    any pixel with a channel ≥ 92 cannot be plate backing (this rejects the day-sky
    bleed that briefly masqueraded as toast "glyph" pixels),
  - plate presence is gated first (≥ 5 % of the rect must be plate-family pixels):
    the hidden toast plate yields `0/12920` plate pixels in the day frame and zero
    glyph pixels in both, so it is **skipped, never reported as a pass**.

## Measured rows (also in `hud-contrast.csv`, one row per sample)

| period | label   | fg pixel (colour)      | worst verified backing (colour) | ratio   |
|--------|---------|------------------------|----------------------------------|---------|
| day    | clock   | (29,32)  (255,255,255) | (167,102) (71,76,75)             | 8.738:1  |
| day    | counter | (101,71) (255,237,166) | (167,102) (71,76,75)             | 7.455:1  |
| day    | hint    | (99,672) (237,237,237) | (36,654)  (72,79,68)             | 7.240:1  |
| night  | clock   | (29,32)  (255,255,255) | (150,15)  (80,86,90)             | 7.447:1  |
| night  | counter | (101,71) (255,237,166) | (150,15)  (80,86,90)             | 6.354:1  |
| night  | hint    | (99,672) (236,236,236) | (750,683) (41,51,53)             | 10.978:1 |

Cross-checks, all consistent:
- analytic worst case, plate at its authored 0.72 alpha over a *pure white* world
  = `(81,86,90)`: white 7.42:1, cream 6.33:1. No world colour can push the real
  backing brighter than that, so no future world tint can break 4.5:1 for these pairs.
- day plate over the bright sand beside the clock, `(211,191,163)`, predicts `(68,68,64)`;
  the frame literally contains `(68,68,64)` as the modal plate colour under the clock.
- the old sampler's `backdrop L=0.417` rows reproduce from bare sand/grass pixels
  outside the plate, confirming the overhang diagnosis.
- `--pairs` (design-time static composites, 15/15 ≥ 4.5) unchanged and still passing.

## Reproduction

```
cd "$(git rev-parse --show-toplevel)"
python3 scripts/contrast_audit.py --frames \
    docs/evidence/m8/m8_hud_day.png:day-hud \
    docs/evidence/m8/m8_hud_night.png:night-hud \
    --csv docs/evidence/m8/hud-contrast.csv
python3 scripts/contrast_audit.py --pairs
python3 ~/.local/state/drift-goals/verify_hud_checkpoint.py "$PWD"
```

`--csv` regenerates the table from the pixels; the handoff gate
(`verify_hud_checkpoint.py`) re-reads every row, re-hashes the frame, re-samples both
coordinates and recomputes the WCAG ratio itself.

## Region / overlay evidence

- `m8_hud_day.png`, `m8_hud_night.png`: the measured source frames (SHA-256 in the CSV;
  identical to the originals under gitignored `build/m8/`).
- `hud-contrast-day-annotated.png`, `hud-contrast-night-annotated.png`: top plate
  (2× nearest, no JPEG anywhere) and hint band, each sample marked — `F*` red ring on
  the foreground glyph pixel, `B*` yellow ring on the worst backing pixel.

## Limitations

- Worst-case is bounded to what is physically reachable: plate backing pixels are
  capped by the alpha composite above (channel < 92); observed maxima stay far under
  the analytic white-world cap `(81,86,90)`. A darker backdrop (night sea, shadowed
  grass) only raises the ratios.
- Run boxes are authored in the 1280×720 base space and height-scaled (canvas_items
  stretch); the captures are exactly 1280×720 so the scale factor is 1. Other window
  sizes would need re-measured boxes, not re-validated physics.
- Toast/caption text exists in neither capture (the toast panel is `modulate.a = 0`
  outside toast events), so no toast row is claimable here; its static pairs
  (`--pairs`: 11.33:1 toast, 12.22:1 caption over the worst bright-sand composite)
  remain the only toast evidence until a frame with a live toast is captured.
- Retired with this rewrite: the old parchment frame-rect sampling (`journal`,
  `settings`, `dialog`, ... kinds). A brightest-pixel rule is ill-posed for dark ink
  on light paper, and the parchment panels are opaque by construction, which is what
  `--pairs` asserts. `--frames` now accepts only the HUD kinds.
- WCAG ratios are computed on rendered sRGB pixel values (standard formula,
  `verify_hud_checkpoint.py` recomputes them identically from the PNGs).