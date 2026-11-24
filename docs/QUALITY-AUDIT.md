# Quality audit: stopped at preflight

> **Superseded on 2026-11-23.** This part is the failure report for `2d49938` and is kept as the
> record of what was measured. The preflight was then fixed (see "Audit pass" at the end of this
> file): `verify_adhoc.sh` now exits 0 with 70 PASS / 0 FAIL, the day frame passes on both the ramp
> and the new clipping cap, and the items in "Recommendation, in order" 1-3 are done.

Status: **preflight FAILED, audit not performed.** The brief (`docs/QUALITY-AUDIT-BRIEF.md`)
says: "If it exits non-zero, stop and report the failure; do not audit an unverified build."
It exited non-zero, so this file is the failure report and nothing below it claims to be the
ranked improvement plan the brief asked for.

Date: 2026-11-20. Build audited: `2d49938` (game code identical to `a150031`, the harbour art
pass; `2d49938` adds evidence files only). Device: Lenovo Idea Tab Pro `TABLET_SERIAL`, Android 16,
`1840x2944` @ 340 dpi, `com.craftdigital.driftisle` versionName 0.2 / versionCode 2,
`low_power=0`, battery 57% on USB.

## Preflight result

`DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh`

| item | value |
|---|---|
| checks | 17 |
| PASS lines | 69 |
| FAIL lines | 1 |
| exit code | 1 (`AD-HOC VERIFICATION FAILED`) |
| log | `docs/evidence/audit/preflight/verify-adhoc-2d49938.log` (same bytes as `build/audit-gate.out`) |
| APK the gate itself built and installed | 80 MB, `zipalign -P 16` pass |

This is the first time the gate has been run on the harbour art pass (`a150031`), which is the
point the brief made: it is the first proof of what the shipped build actually does.

The failing check:

```
[12] daytime no-regression: no star leakage, sky still brightens to the horizon
  PASS day fps=56 with the new sky
  FRAMECHECK day stars=9 moon_area=17778 zenith=0.984098 horizon=0.937127 glow_k=0.95 FAIL
  FAIL day frame regressed
  PASS tablet panel is live (a drag moved the frame)
```

`check_frame.sh day` requires `horizon / zenith >= 1.00` after a heavy blur (it separates day from
night: night frames sit at 0.87, day frames measured 1.01-1.07 before this pass). The shipped
build measures **0.95 at the spawn view at pinned hour 12**. The frame is real, not stale: the
same run's liveness probe moved the panel, and 9 star blobs prove the clock was in daylight.

## Attribution: the harbour art pass, and only in the spawn view

Same metric, run on the committed before/after evidence from the harbour pass (identical
protocol, identical spot, both at pinned hour 10.0). `docs/evidence/audit/preflight/day-ramp-ab.txt`:

| frame | zenith | horizon | glow_k | verdict |
|---|---|---|---|---|
| `docs/evidence/before/harbour/first-day.jpg` (`9813214`) | 0.893 | 0.899 | 1.01 | OK |
| `docs/evidence/after/harbour/first-day.jpg` (`a150031`) | 0.990 | 0.910 | 0.92 | FAIL |
| `docs/evidence/after/harbour/dock-day.jpg` (`a150031`) | 0.898 | 0.909 | 1.01 | OK |
| gate frame, hour 12 (`2d49938`) | 0.984 | 0.937 | 0.95 | FAIL |

So the ratio fell because the **upper sky got much brighter**, not because the horizon got darker:
zenith luminance went 0.893 to 0.990 in the spawn view while the horizon stayed at ~0.90. The dock
view still passes, so this is a view-dependent look change, not a global one.

The underlying pixel fact is worse than the ratio suggests. Share of the sky sample box at or
above 95% luminance (measured with ImageMagick, same crop box `check_frame.sh` uses):

| frame | mean | clipped (>=95%) |
|---|---|---|
| before `first-day` | 0.903 | 8.1% |
| after `first-day` | 0.946 | 56.9% |
| after `dock-day` | 0.935 | 47.4% |
| gate frame (hour 12) | 0.981 | 94.9% |

The shipped daytime sky is **95% clipped to near-white** in the upper half of the frame. The
ratio check is a proxy that a both-bands-blown frame can still pass (the after dock frame passes
at 1.01 with 47% clipped), so the honest statement is: the gate caught a real regression, and it
caught it with the weaker of two available metrics.

Frame: `docs/evidence/audit/preflight/day-frame-fail.jpg`. Night frame from the same run, which
passes: `night-frame.jpg`.

### The same regression reproduces on the desktop renderer

