# Drift Isle look-pass checklist (tablet-verifiable)

Every row must be ticked before Phase 2 may be called done. Rows come from `docs/ART-DIRECTION.md`
(one per rule, including the anti-goals and the technical constraints) plus the extra checks
`docs/POLISH-BRIEF.md` adds. Nothing here is ticked by reading code: each one names the tablet
evidence that closes it, under `docs/evidence/polish/`.

Verification vocabulary used below:

- `frame <name>` - `adb exec-out screencap` on the TB373FU, judged by eye against the style board.
- `check_frame <mode>` - `scripts/check_frame.sh <day|night|moon> <png>`, which prints the measured
  ramp, star count, clip fraction and fails non-zero.
- `log <token>` - an engine line in `logcat -s godot:V` (`PERF`, `STARS`, `REGION`, `ATLAS footer`,
  `JOURNAL`, `MOOR landmarks`, `HOLLOW landmarks`).
- `compare` - `magick compare -metric AE` between two frames, the existing way this repo proves a
  panel or a region actually changed.
- `vision` - a zoomed crop read back with the vision tool, for detail a metric cannot express.

| # | Rule | Source | Verified on the tablet by | Status |
|---|---|---|---|---|
| 1 | Warm cream / peach / sage / sky blue / deep teal / soft coral palette; warm highlights, cool shadows; no grey, no washed-out fog | ART-DIRECTION pillar 1 | `frame` day + dusk + night against the board; `check_frame day` clip and ramp | open |
| 2 | One warm sun, cool sky fill, rim light on character and foliage, soft shadows, atmospheric perspective | ART-DIRECTION pillar 2 | `frame` dusk with the character side-lit; `vision` on a foliage rim crop | partial - the rim light landed with Phase 2 row 1 (`frame p2before` vs `frame p2rim`, `vision` on a 200% shoreline crop, `log PERF` with `--norim` in `polish/rim1/ab/attribution.tsv`); the dusk side-lit character frame and the never-casting rocks are still open |
| 3 | ~~Use WorldEnvironment glow~~ | ART-DIRECTION pillar 2 | **Superseded by measurement**: glow costs 27 fps on this GPU (60 -> 33), so `POLISH-BRIEF.md` rules it out. Verified by `log PERF` with glow toggled on the same route | closed by supersession |
| 4 | Rounded, chunky, layered silhouettes; no hero cones or boxes; foliage in clusters with varied height and colour | ART-DIRECTION pillar 3 | `frame` harbour + `vision` on a tree cluster crop; `log MOOR landmarks` / `HOLLOW landmarks` still building | open |
| 5 | Materials not flat single-colour: vertex gradients, subtle noise, roughness variation, wrap/rim storybook shading | ART-DIRECTION pillar 4 | `vision` on a rock and a trunk crop, day and dusk | open |
| 6 | Sky: soft layered cloud puffs with alpha falloff | ART-DIRECTION pillar 5 | `frame` day; no hard-edged blobs at 100% zoom. Vision read of `p2row2keep/first-day.jpg`: no cloud puffs visible at the noon spawn framing at all, the sky reads as a smooth gradient, so nothing to judge on edge softness yet - the defect is coverage/framing, not hard blobs | open |
| 7 | Horizon glow at dawn and dusk | ART-DIRECTION pillar 5 | `frame` pinned dawn and pinned dusk, same camera. Profiled: at pinned dusk the brightest band sits at frame y5-10 (77.2 falling to 52-60 below) because the capture poses pitch down and the horizon lands near the top of the frame, so the glow is present but its position is pose-relative. (The old `check_frame day` fixed box inherited that problem and mislabelled it; since 2026-11-24 the day mode rides the detected horizon instead, so this row's evidence is frames only.) | open |
| 8 | Readable night ramp, moon, stars; no hard white blobs | ART-DIRECTION pillar 5 | `verify_adhoc.sh` step 11 on device (clock pinned 24.00, camera pinned at the moon): `STARS inview=584 of 2200`, `check_frame night` stars=521 ramp=1.13, `check_frame moon` moon_area=725334, all OK, script EXIT 0 | verified (device gate) |
| 9 | Water: depth gradient, shoreline foam, wet sand, glints, no visible near/far seam; far sea blends into horizon fog | ART-DIRECTION pillar 6 | `frame` shoreline close-up and a sea-level look; `vision` on the seam band | open |
| 10 | Character: readable silhouette, friendly face, hair or hat, scarf or cloak, warm outfit, rim light | ART-DIRECTION pillar 7 | `frame` character close-up, day and dusk | open |
| 11 | UI: parchment map with ink lines, terrain, discovery icons, player marker; smaller soft buttons; stamina integrated; journal on paper | ART-DIRECTION pillar 8 | `frame` journal + atlas open; `compare` against the pre-pass frames | open |
| 12 | Camera: slightly lower FOV, gentle vignette and depth haze, framing that shows character and landscape | ART-DIRECTION pillar 9 | `frame` default gameplay framing; `vision` for the vignette | partial (owner accepted as partially met 2026-11-24): haze measured free (`haze1/ab`, `p2nofog/`); FOV 56 passes the rebuilt day gate cleanly (`daygate/regression-pair.txt`: dome_ramp 1.04/1.11, clip 0.0099/0.0096) but a same-APK session pair missed the under-55 cap on both sides (20.8% at FOV 56 vs 21.5% at FOV 62, `daygate-base/` vs `daygate-fov/`), so 62 stands and the question is closed; it also flattens the dome gradient (y5-y25 spread 4.8 vs 10.8 at spawn); vignette measured out at 12-33 pts under-55 (`p2row2novigsession`) |
| 13 | No black outlines or hard cel bands | ART-DIRECTION anti-goal | `vision` on any silhouette edge at 100% | open |
| 14 | No giant anime eyes or full chibi | ART-DIRECTION anti-goal | `frame` character close-up | open |
| 15 | No neon, grimdark, photoreal or high-contrast epic lighting | ART-DIRECTION anti-goal | `check_frame day` clip fraction + `frame` all three hours | open |
| 16 | No new gameplay, NPCs, regions, settings or Play work in this pass | ART-DIRECTION anti-goal + POLISH-BRIEF | `git diff --stat` for the phase touches no content tables; `verify_adhoc.sh` check [13]/[14]/[15]/[16] still pass | open |
| 17 | Mobile renderer, 55+ fps at the harbour, `verify_adhoc.sh` exits 0 | ART-DIRECTION constraint | gate run output + `log PERF` at the harbour | open |
| 18 | Keep MultiMesh for foliage; prefer vertex colours and small textures over per-pixel work | ART-DIRECTION constraint | code review of the phase diff + `log PERF` primitive count does not regress | open |
| 19 | No paid assets or external packs | ART-DIRECTION constraint | phase diff adds no binary art except generated style-board images | open |
| 20 | Save format and gameplay unchanged | ART-DIRECTION constraint | player save md5 identical at every boundary (`build/save-vault/polish-pre.json`) | open |
| 21 | **The day frame must not be a white sheet** | POLISH-BRIEF extra | `check_frame day` `clip` over the sky region (<= 0.15) plus `frame` day | verified (device gate): shipped day frames measure clip 0.0265 (spawn) and 0.0067 (dock); the rebuilt gate still fails the pre-756cc41 white frames at 0.838/0.840/0.423/0.480 - `daygate/regression-pair.txt` |
| 22 | Noon must have a bright warm horizon *and* visible land and water at the same time | POLISH-BRIEF extra | one pinned-noon frame where the horizon line, a land mass and the sea are all distinguishable; `vision` on the horizon band | open |
| 23 | One bright beacon per scene, everywhere, day and night | POLISH-BRIEF extra | `frame` day and night per region, name the beacon in the note | open |
| 24 | Ground readable against sky and sea | POLISH-BRIEF extra | `check_frame day` `sky_high`/`sky_low`/`surface` (renamed 2026-11-24: the old `zenith`/`horizon` names described bands that landed on sea and land); `surf_over_sky` reported, not gated; `frame` silhouette test | open |
| 25 | No muddy grey, no washed white | POLISH-BRIEF extra | `check_frame day` `clip` (sky region only, since 2026-11-24) + `vision` on the ground band for grey cast | open |
| 26 | Fog reads as air, not blur | POLISH-BRIEF extra | `frame` with distance haze: forms stay legible, hue is not neutral grey | open |
| 27 | Sun, moon, moonrise and moonset on a believable arc | POLISH-BRIEF extra | `frame` pinned moonrise and moonset, `check_frame moon` at night | open |
| 28 | Aurora on cold nights | POLISH-BRIEF extra | `check_frame night` aurora share on a pinned cold night + `frame` | open |
| 29 | At least one handcrafted, non-procedural landmark per region that is worth walking toward | POLISH-BRIEF extra | one `frame` per region naming the landmark; `log` landmark lines still present | open |
| 30 | Nothing added that the budget cannot carry (about 100 draw calls, about 230k primitives) | POLISH-BRIEF budget | `log PERF` medians from the 15-minute session, before and after the phase | open |

## Rules dropped, and why

None of the 30 rows above was dropped. One ART-DIRECTION rule is closed without being implemented:
row 3, WorldEnvironment glow. `ART-DIRECTION.md` pillar 2 still asks for it; `POLISH-BRIEF.md`
measures it at 27 fps lost on this GPU and forbids it. The conflict is recorded rather than
silently resolved, and the art direction file has not been edited to match, because that file is a
target, not a log.