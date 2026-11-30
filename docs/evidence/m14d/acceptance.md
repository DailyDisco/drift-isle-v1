# M14d acceptance: sky and UI polish (rank 5 of docs/GRAPHICS-1.0.md)

Date: 2026-11-30. Executor: omp, local Flash-Next only. Tree before work: `ec32df1`
(M14c closed, gate exit 0). Branch `release/1.0`.

**Status: CLOSED. `Current milestone` moves to M15.**

## What changed

- `game/scripts/ui_layer.gd`
  - Thumb discs 96 -> 110 base px (`_hud_btn`): 96 measured 41.7 dp on the tablet, under the
    spec's 48 dp floor (110.4 authored px at scale 2.300 / 2.125 px/dp). Gaps reclaimed
    (separation 18 -> 8, right margin 30 -> 20): cluster 484 px wide vs 468 before, bottom edge
    unchanged (y -204, disc bottom 94 px off the panel bottom as before).
  - First-use word row (`fu_row`) rebuilt as a text-sized pill row: per-pill width follows the
    word, the row hangs from the cluster's right margin with `GROW_DIRECTION_BEGIN` on both
    axes. Fixes the recorded defect (JUMP pill clipped off the right edge at LARGE text) and
    keeps every word off its disc (row bottom 8 px above disc tops; 12 px at LARGE).
  - Prompt discs (TALK/TEND/ACT) at (-484, -376): bottom clears the cluster top by 40 px, top
    clears the word row by 20 px (LARGE: 8 px). The old -320 bottom sat 20 px INSIDE the
    cluster over 120 px discs, the recorded `TEND`-on-`JOURNAL` overlap; nothing overlaps now.
  - Corner HUD behind modals (`_set_corner_hud`) widened: the top-left clock/counter plate
    (`_info_panel`) hides with the minimap, discs, words and pills. Proven on the tablet frame
    `tablet/panel-journal.png`: the plate's corner shows world pixels, not the parchment plate.
  - Right-handed cluster y follows the disc change (-204 shipped, -190 classic).
  - New dev switch `--hudfit` (UI): one self-verifying `HUDFIT` line after layout settles -
    every visible HUD rect, every visible pair intersecting > 4 px^2 (`OVERLAP`), any rect off
    the viewport (`OFFSCREEN`), and `HUDFIT rects=N bad=M`. It is the acceptance instrument for
    "no overlapping buttons at default and LARGE text size"; a harness greps it instead of
    eyeballing frames. `HUDFIT ` added to the string-guard structural prefixes in
    `game/tools/validate_content.gd` (same rule as `UPOINT `, `SPOT `, `JOURNALFIT `).
- `game/scenes/world.gd`: cloud deck opacities 0.82/0.52 -> 0.72/0.60, inside the spec band
  0.55..0.75 (`docs/UI-SPEC-M14d.md` 6). Counts (18/12), heights, drift speeds and the soft
  hour-tinted card shader M14c shipped are unchanged; no post effect of any kind.
- `scripts/m14d_frames.sh` (new): matched-camera before/after desktop rigs with pose sidecars
  and a zero-frame refusal (a `want()`-guard regression cannot ship a silent "ok").
  `scripts/m14d_batch.sh` (new): the device contract in one admitted batch - vault, build +
  install, 30-min soak, gate, rank-5 device frames + `--hudfit` at both text sizes, vault
  re-check with restore-on-drift.
- Items that needed NO code because M14c already landed them (verified, not assumed): the
  journal prose wraps with `hscroll=0` (M14c), the minimap contours were darkened to
  (0.22, 0.14, 0.07) in `world._make_base_map` (M14c), `NEXT` is cream on the dark `_btn` fill
  plus the parchment dialogue plate (no white-on-sand pair survives in the tree).

## Acceptance, line by line

- [x] **Matched-camera panel frames for journal, dialogue and minimap, before and after** -
      `docs/evidence/m14d/before|after/` (7 poses each, sidecar `.args` matched;
      `board-index.txt`: `7 pair(s) built, 0 before-frame(s) without an after` via
      `scripts/montage_pairs.sh docs/evidence/m14d M14d`). Sky before/after pairs:
      `board-sky-day.png`, `board-sky-dusk.png`. Tablet-side frames under
      `docs/evidence/m14d/tablet/` (sky-dusk, panel-journal, panel-dialogue, panel-minimap,
      hudfit, hudfit-large, each with its engine log).
- [x] **No overlapping buttons at default and LARGE text size** - `HUDFIT rects=9 bad=0` at
      1280x720 default (`desktop-hudfit.log`), LARGE 1.18 (`desktop-hudfit-large.log`), night
      23:00 with TALK up (`desktop-hud-night.log`, `rects=8 bad=0`), and ON THE TABLET at
      default and LARGE (`tablet/hudfit.log`, `tablet/hudfit-large.log`: `HUDFIT rects=9 bad=0
      win=1280x800`). Boards `board-hud-default.png`, `board-hud-large.png` show the same.
- [x] **`NEXT` contrast >= 4.5:1 on sand** - named pair cream (0.94,0.89,0.76) on the shipped
      `_btn` fill (0.1,0.16,0.18): 11.78:1; moss-modulated fill as measured on the tablet:
      5.20:1. Sampled from frames: desktop dialogue NEXT 5.66:1, tablet dialogue NEXT fill
      5.03:1 (`contrast_check.py`, exit 0 each). No cream-on-world text remains.
