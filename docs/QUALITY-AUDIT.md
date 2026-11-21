# Quality audit: stopped at preflight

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