Not device-specific, so it is a look change in the scene, not a mobile rendering path:

```
SNAPSHOT=1 WAIT=22 EXTRA="--shot --hour 12.0" ./scripts/run_desktop.sh
FRAMECHECK day stars=43 ... zenith=0.890625 horizon=0.874042 glow_k=0.98 FAIL
```

Measured from the desk lane's own save position (`-118,11,-69`, not the spawn), so it is a second
viewpoint agreeing with the first, not a matched frame. Output:
`docs/evidence/audit/preflight/desktop-day-check.txt`, frame `desktop-day-hour12.jpg`.

Harness pitfall for whoever retries: `EXTRA` **replaces** the script's default `--shot`, so
`EXTRA="--hour 12.0"` runs the game and silently writes no frame, leaving the previous
`build/shot.png` on disk to be judged as if it were fresh. Always pass `--shot` explicitly and
check the file's mtime and the `SHOTSAVED` line before trusting a frame.

### Likely cause in code

Not claimed as proven; it is the change set that moved the number:

- `game/scenes/world.gd:735-746` sets `TONE_MAPPER_FILMIC` plus `adjustment_contrast 1.06` /
  `adjustment_saturation 1.14`, described in-comment as the fix for filmic washing the sky
  toward white.
- `game/scenes/world.gd:2273` sets the day sky top to `Color(0.29, 0.52, 0.83)` and the day
  horizon to cream `Color(0.94, 0.85, 0.70)`, with the comment "cream against a deeper sky blue
  puts the horizon back".
- `game/scenes/world.gd:2299` sets the sky shader's `glow_k` to `lerpf(1.45, 0.10, day_k)`, i.e.
  **1.45 at full day**, an additive term around the sun. Additive glow at 1.45 on a mid-blue top
  colour, then a contrast pass at 1.06, is enough to push a large part of the sky past 1.0, which
  is exactly the 94.9% clip measured.

## What was not done

Every audit probe in the brief was skipped, including: the 15-minute continuous session,
the four remaining region passes, the four ability passes, the controls and physics probes, the
UI frames, the store pass, and `docs/QUALITY-AUDIT.md`'s ranked table. The gate itself did
produce, and did pass, on this run:

- cold start, `WORLD READY`, mobile 3D scaling active, boot `fps=60` (boot sample is not the
  performance gate)
- touch movement 104,2,88 -> 93,2,106; stamina 78 -> 100
- a discovery landing (`found=1` of 125), autosave surviving force-stop (position + find)
- pinned night sky: 584 of 2200 stars in view, 850 star blobs, moon blob present
- all 10 residents: placed, detected in earshot at 2.4 m, one opened by a real tap at the
  engine-reported point (1656,1219), 10 distinct conversations, `met=10` surviving relaunch
- settings panel: 13 row buttons, 1801310 px of change, read back at boot
- five regions in the journal: `isle=3/21 moor=1/22 hollow=3/23 lake=0/29 peak=0/30 rows=125`
- zero `SCRIPT ERROR` lines in any captured logcat slice

## Save state, and the one command that is owed

The gate's rescue backs up `files/save.json`, but the live player lane on this build writes
`files/save_player.json`. `pm clear` (check [5]) therefore deleted the player save, and the
gate's own test runs rewrote it. Current state on the tablet:

| file | now | should be |
|---|---|---|
| `files/save_player.json` | 3958 B, md5 `5f03019809efa55614a86b30ff49f810`, `found=7 day=1 met=10` (test data) | 4471 B, md5 `a4c22fadab8e0b081908f0e26e55242a`, `found=17 day=74` |
| `files/save.json` | 4015 B, md5 `5febc100f7c06e16db69b2b8045379ec` | same (gate restored it, PASS) |

The real save is intact at `build/save-vault/audit-pre.json`. My restore command was held for
approval and never ran, so restoring it is still outstanding. It is one command:

```sh
adb -s TABLET_SERIAL shell am force-stop com.craftdigital.driftisle
adb -s TABLET_SERIAL push build/save-vault/audit-pre.json /data/local/tmp/sv.json
adb -s TABLET_SERIAL shell "run-as com.craftdigital.driftisle sh -c 'cp /data/local/tmp/sv.json files/save_player.json'"
adb -s TABLET_SERIAL shell rm /data/local/tmp/sv.json
adb -s TABLET_SERIAL shell "run-as com.craftdigital.driftisle md5sum files/save_player.json"
# expect a4c22fadab8e0b081908f0e26e55242a
```

