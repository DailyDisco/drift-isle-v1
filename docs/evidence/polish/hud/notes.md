# Phase 4 item 2 — HUD round icon buttons + integrated stamina (25 Nov)

Shipped look: four soft circles (measured 120 base px, authored min 104 — the button's icon
internals widen it) with drawn icons (journal page-with-lines, treasure-map X, gear, double
chevron), stamina as a ring hugging the jump button rim (same calm-while-full / amber-to-hot
semantics as the old band), clock/counter and hint moved onto dark pills, TALK as the same
circle factory. `--hudclassic` restores everything (arm in scripts/prim_ab.sh, `AB hudclassic=`
self-verifies in the boot log).

## Contrast (WCAG ratio from pixel pairs sampled from live tablet frames, -colors histogram)

| text | frame | foreground | background | ratio |
| --- | --- | --- | --- | --- |
| clock white | day 12.0 | #DFDECE | pill #464946 | 6.7:1 |
| counter gold | day 12.0 | #DED0AB | pill #464946 | 6.0:1 |
| clock white | night 21.8 | #F5EDCA | night sky-band #152F62 | 11.1:1 |
| hint white | day (t+12 s, before the 18 s hide) | #DFE0E0 | pill #263437 | 9.7:1 |
| hint white | night 21.8 (t+12 s) | #DFE0E0 | pill #263437 | 9.7:1 |

All >= 4.5:1. The old white-on-world hint/clock measured below the floor, which is what the
pills are for.

## Touch targets (button = 120 base px, device density 340 = 2.125 px/dp)

| window | stretch | target px | dp | >= 48 dp |
| --- | --- | --- | --- | --- |
| native 2944x1840 | 2.300 (UPOINT) | 276 | 130 | yes |
| wm size 1280x720 | 1.000 (UPOINT) | 120 | 56 | yes |
| wm size 2400x1080 | 1.500 (UPOINT) | 180 | 85 | yes |

`wm size reset` confirmed back to `Physical size: 1840x2944`. All three frames visually clean
(no clipped/off-screen HUD, margins kept): day.jpg, w1280.jpg, w2400.jpg here.
Engine-reported centres moved with the layout and every tap in the gates reads UPOINT/TALKPOINT
from the log at runtime, so the moves are gate-safe: native jump centre 2755,1522 (was 2642,1575
pre-ringing).

## Pricing (docs/evidence/polish/hudab/ab/attribution.tsv, 90 s demo route, 25 Nov)

| config | fps med/min | draw med/max | prim med | vram med |
| --- | --- | --- | --- | --- |
| base (new HUD) | 60 / 59 | 189 / 195 | 159888 | 199.2 |
| hudclassic | 60 / 59 | 189 / 190 | 159918 | 205.4 |

Free on frame time; vram 6.2 MB lower on the new row (single 90 s demo path each — favourable,
not load-bearing).

## Traps this item caught (each is a live rule, not a story)

- The bundled font carries no dingbats/arrows (`get_string_size` vs a private-use codepoint:
  every candidate icon glyph came back at the notdef width) — icons are Image draws, 192 px
  supersampled to 64 with LANCZOS for soft edges. `Image` in this build only has
  `fill_rect`/`set_pixel` (no draw_circle/line/polygon — probed via ClassDB).
- Icon legibility is empirical: a cross read as a crosshair, a ring+slash as a prohibition
  sign, two bars as pause. The shipped set survived a blind-name pass.
- The ring must derive centre/radius from the parent button's ACTUAL size (it is 120 px wide,
  not the authored 104) — hard-coding left the arc visibly detached from the rim.
- `run_desktop.sh` SNAPSHOT only purged one of the two shot.png locations; a failed capture
  silently re-shipped the previous run's pixels until the purge covered the SHOTSAVED path
  (fixed in this commit, `scripts/run_desktop.sh`).
- `EXTRA=...` overrides the default `--shot` — always include `--shot` in EXTRA.
- The hint auto-hides after 18 s; hint-contrast captures must happen at t < 18 s.

## Save discipline

Lane `gatecheck`, `--fresh` every launch. Player save md5 unchanged across the whole item:
`c942334e66d086005ce74716b026eee6` (pre-first-run, mid, and final reads). Battery 54 -> 53%.
dev_args removed, game stopped at end of item.