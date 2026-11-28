# M10b acceptance: HUD rebuild

Date: 2026-11-28 (runs spanned the night of 2026-11-27/28).
Build: `release/1.0` at the M10b code commit (tree clean before the device batch).
Gate: `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` -> `gate-verify_adhoc.log`,
**150 PASS / 0 FAIL**, `AD-HOC VERIFICATION PASSED` (exit 0). Log sha256 begins `a475e6a3`.

## What changed (Work list, roadmap M10b)

1. **Plates.** Clock/counter plate, minimap plate, journal, settings, pause, atlas and toast
   all draw parchment/cream now; every HUD label is dark brown ink. No near-black plate
   survives; sampled worst-backdrop pairs below. Frames: `m10b_hud_day.png`,
   `m10b_hud_night.png` (desktop 1280x720), `m10b_device_day_check.jpg`,
   `m10b_device_night_check.jpg` (tablet 2944x1840, sha256 `3599ea6b...` / `7a7b6188...`).
2. **Clock and counter.** Day + time kept; `Found 0 / 125` replaced by the discovery-stamp
   glyph (filled disc, four-point star punched out; `_icon_tex("count")`) plus a bare count
   (`0`, not a fraction; `ui_layer.gd` line 719). Frames above; toast wording in
   `m10b_toast.png`. `--hudclassic` keeps the old fraction for A/B attribution.
3. **Minimap.** Parchment corner map at spawn with coastline etch, rotating player arrow,
   soft fog edge, north tick (`N`), and discovery stamps.
   `m10b_device_minimap_day.png`, `m10b_device_minimap_night.png`.
4. **Thumb cluster.** Four discs: journal, settings, pause, ascend. The X disc is gone and
   the atlas sheet folded into journal navigation (`UPOINT atlas=-1,-1`, gate [16c]).
   One icon weight, first-use labels (`m10b_caption.png` cluster labels), pad focus proven
   by gate [20] keyboard/pad navigation. `m10b_device_cluster_day.png`,
   `m10b_device_cluster_night.png`.
5. **Caption bar.** Width constrained to its text and parked above the cluster:
   `m10b_caption.png` (sampled pair `hud10b-caption` 9.333:1).
6. **Joystick.** Dark rim so the ring reads on pale sand (`m10b_device_cluster_*`), hidden
   until first touch, faded while held; gate [6] still proves touch-drag movement.
7. **Redraw + print waste.** Both HUD canvas items repaint only on state change; dev switch
   `--hudredraw` prints `REDRAW pad=.. map=.. stam=.. frames=..` every ~60 frames. Gate
   world.gd prints (`STARS`/`MARK`/`PERF`) moved behind `--devprint`: a headless boot
   without it logs zero of them (`build/walkredraw.log`, 0 matches; `world.gd` line 602).

## Acceptance checklist

- [x] **Parchment plates, >=4.5:1 day and night.** `hud-contrast.csv`: 16 sampled pairs,
  minimum **9.036:1** (night clock); every pair >= 9.0. Method: text-ink pixel vs its own
  worst in-plate backdrop pixel (`scripts/contrast_audit.py`, kind `hud10b*`).
- [x] **Icon+count, no chore fraction.** Visible in all six HUD frames; ES strings updated
  in the same commit (`game/content/i18n/strings.csv`).
- [x] **Minimap arrow + soft fog edge at spawn.** `m10b_device_minimap_day.png` /
  `_night.png`: arrow, fog falloff and `N` tick present at spawn, both times of day.
- [x] **Player arrow rotates with facing; discoveries shown.** Measured heading of the
  ink chevron inside the marker: **112deg** at spawn (`m10b_hud_day.png`, sha `f51351e5...`)
  vs **-73deg** mid-demo (`m10b_arrow_walk.png`, sha `57c54e4a...`, desktop `--demo` at the
  lighthouse with two discovery stamps visible). The two device frames are both spawn-facing,
  so rotation is proven on desktop, not on the tablet frames. Discovery stamps render via the
  reveal path proven by gate [8] (`found=1`) + [12] liveness + the atlas frames.
- [x] **Four thumb buttons, each proven by touch on the tablet.** Gate [16c]: ascend fired
  jump, pause opened the rows, RESUME closed it, settings opened the sheet, journal opened
  the book; fifth disc reported off-cluster (`atlas=-1,-1`).
- [x] **Redraw flat while still.** Gate [16c] PASS on the line
  `REDRAW pad=0 map=0 stam=0 frames=1201`. In the same window the counter logged
  `pad=1` once (first-use label fade, ~25 s) and `pad=2` twice around the pause open/close
  at 00:40:51-00:40:58 (`hermes-verify-driftisle.log.44` lines 104/113). The two `pad=2`
  counts align with `_pad_hi`/`_pad_unhi` in the pause open/close path; attribution by code
  reading (inference), not a trace. Zero repaints at rest.
- [x] **Gate exits 0; save md5 unchanged outside the test lane.** `gate-verify_adhoc.log`
  tail: every `save*` including `.bak` md5-verified after restore, plus the 25 s recheck
  (`save_player.json` stable at `b651f589...`), `AD-HOC VERIFICATION PASSED`.

## Notes and honest gaps

- Headless `--hudredraw` stays `0` because `_draw` never fires without a renderer; the
  device window is the proof, headless only proves the switch arms (`AB hudredraw=1`).
- `--face` pins the camera, not the player, so arrow-rotation frames use `--demo` instead
  (two static facings produced identical arrows, correctly).
- The 15-min real-touch session (`audit_probe.sh session`) was not re-run this milestone;
  the gate's [16c] touch probes plus the full 150-check suite cover the HUD surface.
- Perf: no primitives/draw change claimed; HUD is CanvasLayer-only and VRAM was not
  re-sampled this pass (M8 figure 0.0 MB stands until M14).