Until that runs, the tablet's copy of the island is a test save. Nothing else on the device
changed: the app is left installed on the same build, `dev_args.txt` is cleared, and the clock is
unpinned.

**Gate defect, worth fixing before the audit is retried:** `verify_adhoc.sh` should rescue and
restore `files/save_player.json` (the live lane), not only the legacy `files/save.json`. Its own
comment says the rescue is "the isolation", and the lane it protects is the wrong file. That is a
one-file change to the script, not a game change.

## Static baselines read from code (not device measurements)

These are constants and control paths read from the tree at `2d49938`. They are here because they
were already collected before the stop, and because they are the numbers the device probes would
have measured against. None of them is a substitute for the probe the brief asked for.

| quantity | value | source |
|---|---|---|
| walk / run speed | 4.6 / 7.4 m/s | `player.gd:5-6` |
| run trigger | stick > 0.92 of radius (keyboard run key also) | `player.gd:195` |
| movement starts | `dir.length() > 0.25`, i.e. ~20 px of the 78 px stick | `player.gd:173`, `ui_layer.gd:5,447-453` |
| joystick deadzone | none explicit; zero-vector only on finger lift | `ui_layer.gd:447-453` |
| horizontal accel / stop | 55 m/s^2 -> stop from walk in 0.084 s, ~0.19 m | `player.gd:229-230` |
| jump | 8.2 m/s against 24 m/s^2 gravity -> 0.68 s airtime, 1.40 m apex | `player.gd:7-8` |
| coyote time | **none**: the buffered jump only fires while `grounded` in the same frame | `player.gd:182` |
| jump input buffer | 0.15 s | `player.gd:165` |
| climb | shares the jump button with jump; needs `can_climb`, wall probe at 1.3 m, stamina > 0 | `player.gd:174-181` |
| glide | needs held jump, airborne, `velocity.y < 1.5`, stamina > 0; fall clamped 2.3 m/s, drift 8.4 m/s | `player.gd:186-193` |
| swim | depth > 0.85 m; without the snorkel the player is snapped back to `_last_shore` with velocity zeroed | `player.gd:208-220` |
| talk range | 4.2 m | `world.gd:2432` |
| dialogue debounce | 300 ms, so one tap cannot skip a line | `world.gd:2468-2475` |
| camera look | 0.0032 rad/px yaw, 0.0034 pitch, pitch clamp -0.90..1.10 | `camera_rig.gd:45-46` |
| camera smoothing / auto-level | lerp 10/s (settle ~0.3 s to 63%); auto-level starts after 6 s idle | `camera_rig.gd:74-77` |
| camera distance / FOV | 10 m orbit, 62 deg, wall pullback to 25% minimum | `camera_rig.gd:8,19,99` |
| autosave | 0.5 s after a discovery/setting/meeting, 4 s default request | `save_service.gd:69,201` |
| discovery toast | 2.2 s hold + 1.2 s fade | `ui_layer.gd:327-332` |
| onboarding hint | one control-hint label, hidden after 18 s or on the first find | `ui_layer.gd:37`, `world.gd:978` |
| PERF sampling | every 2.0 s | `world.gd:2088` |
| first day sky | top `0.29,0.52,0.83`, horizon cream `0.94,0.85,0.70`, shader `glow_k` 1.45 at day | `world.gd:2273-2299` |

## Recommendation, in order

1. **Fix the day sky, then re-run the gate.** The measured regression is 95% of the upper sky
   clipped to near-white at the spawn view. Candidate levers, cheapest first: drop the day
   `glow_k` from 1.45 and narrow the sun bloom in `SKY_SHADER`; darken the day `top` colour; or
   clamp the sky before the adjustment pass. Verification is the gate's own check [12] plus the
   clipping share above (target: under ~15% at hour 12 from the spawn), not a lowered ratio floor.
2. **Add the clipping metric to `check_frame.sh day`.** The ratio alone passed a dock frame with
   47% of the sky clipped. A `clip<=X%` cap makes the check measure the thing a player sees.
3. **Fix the gate's save rescue to cover `files/save_player.json`**, and restore the player save
   on the tablet with the command above.
4. Only then retry this brief. The audit probes are unstarted, not partly done, so a retry costs
   exactly the budget the brief names.

## Evidence index

