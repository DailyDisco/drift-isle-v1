# M10 acceptance: character and world shapes

Build under test: `release/1.0` at lane head `e384df6` (M10 code `5cdfcde` + board
harness fix `e384df6`), debug APK built and installed by the gate run of 2026-11-27
19:25-19:39 CST on `TABLET_SERIAL`. Every number below comes from a log or a frame in this
directory; nothing is carried over from an earlier milestone without a rerun.

## What changed in M10

1. **Character (ART-DIRECTION pillar: readable silhouette).** Warm peach/cream coat,
   orange scarf, teal trousers, brown boots, brimmed hat, simple face (dark eye pixels +
   brows) and a rim light, in `game/scripts/player.gd`. No giant anime eyes, no chibi
   proportions (anti-goals respected).
2. **Seven poses** (idle breathe, walk, run, jump, climb, glide, talk) as procedural
   animation on the existing pivot - no skeletal rig. `--pose <name>` pins the shipped
   camera rig (yaw/pitch/distance) and drives the SAME `_animate` path play uses; each
   capture logs a self-verifying `POSE armed=` line. Talk gesture wires to
   `on_talk_pressed`.
3. **Rocks beveled, three sizes**, and a hero-prop detail pass in `game/scenes/world.gd`:
   boat (bow, gunwales, thwart), mill (stone foot, gallery, door, lattice slats),
   lighthouse, dock, wreck. Trees keep the shipped layered canopy (already meets the
   three-species target) and MultiMesh.
4. **Harness fixes found by running the harness:** `board_shots.sh` predated M7's
   title-screen boot, so all eight baseline frames FAILED until `--skip-title` was added
   (`e384df6`); a fresh worktree also needs `godot --headless --import` once or
   `save_service.gd` fails to parse (missing class-name cache). `pose_shots.sh` now
   records each frame's `POSE armed=` boot line into `pose-armed.txt` beside the frames,
   so the proof survives the next `build/run.log` overwrite (rule: tracked evidence
   only).

## Acceptance, item by item

| Item | Result | Evidence |
|---|---|---|
| Before/after board with eight shots and frame paths | PASS, 8/8 both sides, all md5-distinct | `before/*.before.png` at `f12ffa8` (`before/capture-before.txt`), `after/*.after.png` at `e384df6` (`after/capture-after.txt`); paths table below |
| Readable character close-up with face and rim light | PASS | `closeup.png` (`POSE armed=idle closeup=1` recorded in `pose-armed.txt`, the per-frame boot lines); frame reviewed: hat brim, eye pixels, scarf stripe, coat, boots all read |
| All seven poses shown at gameplay distance | PASS | `pose_idle/walk/run/jump/climb/glide/talk.png` at `e384df6`, one viewpoint via `--pose`; `pose-capture.txt` |
| Fps floor met | PASS: median **61** >= 58 | `session-stats.txt` (n=455; p5 45, min 57), `session/engine.log` |
| Primitives <= 230k | PASS: median **154 050**, max 256 984 | same run |
| Draw calls reported | median **120**, p5 60, max 279, worst step 2.33x median | same run |
| VRAM | **219.9 MB** < 250 MB | same run |
| Gate exits 0 | PASS: **135 PASS / 0 FAIL**, `AD-HOC VERIFICATION PASSED` | `gate-verify_adhoc.log` |

Reported-not-gated deltas vs M0 (same device/route/harness): fps p5 47 -> 45, under-55
share 24.9% -> 46.6%, standing still <0.5 m/s under55 46% -> 69%. The floor gates
(median/prims/VRAM) pass; the dip profile is a pre-existing open item carried in M14
(same shape as the M8 row, 47.3%). Unmeasured hypothesis for the shape: unchanged
standing-camera cost, not M10 geometry - prims median moved only +0.3% vs M0.

## Board paths

| scene | before | after |
|---|---|---|
| harbour noon | `before/harbour-noon.before.png` | `after/harbour-noon.after.png` |
| harbour dusk | `before/harbour-dusk.before.png` | `after/harbour-dusk.after.png` |
| night | `before/night.before.png` | `after/night.after.png` |
| aerial day | `before/aerial-day.before.png` | `after/aerial-day.after.png` |
| moor | `before/moor.before.png` | `after/moor.after.png` |
| hollow | `before/hollow.before.png` | `after/hollow.after.png` |
| lake shore | `before/lake-shore.before.png` | `after/lake-shore.after.png` |
| peak | `before/peak.before.png` | `after/peak.after.png` |

Both sides are desktop captures (`run_desktop.sh` SNAPSHOT, 1280x720): they document the
look, they are not tablet evidence. Harness arguments are identical per scene
(`--fresh --lane boardlane`, same `--hour`, `--at` + `--face`); the harbour-noon pair
shows the real delta (before: white coat, grey trousers, plain rock cluster; after: warm
coat + scarf + hat, beveled rocks, detailed dock props).

## Device gate + save safety

`DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` -> **135 PASS / 0 FAIL, exit 0**
(`gate-verify_adhoc.log`), 19:25:08 -> 19:39:25, battery 42% before and after. The
build is `PASS build 80M` + `PASS install (user 0)`.

Save safety: 13 vaulted saves (`build/save-vault/pre-gate-index.txt`, full MD5s in the
log) all `PASS ... still intact 25 s after the restore`; the 15-min session then logged
`player save md5 unchanged (b651f589...)` (`session-run.log`). Two accidental parallel
gate launches earlier in the milestone were cancelled mid-run; every vaulted save was
manually re-pushed and md5-verified before the clean gate run, and the profile's litter
(`save_twtt.json`, `dev_args.txt`) was swept (roadmap section 2.1 procedure).

One honest note for the owner: the pre-gate player save `b651f589...` differs from the
M8-close tracked copy `b8383871...`. The M8 evidence already recorded a post-gate
rewrite ("Android can foreground the app after a run and autosave"); the surviving
content is day 165 with 0 finds, and it is byte-identical across every vault, `.bak` and
the device at the time of this run. No M10 step wrote the player lane (all M10 launches
used `--fresh --lane`); flagging, not explaining it away.

## Owner review

The board itself is an owner judgment item (roadmap: "Owner judges the board (not a
gate)"). Frames are in this directory awaiting that pass.