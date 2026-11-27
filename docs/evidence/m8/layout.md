# M8 layout and clipping evidence

Method: `scripts/edge_scan.py` (added this milestone). For every frame it examines the
outermost 10 px of each edge; ink = pixels > 90 channel-steps from that strip's modal
colour. An edge is world-backed when the colour one row INSIDE the strip is sky, sea, sand
or grass (the world may touch the rim: it always has). On UI-backed edges, only ink pixels
that are UI-coloured ON the rim row itself fail (paper 238,226,193; panel border 147,120,84;
or the strip backdrop) - a night blob can cross the rim in sky pixels beside a panel that
kept its margin, which is not a clip. Verdict CLIP -> exit 1. Self-tested by
`scripts/tools_selftest.py` T24 (world rim passes), T25 (paper panel on the rim fails),
T26 (dusk sky 255,220,174 is world, paper is UI).

## Desktop base-space set (1280x720, `--fullres`, `m8_capture.sh` lanes)

All 24 frames of the final build pass; representative rows of the run
(`python3 scripts/edge_scan.py build/m8cap/*.png`, EXIT=0):

| Frame | Surface proven | Note |
|---|---|---|
| journal / journal_night / journal_es / journal_large / journal_es_large | parchment panel, both day and night worlds | all four edges clean |
| atlas / atlas_night / atlas_es / atlas_es_large | parchment + map texture | clean after the viewport-fit shrink (below) |
| dialog / dialog_night | dialogue panel over day/night world | rim ink only where world art is the backdrop |
| settings / settings_es / settings_large / settings_es_large | scrollable settings, ES, text 1.18 | clean, scroll container fits 720 |
| pause / pause_es / pause_es_large, title_*, credits_* | M7 panels, ES, text 1.18 | clean |
| hud_day / hud_night / motion / caption / toast_caption / run_toggle | HUD over world | rim ink all world-backed (sea, sand, dusk props) |

`toast_caption`'s bottom blob (5396 px) is the dusk prop slate at the rim: world art, not UI.

## Atlas viewport fit (the one layout fix this milestone)

Measured cause: the atlas sheet is map + 366 px of chrome (header, rule, readback line,
travel line, two-line wrapped legend, CLOSE, six 14 px separations, 22 px margins, border),
so the authored 560 map made it ~926 tall - clipped on EVERY surface, the tablet's 800-high
expanded base included (old shipped `docs/tablet-atlas.png` shows the legend pressed to the
rim). Fix in `ui_layer.gd` `_build_fullmap`: `MAP_BASE = clampf(vh - 398, 240, 560)` where
`vh` is the expanded viewport height, plus a measure-and-refit pass that subtracts any
residual overflow (large-text wrap) from the map after the sheet is built. The pass needed
a fix the ES-large capture caught: autowrap labels report ONE line of minimum height until
a layout pass gives them width, and the atlas is built hidden, so the first refit silently
no-oped and `atlas_es_large.png` showed 739 paper px on the rim row (a real CLIP); pinning
the wrapped labels' `custom_minimum_size.x` to the panel content width (650) makes the
VBox minimum honest at build time. The map area still zooms and pans; parchment, contours
and the player marker are untouched (work item 2).

Proof on the final build (desktop base 720): `ATLAS fit base_height=720 map=322` plus an
`ATLAS refit -N map=...` line where the wrapped ES text overflows
(`build/m8cap/logs/atlas*.log`), panel margins >= 15 px all round, `edge_scan` clean on
all five atlas frames including ES, ES-at-1.18 and shapes; footer legend contrast
re-measured after the shift (`panel-contrast.csv`). The 576-base proxies
(`--resolution 1200x540` -> visible 1600x720; `1280x576`) show the settings sheet clean;
atlas on the phone proxy is proven on-device.

## Three aspects

Desktop proxies prove the base-space math (`canvas_items` + `expand`: scale =
min(win/1280, win/720), so every surface taller than 16:9 shows MORE base height, never
less: tablet native 1280x800, 16:9 1280x720, 20:9 phone 1600x720, 21x9 1600x720). The real
three-aspect capture is the tablet `wm size` batch (2944x1840, 1280x720, 2400x1080,
restored after each): frames `docs/evidence/m8/m8_aspect_*.png` (settings leg) and
`m8_aspect_atlas_*.png` (atlas leg) come from the guarded device batch on the M8 build,
`wm size` was restored to 1840x2944 after every leg, and `scripts/edge_scan.py` reports all
six clean (the only blobs are world-backed pixels at the phone's right edge, 488 and 422 px).

## ES + maximum text scale (work item 2)

Captured at text 1.18 (LARGE) in EN and ES for every panel surface: journal, settings,
pause, title, credits, and the atlas (`atlas_es_large`, marker `DEBUG textscale=1.18` +
`active=es`). No clipping (table above); ES panel contrast in `panel-contrast.csv`
(`m8_journal_es.png`, `m8_atlas_es.png` rows all >= 4.5:1). `SPOT` row coordinates in
`build/m8cap/logs/settings_es_large.log` (29 rows incl. scroll tail) prove every settings
row renders inside the panel at ES + 1.18.