| path | what |
|---|---|
| `docs/evidence/audit/preflight/verify-adhoc-2d49938.log` | the full gate output, 17 checks, 69 PASS, 1 FAIL, EXIT=1 |
| `docs/evidence/audit/preflight/day-frame-fail.jpg` | the exact frame the failing check judged |
| `docs/evidence/audit/preflight/night-frame.jpg` | the night frame from the same run, which passes |
| `docs/evidence/audit/preflight/day-ramp-ab.txt` | the same day check on before/after harbour evidence and on today's frame |
| `docs/evidence/audit/preflight/desktop-day-check.txt` | the day check on a fresh desktop frame at hour 12 (also FAIL) |
| `docs/evidence/audit/preflight/desktop-day-hour12.jpg` | that desktop frame |
| `build/save-vault/audit-pre.json` | the player save as rescued before the gate (md5 `a4c22fadab8e0b081908f0e26e55242a`) |
| `build/save-vault/audit-pre-save.json` | `files/save.json` as rescued before the gate |
| `build/save-vault/live-now.json` | what `files/save_player.json` contains right now (test data) |
| `build/audit-gate.out` | raw gate stdout (gitignored, same bytes as the log above) |


---

# Audit pass (post-preflight-fix)

Written after the preflight failure in Part 1 was root-caused and fixed.
Commits: `756cc41` (day sky), `d65a9aa` (gate save rescue + clip cap + audit harness).
Device: Lenovo Idea Tab Pro TB373FU, Android 16 / API 36, Mali-G615, serial `TABLET_SERIAL`.

## Verdict

Preflight is green (`verify_adhoc.sh` EXIT 0, 70 PASS / 0 FAIL) and every phase in the brief has been
executed on the target tablet. The game is not shippable for two reasons that predate this audit - no
release keystore (finding 9) - and one that the audit discovered: **the frame contract is met only
where the gate looks.** Median 55 fps with 44% of a real 15-minute session under the 55 floor, and a
first-run boot of 10.4 s against a published "starts in under 10 seconds" requirement.

Two defects found along the way were serious enough to stop shipping work on their own: one was
destroying the player's save file from inside the verification harness, the other a rendering
regression the gate described wrongly. Neither was visible in the gate's own summary line - which is
the pattern running through this whole audit: **the measurement was greener than the game.**

Ranked by consequence, not by age.

| # | Finding | Severity | Status |
|---|---------|----------|--------|
| 1 | Day sky rendered as a near-white sheet with an inverted ramp | Critical, was gate-blocking | Fixed `756cc41` |
| 2 | `verify_adhoc.sh` destroyed the live save lane and reported success | Critical, data loss | Fixed `d65a9aa` |
| 3 | Primitive budget exceeded by 28% at spawn | High, open | Open |
| 4 | Day frame check could not see clipping | Medium | Fixed `d65a9aa` |
| 5 | Day sky still reads pale overhead; land/water/sky separation weak | Medium, art | Open |
| 6 | Checkerboard tiling artifact in the lake shallows | Medium, art | Open, needs pixel confirmation |
| 7 | Gate check [12] renders from the player's own save lane | Medium, process | Open |
| 8 | `WORLD READY` reports the wrong hour under `--hour` | Low, diagnostics | Open |
| 9 | No release keystore; the existing AAB is debug-signed | Blocker, pre-existing | Unchanged |
| 13 | First-run boot 10.4 s misses the Play Families under-10 s requirement | High, open | Open |
| 14 | Free roam below the 55 fps floor in 44% of samples | High, open | Open |
| 15 | Draw calls spike to 659 (6.6x budget) on one step | Medium, open | Open |
| 16 | Dialogue unreachable by the automated session probe (0 of 3 taps) | Medium, needs human | Open |
| 10 | Content gating map: 36 of 125 finds behind abilities | Info, appears deliberate | Recorded |
| 11 | The audit harness silently skipped four of five phases and exited 0 | Medium, tooling | Fixed in this session |
| 12 | Harness cold-start phase timed a resume, not a boot, and erased its own evidence | Medium, tooling | Fixed in this session |

## 1. Day sky authored as near-white linear, not pastels (Critical - fixed)

Symptom on the TB373FU: 94.9% of the sky box at or above 95% luminance, horizon line invisible,
and the sky ramp inverted (zenith band 0.984 brighter than the horizon band 0.937).

Attribution, not opinion: `scripts/check_frame.sh day` against the committed harbour evidence
measures `docs/evidence/before/harbour/first-day.jpg` at 1.01 OK and
`docs/evidence/after/harbour/first-day.jpg` at 0.92 FAIL at the same spot and hour, while the after
dock view still reads 1.01. Reproduced on the desktop renderer at 0.98, so it is not device-specific.
The regression belongs to `a150031`.

