# M8 accessibility checklist

Scope: the shipped UI of M1-M7 plus the M8 additions. Every row names the frame
(`build/m8cap/*.png`, archived copies under `docs/evidence/m8/`) AND the engine log line that
proves the behaviour; a row without both is not claimed. Contrast numbers are the measured
WCAG ratios from `hud-contrast.md` (HUD) and `panel-contrast.csv` (journal, atlas, dialog,
toast/caption), recomputed from the PNGs by `scripts/contrast_audit.py`, never typed in.

| # | Requirement | Status | Evidence (frame + log line) |
|---|---|---|---|
| 1 | Text contrast >= 4.5:1 on every UI surface, day and night | PASS | HUD 6.35:1 min (`hud-contrast.md`, `m8_hud_day.png` + `m8_hud_night.png`, `hud_day.log`/`hud_night.log` SHOTSAVED+PERF); panels (journal/atlas/dialog/toast/caption, EN day + night, ES) in `panel-contrast.csv` from `--pairs` (rendered-pixel or opaque-plate worst-case) |
| 2 | Colorblind-safe options: discovery markers have classic / shapes / shapes+colors | PASS | `atlas_shapes.png` + `atlas_shapes.log` `MARKERS shapes=1`; journal and map use the same `markers` setting (`ui_layer.gd` `_marker_tex`), applied via settings row (`settings.log` `SETTINGS set markers`) |
| 3 | Subtitles/captions for ambient audio cues | PASS | `caption.png` + `caption.log` `CAPTION ambience=1` (caption panel visible only when `captions=1`; default OFF is the user choice, ON is a settings row) |
| 4 | Hold vs toggle run (no sustained input required) | PASS | `run_toggle.png` + `run_toggle.log` `SETTINGS set run_mode` ; desktop walk proof `runwalk-toggle.log` (`RUNTOGGLE latched=1`, `RUNNING s1 v=6.90 run=1`) vs `runwalk-hold.log` |
| 5 | Text size: Small / Normal / Large live-apply and persist | PASS | `settings_large.png` + `settings_large.log` `DEBUG textscale=1.18 setting=1.18`; `journal_large.png`, `title_es_large.png` `TITLE textscale=1.18 from save` (persistence line) |
| 6 | Reduced motion option (birds, beam, bobbing, camera drift, screen shake) | PASS | `motion.png` + `motion.log` `MOTION reduced=true k=0.0`; `camera_rig.gd` gates the idle drift on `_reduced`, `world.gd` bills the sky/water `motion_k` shader param (k=0.0 = level) |
| 7 | Localization: EN and ES, every panel repaints live | PASS | `journal_es.png`, `atlas_es.png`, `settings_es.png` + `settings_es_large.log` `I18N es rows=559 language=es active=es`; ES contrast rows in `panel-contrast.csv`; device proof from M7 (`tablet-title-es.jpg`) |
| 8 | Full-screen layouts without clipping at three aspect ratios | PASS | `m8_aspect_2944_1840/1280_720/2400_1080.png` + `m8_aspect_atlas_*` from the guarded device batch (settings and atlas legs per size, `wm size` restored after each); `scripts/edge_scan.py` clean on all six, only world-backed pixels at the phone's right edge |
| 9 | Three input paths navigate every panel (kbd / pad / touch) | PASS (M6+M7, re-verified by gate) | M6 padtest 42/42 desktop+tablet, M7 gate rows [11]-[14]; re-exercised by `verify_adhoc.sh` [14] on the new settings panel (scroll container) in the M8 batch |
| 10 | Toast + caption legibility on the plate (no unbacked text over world) | PASS | `toast_caption.png` + `toast_caption.log` `TOAST shown=true` / `CAPT shown=true`; contrast `--pairs` toast 11.33:1, caption 12.22:1 worst-case |
| 11 | Settings panel fits + scrolls on the shortest tablet leg | PASS | `m8_aspect_1280_720.png` (sheet at the shortest leg) + gate row [14] on the device: `SPOTB` re-reported 89 row positions after a finger drag and all five clipped rows applied by touch (`set cam_sens`, `set invert_y`, `set run_mode`, `set captions`, `set markers`) in `gate-verify_adhoc.log`; a drag now scrolls the sheet instead of the view rig (`ui_layer.gd` `_input`), and only reachable rows are reported (`_spot_hittable`) |
| 12 | Save-honest settings writes (each tap persists immediately) | PASS (M7, re-verified by gate [14]) | `verify_adhoc.sh` [14] apply/persist md5 rows in the M8 batch gate log |

## Not claimed
- Screen-reader narration: out of scope for the 1.0 roadmap (no VoiceOver/TalkBack integration;
  the game is visual with text captions for its audio cues).
- Per-keystroke focus indicators: menus move selection visibly (green selected pill in every
  settings frame above), which is the shipped keyboard focus story.