- [x] **Journal has no clipped line and no horizontal scrollbar in any entry** - engine line
      `JOURNALFIT panel=886 rows=163 over=0 hscroll=0` on desktop
      (`after/panel-journal.log`) AND on the tablet (`tablet/panel-journal.log`).
- [x] **Touch targets >= 48 dp; corner HUD hidden while a modal is open** - discs 110 px
      (47.7 dp authored, ~55 dp panel-measured min axis), prompt disc 110 px
      (`TALKPOINT size=253x253` panel px = 119 dp), settings rows stay 48 px tall. Gate
      `[14]`/`[16d]` tap every disc and row by reported coordinates: PASS. Corner rule:
      `tablet/panel-journal.png` top-left shows world, not the clock plate.
- [x] **Settings sheet fits, all five audio bus rows reported and tappable** - gate `[16d]`
      passed every leg on the FIRST run of this batch (SPOTB re-report, all six `SETTINGS set`
      taps, mix read-back moved, bytes persisted across relaunch): `gate-run.log` lines
      117-141. The sheet geometry itself is unchanged from M14c, where `[16d]` also passed;
      M14d proves it does not flake a second time.
- [x] **`validate.sh` and `verify_adhoc.sh` exit 0; both soak halves median >= 58** -
      `VALIDATE OK` (desktop, after the last edit); gate **182 PASS, 0 FAIL, AD-HOC
      VERIFICATION PASSED, exit 0** (`gate-run.log`); soak halves fps median **60 / 60**,
      prims 159,780 / 137,004 <= 230k, VRAM peak 201.2 MB, under-55 0.0%
      (`soak/soak-report.txt`). `python3 scripts/tools_selftest.py` 47/47 PASS.
- [x] **Player save md5 unchanged** - `save_player.json` md5 `487b6576e92235153253d29f4b56177d`
      rescued pre-gate, re-checked 25 s after restore (`.json` and `.json.bak`), and
      `VAULT INTACT build/save-vault/m14d-batch-20261130-070259 (every save* md5 matches, no
      new save* files)` at batch step 6. Every probe ran on disposable lanes
      (`m14dbefore`, `m14dafter`, `m14d*` frame lanes, `m9gate`, `soak`); the player lane was
      never opened by a test run.

## Contrast measurements (all `scripts/contrast_check.py`, exit 0)

|Pair|Where|Ratio|
|---|---|---|
|cream on dark `_btn` fill|named|11.78:1|
|cream on moss-modulated fill|tablet pixel (70,99,82)|5.20:1|
|NEXT bar|desktop `after/panel-dialogue.png` rect 215,190,850,65|5.66:1|
|NEXT bar|tablet `tablet/panel-dialogue.png` rect 470,540,1980,120|5.03:1|
|dialogue line ink|tablet rect 480,300,1500,160|9.67:1|
|journal ritual rows|tablet rect 460,724,2040,432|4.65:1|
|first-use words|tablet default / LARGE|6.61:1 / 8.39:1|
|first-use words|desktop night 23:00|4.75:1|
|body ink on paper|measured pixel pair|6.43:1|
|contour ink on map paper|named (0.22,0.14,0.07)|(11.03:1 before alpha)|
|contour ink on rendered paper|desktop revealed atlas `desktop-atlas-revealed.png`, darkest brown ink (38,22,10) vs paper (239,227,194)|13.68:1|

Rectangle method note: the tool takes darkest 5% vs brightest 95% inside the rect; rects were
tightened to glyph rows or fills (the wide rects initially bled over the gold moss border and
the sea behind the minimap, which is not a text pair). The minimap rect on an unrevealed map
samples fog over paper (1.27:1) because contours only exist under explored fog; the explored
pair is the named one above, drawn by the M14c-darkened pen.

## Scope kept

No geometry, landmark, character or water change (diff touches only `ui_layer.gd`,
`world.gd` cloud-opacity lines, the string-guard prefix list, and new scripts). No fullscreen
post, no `WorldEnvironment` glow, no new shadow casters. No save or gameplay change, no store
assets. Cloud counts/heights/drift unchanged. The seven `docs/tablet-*.jpg` +
`docs/evidence/m7/tablet-pause.jpg` + `docs/evidence/m9/settings-bus-rows.jpg` updates are the
gate's own captures from this run, committed with the milestone.

## How to re-check

- Frames/boards: `SIDE=before|after ./scripts/m14d_frames.sh`, then
  `./scripts/montage_pairs.sh docs/evidence/m14d M14d`.
- Overlap audit: add `--hudfit` to any desktop SNAPSHOT or tablet dev_args run; grep `HUDFIT`.
- Device contract: `~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14d_batch.sh`.

## Open / carried to M15

- The tablet-side `[16d]` scroll leg still scrolls the sheet (rows exist below the fold by
  design); it is honest and passing, two batches in a row. No action.
- Standing observation, unchanged: standing in the sea at the dock head dips to 46-52 fps
  (docs/STATUS.md). Not rank 5, not touched.