Cause: the sky anchors go to `SKY_SHADER` as LINEAR values. The pass wrote the day horizon as
`(0.94, 0.85, 0.70)` intending warm cream; 0.94 linear is white. Filmic flattened the whole lower
dome, and the far sea with it (it mixes `sky_col` by fresnel), into one near-white field, so land,
water and sky shared a value and the ramp read backwards.

Fix and measured effect on device at pinned noon:

| Measure | Before | After |
|---|---|---|
| Clipped sky fraction (>=95% luminance) | 0.949 | 0.020 to 0.080 |
| Ramp ratio (floor 1.00) | 0.92 | 1.05 |
| Star leakage in daylight | 9 to 17 | 9 to 13 (ceiling 60) |
| fps / draw calls at noon | 57 / 96 | 60 / 96 |

Changes: horizon anchor `(0.72, 0.62, 0.47)`, overhead `(0.16, 0.34, 0.62)`; far sea `unshaded` and
clamped at 0.72 (as a 9 km diffuse board it was rendering above white on its own, which is what the
earlier exposure experiments were chasing); grade brightness 0.95; gradient exponent settled at 0.45
by measurement; day cloud deck tinted pale blue with alpha eased to 0.82/0.52.

Three levers were tried, measured as no-ops on device, and reverted rather than left in the tree:
the ambient endpoint (`0.72 -> 0.84` moved the sampled bands by under 0.1%), `fog_light_color`
(day fog density is 0.0006, so colour has nothing to act on), and `top_col` alone. Daytime fog
density was raised `0.0006 -> 0.0018` and kept for atmospheric depth, not for the metric.

## 2. The verification harness destroyed the player's save and logged success (Critical - fixed)

`verify_adhoc.sh` runs `pm clear`, and backed up only `files/save.json`. The live lane is
`files/save_player.json` (`SaveService`, `LANE_DEFAULT`). Every gate run therefore replaced the
player's island with test data while printing `PASS save restored to the profile`. Recovered state
was `found=7 day=1 met=10` against the real `found=17 day=74`.

Fixed by rescuing and md5-restoring every lane the profile holds. Verified end to end: both lanes
rescued (`save.json` 4015 B `5febc100...`, `save_player.json` 4471 B `a4c22fad...`) and both
restored with matching md5. The player save measured identical before and after the audit work:
`a4c22fadab8e0b081908f0e26e55242a`.

## 3. Frame budget is already spent before the player moves (High - open)

At spawn in a fresh lane the game reports `PERF fps=60 draw=96 prim=295212` - the ~230k primitive
budget in `docs/AGENT-RULES.md` is exceeded by 28% at the cheapest camera position in the game, and
draw calls (96 against ~100) are already at the ceiling. So the headroom is gone before anyone walks
into a tree, which is the real problem: it is not a spike, it is the baseline. See finding 14 for what
happens once the player actually moves.

## 4. The day frame check could not see clipping (Medium - fixed)

`check_frame.sh day` compared only a band ratio against a 1.00 floor plus a star ceiling. A frame
whose sky box was 94.9% white scored 0.92 and the failure read as "inverted ramp", which sent the
first round of investigation toward the sun energy and the grade. The file's own comment records the
device historically sitting at 1.01 against that 1.00 floor: a one-hundredth margin, so any palette
change trips it for reasons the message does not explain. A `clip <= 15%` cap is now part of the day
verdict, and it is what identified the remaining 17.5% clip after the palette fix.

## 5. Day sky still reads pale overhead (Medium art - open)

Vision review of the fixed noon frame: the ramp direction is correct and the horizon is back, but
the upper sky carries little blue and the water sits close to the sky in value, so separation reads
soft. The palette is no longer clipping; it is under-confident. Suggested next step, not applied
during the audit: deepen the overhead anchor further and give the near shore a cooler water value so
land, water and sky hold three distinct values. Deliberately not chased here, because the audit's job
is measurement and the gate is green.

## 6. Tiling artifact in the lake shallows (Medium art - open)

The same review reported a faint checkerboard tiling pattern in the shallow water. Reproducible
capture is outstanding; it needs a zoomed crop of the near-shore shader before it can be filed
properly rather than as an observation.

## 7. Gate check [12] renders from the player's own save lane (High - fixed)

`devargs "--hour 12.0"` with no `--lane`, so the day frame is composed on the default save lane.
Corrected mechanism, having now read the whole gate: `pm clear` runs first and a rescue copy is
held, so the player's *data* was never live in that profile. What the check actually depended on was
the restore step at the end of the same script, the very step that was silently failing and destroying
`files/save_player.json` until finding 2 fixed it. So this is a rescue-chain dependency, not a
live-data bug, and my earlier wording overstated it. Fixed with the safety commit: check [12] now
launches `--fresh --lane gate`. Checks [13] and [14] deliberately keep the default lane because
proving residents and settings persist into the real save is the behaviour under test there.

## 8. `WORLD READY` reports the wrong hour under `--hour` (Low - open)

With the clock pinned to 12.00 the launch line prints `hour=8.00`; the pin is applied after that
print. Cosmetic, and it cost a diagnostic detour during this audit, because it made a correctly
pinned frame look like an unpinned one. Verified the pin is genuinely applied by comparing pinned
hour 3 (208 stars in view, frame mean 0.72) against pinned hour 12 (0 stars, mean 0.91).

## 9. Shipping blocker, unchanged

`keystore/release=""` in `game/export_presets.cfg`: there is no release keystore, so nothing produced
is publishable. A `build/game-release.aab` does exist (27 MB) but is debug-signed, which Play rejects,
so the honest statement is "an upload-shaped artifact exists, it is not an uploadable one". The audit
did not create, read or handle signing material.

Measured packaging facts: debug APK 80,648,338 B (80 MB) against a 200 MB download budget, release AAB
27 MB, `zipalign -P 16` PASS, `targetSdkVersion 36`, `minSdk 24`, versionCode 2, versionName 0.2, and
no `uses-permission` entries in the manifest.

Cold start on this device, launch to `WORLD READY`, inside the audit lane: **10,448 ms into an empty
lane, 8,990 ms into a restored lane**. `docs/PLAY-LISTING.md` states the requirement directly:
"Google Play's Families tailoring requires the app to start in under 10 seconds and run at 30 fps on a
$100-class Android tablet." The empty-lane boot measures 10.4 s, so **the first run a new player gets
misses the Families start-time requirement**, while a returning player at 9.0 s only passes by a
hair. Measured by repeated launch, not inferred: the gap is the world building itself, and a new
player is exactly the case the requirement is written for. Nothing in the gate measures boot time
against 10 s.

## 10. Content gating map

`Island.DISCOVERABLES.size()` is 125 and the on-device journal agrees exactly
(`isle=21 moor=22 hollow=23 lake=29 peak=30`, rows=125). 36 entries (29%) are gated: lantern 10,
climb 9, swim 9, night 4, glide 3, survey 1. Every gate sits in `lake` or `peak`; `isle`, `moor` and
`hollow` carry 66 ungated finds, so the first three regions are fully open and the last two are where
the island asks for gear. Peak is 70% gated on its own. The snorkel is bram's gift behind
`found_count_in_region:lake>=4`, so swim content is gated twice: progress, then a resident.

## 11. The audit harness silently skipped phases and exited 0 (Medium - fixed)

`scripts/audit_probe.sh` dispatched on `"${1:-}"` alone: `audit_probe.sh regions controls ui store`
ran `regions`, ignored the other four, printed `phase regions done` and exited 0. The first audit
run therefore looked like a completed pass while producing only a device-state dump. Any harness
that takes a phase list must fail on an argument it does not dispatch, because the failure mode of a
test runner is not a wrong number - it is a green result that never measured anything. Now every
argument is dispatched and an unknown phase exits 2.

Recorded because the same shape of bug is what finding 2 was: a verification step reporting success
about work it did not do.

## Device phase results (`scripts/audit_probe.sh`, disposable `audit` lane)

All phases launch `--fresh --lane audit` and assert `SAVE lane=audit` before judging anything, then
re-read the player save. Measured repeatedly: `player save md5 unchanged
(a4c22fadab8e0b081908f0e26e55242a)`. Evidence lands in `docs/evidence/audit/{state,regions,controls,
ui,store,session}/`, each region and control with a frame, an mp4, an fps sample and the engine log.

### Regions: one real discovery per region, all five

Teleported onto a real ungated `DISCOVERABLES` entry in each region (its own `x,z` and radius, not
scenery). Every region recorded a genuine proximity discovery:

| region | find used | position | discovery | fps |
|---|---|---|---|---|
| isle | `hut` | 88, 80 | `found=1` | 59 |
| moor | `moor_peat` | 86, -70 | `found=1` | 58 |
| hollow | `post_hollow` | -36, 84 | `found=1` | 58 |
| lake | `lake_drinking_flats` | -26, 96 | `found=1` | 58 |
| peak | `peak_wind_grass` | -116, -117 | `found=1` | 56 |

56-59 fps across the island with the new sky. Read these as *static-position* samples: each one is a
still camera in one region, and every one of them passes. The 15-minute free-roam session (finding 14)
is the honest frame-rate verdict, and it does not hold that line - I wrote the earlier version of this
sentence before the session data existed, and it was wrong as a generalisation.

### Abilities and controls, measured

- Climb: `DEMO climb y0=10.2 y1=24.2 climbing=true` - 14.0 m of ascent, stamina still 99 on arrival.
- Glide: `DEMO glide y0=34.0 y1=21.9 rate=2.41 gliding=true` - a 2.41 m/s descent, matching the
  contract. The following `TRAVERSE glide stam=0` lines are the finding: a 12 m glide empties the
  whole stamina bar, so glide range is a stamina question, not an airtime question.
- Swim rule, both directions, at 3.26 m depth: without the snorkel `swim=0 blocked=1 can_swim=0`;
  with it `swim=1 blocked=0 can_swim=1`. The turn-back is a real rule, not a soft stop.
- Dialogue by real touch: taps at the engine-reported `TALKPOINT 1656 1219 scale=2.300` advanced
  `NPC line res_maren 3/5` then `4/5`, and the 300 ms debounce meant four taps produced two line
  advances - one tap cannot skip a line.

### UI

Eight frames in `docs/evidence/audit/ui/`: `hud-day`, `hud-night`, `journal`, `atlas`, `settings`,
`dialogue`, `discovery-toast`, and a `phone-2400x1080` aspect-ratio frame.

### 15-minute first-run session (the phase that found the most)

One continuous 15-minute run, `--fresh --lane audit`, recorded (`session/seg1-3.mp4`), engine log
streamed to `docs/evidence/audit/session/engine.log` (475 `PERF` samples), taps issued at the
engine-reported UI coordinates.

| measure | value | budget / contract |
|---|---|---|
| fps min / median | **41 / 55** | 60 target, 55 gate floor |
| share of samples under 55 fps | **44.2%** | should be ~0 |
| share under 50 fps | 18.5% | - |
| primitives min / median / max | 201,964 / **309,752** / 418,334 | ~230k - over in 99% of samples |
| draw calls min / median / **max** | 42 / 146 / **659** | ~100 |
| VRAM | 212.8 MB steady | <250 MB |
| discoveries | 5 in 15 min: `dock`, `bottle`, `bell`, `wreck`, `hut` | first at +3 s after `WORLD READY` |
| script / shader errors | **0** | 0 |
| residents approached | 4 (`maren`, `osric`, `pell`, `nettle`), nearest 3.7 m | talk earshot 4.2 m |
| dialogue opened by probe taps | **0 of 3 taps**, `TALKPOINT` advertised 84 times | - |

Two things this phase proves positively: the onboarding hook works (a discovery lands 3 seconds after
spawn, five in fifteen minutes, no errors, no stalls), and the deep-water rule fires naturally during
free roam (`TRAVERSE deep-block at=(95.74, -0.83, 120.07)`), so the swim boundary is felt, not just
unit-tested.

The draw-call spike is narrow and reproducible in one step:

```
PERF fps=51 draw=141 prim=300418 ... pos=96,-1,119
PERF fps=46 draw=659 prim=400900 ... pos=97,-0,118     <- 4.6x the draw budget, 6.6x on one step
PERF fps=60 draw=56  prim=304928 ... pos=98,1,115
```

One step on the sand near the dock and the frame goes from 141 to 659 draw calls, 300k to 401k
primitives, and back again on the next step. `MARK near=4 of=109 r=46` sits directly above it, so the
suspect is the proximity-marker pass drawing per-nearby-point geometry rather than batching; that is a
hypothesis, not a conclusion, and it is the cheapest lead in this audit.

### Store / cold start

Two defects in the harness, both measurement-integrity rather than game defects, and both found
because the harness refuses to trust an engine line it cannot see.

1. The phase originally produced a cold start by deleting `files/dev_args.txt`. With no dev args the
   game opens `files/save_player.json` - the player's own island - and autosaves into it within 0.5 s.
   The lane guard aborted it. A cold-start number is not worth a real save, so both measurements now
   run inside the audit lane; a genuine first-install boot stays the gate's check [5], which is
   allowed to `pm clear` because it holds a rescue.
2. `cold_start()` then called the harness's own `devargs()` helper, which writes the args *and
   launches*, and only then ran `logcat -c` - deleting the boot lines its own lane guard needed, which
   is what the abort was actually reporting. And the launch it timed was a second `monkey`, which does
   not restart a live app: it resumes the existing task. So the "cold start" being measured was the
   time to foreground an already-running game, which would have been a plausible, wrong number.
   Rewritten to write args, clear the log, then `am start -S` (stops the package as part of starting
   it) and time that boot, with the lane assertion checked against the boot log it just captured.

## 14. Free roam sits below the frame contract 44% of the time (High - open)

The gate's fps contract (floor 55) is measured at one static harbour camera and passes at 57-60. In a
15-minute free-roam session the median is 55 and 44.2% of 475 samples are below the floor, minimum 41.
The contract is therefore being met by the position the gate happens to look at, not by the game. A
gate that samples one static frame cannot see this, which is why the session phase exists and why its
numbers, not the gate's, should be quoted as the frame-rate answer.

## 15. Draw calls spike 6.6x over budget on a single step (Medium - open)

Median 146 draw calls against a ~100 budget, peaking at 659 at `pos=97,-0,118` next to the dock and
returning to 56 one step later. See the session section for the three-line trace. Leads: the
proximity-marker pass (`MARK near=4 of=109`) and whatever it instantiates per nearby point.

## 16. Dialogue is not verifiable by the automated session probe (Medium - open)

Over 15 minutes the engine advertised the talk button 84 times and the player walked to within 3.7 m of
four residents - inside the 4.2 m earshot - yet three probe taps at the reported coordinate produced no
`TALK press` at all, while the same tap in the controls phase (player teleported into earshot) advanced
`res_maren` through its lines. Either the tap is ignored while the walk-drag is live, or the session
probe's tap timing is wrong. Not closable automatically: a human has to walk up to someone once. Worth
the 30 seconds, because the resident/story layer is the heart of this game and a dead tap on the talk
button would be the worst kind of bug to ship.

## Baselines recorded from code, now checked against device measurements

Coyote time: none. Jump: 0.68 s apex, 1.40 m. Walk: 4.6 m/s. Talk earshot: 4.2 m. Autosave: 0.5 s.
Onboarding hint hides at 18 s. Joystick: no deadzone; run requires about 92% stick deflection.
Atlas reveal radius 26.0 every 0.15 s. Creature discovery radius 3.0.

## Evidence

- `docs/evidence/audit/preflight/` - failing gate log at `2d49938`, the failing day frame, the night
  frame, the before/after ramp A/B, the desktop reproduction and its noon frame.
- `build/audit-gate.out`, `build/audit-gate2.out` - pre-fix runs, 1 FAIL each (day frame).
- `build/audit-gate3.out` - run invalidated by concurrent device work during the audit; kept because
  it is where the settings-phase sensitivity showed up, and where the save restore was verified.
- `build/audit-gate4.out` - the clean run, on the fixed build, hands off the device: `AD-HOC VERIFICATION PASSED`, EXIT 0, 70 PASS / 0 FAIL. Day frame `stars=13 zenith=0.822244 horizon=0.860373 glow_k=1.05 clip=0.0483222 OK`; night frame `stars=530 moon_area=725139 glow_k=0.88 OK`; both save lanes restored with matching md5; player save re-read after the run measured `a4c22fadab8e0b081908f0e26e55242a`, identical to the pre-audit value.
- `build/pal-h12.png`, `build/br-head1.png` - device noon frames before and after the grade pull.
- `docs/evidence/audit/{state,regions,controls,ui,store,session}/` - the audit harness output: per-region frame, mp4, fps sample and engine log; per-control mp4 and log; the eight UI frames.

## Coverage, and what this audit did not establish

Executed on the TB373FU: preflight gate (green), device state, all five regions with a real discovery
each, climb and glide, the snorkel rule both directions, walk/run/jump/camera/talk, the 15-minute
continuous first run, UI frames including a 2400x1080 phone aspect, cold start, packaging and store
artefacts. Every phase asserted `SAVE lane=audit` and re-read the player save; it measured
`a4c22fadab8e0b081908f0e26e55242a` unchanged throughout.

Not established, honestly:
- **Touch-target sizing in physical units.** The probe taps engine-reported coordinates, which proves
  reachability, not that a target is 9 mm wide; findings on button size need a measurement pass.
- **Whether the session talk taps failing is a game bug or a probe bug** (finding 16). One minute with
  a human finger closes it.
- **Battery drain per hour.** The tablet ran unplugged from 29% during the phases; the harness records
  level but not a per-hour rate over a controlled interval.
- **First-install behaviour.** Deliberately not probed: it requires `pm clear`, which is the gate's
  job because the gate holds a save rescue.
- Nothing here was measured on a second device or a cheap tablet, which is what the Families contract
  actually asks about.
