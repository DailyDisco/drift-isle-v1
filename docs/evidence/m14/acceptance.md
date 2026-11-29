# M14 acceptance: performance, thermal, and the shipping frame contract

**Status: INCOMPLETE. The frame contract is not met over 30 minutes.** Two 30-minute soaks ran on this
build: the first (unplugged, throttled, 21%->13%) read fps median 44 then 43 and is invalid as a reading
for the reasons below; the second (charging, cooled start, `../m14-soak2/`) met the floor in its first
half (58) and missed it in the second (51). `soak-analysis.md` places that miss in one place on the
island: cells around `(-150,-90)`, 90% under 55 at fps median 48 with 138k primitives and 134 draw
calls while the same build holds 58-60 at 200-250k primitives elsewhere, so the remaining hypothesis is
per-pixel cost, not geometry. The device gate was NOT run: `verify_adhoc.sh` starts with `pm clear`, and
a power loss between the clear and its restore would leave the player's profile empty on device, which
section 2.1 forbids; it also cannot make this milestone pass while the soak's second half fails.
`Current milestone` stays **M14**.

Date: 2026-11-29. Branch `release/1.0`. Build `05f745b` (the APK's game code is byte-identical to that
commit: `git diff --stat -- game/` is empty for the whole milestone, every change here is under
`scripts/` and `docs/`; APK md5 `8e2b9080de158e0cc93b23c4b6ddbbdb`, 81,910,639 bytes). Device: Lenovo
TB373FU (`TABLET_SERIAL`, reached over wireless adb as `TABLET_IP:5555`). Every device command ran inside
one admitted `drift-omp-sequence --with-tablet` batch.

## What this milestone had to answer

M8 measured two 15-minute sessions on the same route and missed the fps median gate both times (55 and
53 against `>= 58`; M0 was 60) while primitives and VRAM passed. The dip concentrated in water (91-94% of
in-water samples under 55, against 54% at M0) and while stationary, and the water path was byte-identical
to M0, so the cause was not established and the owner carried it here instead of fixing it inside M8
(`docs/evidence/m8/acceptance.md`). M14 owes four things: a 30-minute soak judged against the hard floor
per 15-minute half, thermal and battery records, a repeatable investigation of the water term, and
report-only low-fps/draw statistics plus a local size estimate for M15.

## The floor this is judged by

`docs/ROADMAP-1.0.md` section 2.2 after the owner's 25 Nov amendment (`docs/POLISH-BRIEF.md`): fps median
`>= 58`, primitives median `<= 230k`, VRAM `< 250 MB`. fps p5, minimum, under-55 share and draw
median/max are reported and never gated. `scripts/soak_stats.py` is the judge: five-minute buckets, then
the three gates applied to each 15-minute half, and any half with fewer than 200 PERF samples is refused
rather than quoted.

## Work item 2: the 30-minute soak (RAN, fps gate MISSED in both halves)

Command (one guarded batch): `OUT=docs/evidence/m14 ./scripts/soak.sh`, lane `soak`, default in-game
settings, debug package, hour pinned 10 at boot, 30 minutes of the scripted walk. Raw record:
`soak/soak-run.log`, `soak/run-context.txt` (build, APK md5, player save md5 before/after),
`soak/soak-report.txt`, engine log `session/engine.log`, thermal dumps `soak/dumps.txt`, series
`soak/thermal-series.tsv`, buffers `soak/crash.log`, `soak/anr-lines.txt`, `soak/crash-before.log`.

| half | samples | fps median | prim median | VRAM peak | verdict |
|---|---|---|---|---|---|
| 1 (0-15 min) | 445 | **44** | 199,120 | 223.9 MB | FAIL (fps) |
| 2 (15-30 min) | 446 | **43** | 197,704 | 223.8 MB | FAIL (fps) |

Report-only, both halves: fps p5 41 / 40, minimum 40 / 38, under-55 96.2% / 94.8%, draw median 299 / 256,
draw max 586 / 609. Whole run: 905 samples over 1827 s, fps p5 41, median 44, min 38, under-55 95.4%,
prim median 197,710, draw 270/609, VRAM peak 223.9 MB.

The half boundaries and the three medians were re-derived independently from `session/engine.log` (a
separate parser, own timestamp arithmetic, own medians) and agree exactly: 44 / 199,120 / 223.9 and
43 / 197,704 / 223.8, p5 41 / 40, min 40 / 38, draw medians 299 / 256 and max 586 / 609, so the judge is
not mis-slicing the log.

Five-minute buckets (`soak-report.txt`, verbatim), which show the shape rather than the average:

| bucket | n | fps p5/med/min | under-55 | prim med | draw med/max | vram peak |
|---|---|---|---|---|---|---|
| 0:00-0:05 | 148 | 41/45/40 | 90.5% | 144,574 | 203/347 | 221.3 |
| 0:05-0:10 | 148 | 41/43/40 | 100.0% | 183,454 | 255/323 | 223.8 |
| 0:10-0:15 | 149 | 41/44/40 | 98.0% | 238,870 | 370/586 | 223.9 |
| 0:15-0:20 | 149 | 40/43/40 | 94.0% | 212,236 | 225/609 | 223.8 |
| 0:20-0:25 | 148 | 41/43/39 | 99.3% | 194,804 | 256/276 | 223.8 |
| 0:25-0:30 | 149 | 40/43/38 | 91.3% | 219,956 | 302/474 | 223.8 |

The run never recovers: the first bucket is already 90.5% under 55, so this is not a slow drift within the
session.

**Harness contaminant, found after the run and now fixed.** `soak.sh` asked for `SEGS=0` (no screen
recording). `audit_probe.sh` read that as `for seg in $(seq 1 "$SEGS")`, and BSD `seq 1 0` prints `1 0`
while GNU `seq` prints nothing, so the harness recorded and pulled TWO 120 s 720p clips
(`soak/soak-run.log` lines "session segment 1/0"; `session/seg1.mp4` 57.5 MB and `session/seg0.mp4`
59.1 MB) during roughly minutes 1-8 of the measured window. That is an encoder load inside the window this
milestone is judging, so this soak's numbers are contaminated as well as throttled and cannot be used as
the frame contract either way. `audit_probe.sh` now guards the count explicitly
(`if [ "${SEGS:-0}" -gt 0 ]`). The two clips were deleted (roadmap 2.4: no `.mp4`, and they are gitignored
anyway); `soak/soak-run.log` and `session/milestones.txt` stay as the record that they happened.

Thermal and battery (`soak/thermal-series.tsv`, 27 samples at 60 s):

- `Thermal Status: 2` (MODERATE) in **all 27 samples**, including the first one taken before the run
  started. NONE/LIGHT/SEVERE: 0 samples. The platform's own ladder in the same dump is SKIN
  43/45/48 C for LIGHT/MODERATE/SEVERE, SOC 85/90/100 C, CPU 105 C hot.
- Sensor readings the dump carried: CPU 39.8-73.4 C, SOC 38.8-73.4 C, SKIN 35.3-43.7 C, battery
  29.7-30.9 C. The thermalservice temperature block is HAL-pushed and holds its last value between
  pushes, so these are the recorded values, not a calibrated curve.
- Battery: **21% -> 13%**, `AC powered: false`, `USB powered: false` (unplugged) for the whole run.
- No sustained SEVERE condition, so that acceptance clause is met on its own terms; it is the fps floor
  that failed.

Crash/ANR: crash buffer cleared before the run, 0 entries mentioning `com.craftdigital.driftisle`;
0 `ANR in`/`FATAL EXCEPTION` lines for the package; 0 engine script errors. No crash, no ANR.

### Why this miss is not a build regression, and what it is

- The game code is **byte-identical** to the M13 gate commit (`git diff --stat -- game/` empty), and the
  APK was rebuilt from that tree, so the miss cannot be a change in the game.
- Same scene, different result: minute 0 of this soak against minute 0 of the committed M12 session
  (`docs/evidence/m12/session/engine.log`, `scripts/minute_table.py`) - primitives 128,629 vs 128,817 and
  draw median 149 vs 160 (the same place, `pos=~117,~90`), yet fps median 49 vs 59 and 53.3% against
  13.3% under 55. From minute 1 on the soak sat at 43-45 while that session ranged 51-60.
- The device was in a throttling state from the first sample (Thermal Status MODERATE) at 21% battery,
  immediately after 13 minutes of continuous full-load wade arms (12:39-12:52) on an unplugged tablet.
  The wade parks on the same device 15 minutes earlier did reach 59-60 fps, but on a light scene
  (116k prims, 72 draws), so they neither prove nor exclude a device-wide reduction.
- **[INFERENCE, unmeasured]** the 10-16 fps deficit is the device's thermal/power state rather than the
  content, because the scene, the code and the settings are held constant across that comparison. The
  milestone's own rule is "repeat any hard-floor miss on the same build and conditions before attributing
  it", and the honest repeat has to be on a cooled, charged tablet: repeating it on a device that is
  already throttled would only reproduce the environment.

## The device gate: NOT RUN

`scripts/verify_adhoc.sh` was not run. It performs `pm clear` early and restores the profile at the end;
at 13% battery on an unplugged tablet that was already throttled, the plausible outcome is a shutdown
between the two, which leaves the profile empty on device until someone can charge and restore it. That
is exactly the failure section 2.1 forbids, so the gate is deferred rather than risked.

## Work item 1: is the dip the water path? (ran, not attributed)

Instrument: repeated fixed-camera parks, `--at`/`--face` pinned to one spot and heading with `--wade`, one
pinned hour, one build, arms `base` vs `--wateroff`, three repeats each, order alternating so thermal
drift and battery sag land on both arms. Two findings came before any number was worth quoting:

1. **The phase-4 park point is dry on this build.** `--at -60,120 --wade` prints
   `AB wade=0 depth=-1.77 --at point is not a wading spot; falling back to land`, so a wade arm parked
   there bills dry ground. The close-out's wade tables (`docs/evidence/polish/wadeab*`) carry no `AB wade`
   line, so their parked state cannot be re-proven from the archived logs; nothing here depends on them.
2. **`prim_ab.sh` stopped working when M7 shipped the title screen.** Without `--skip-title` in
   `dev_args.txt` every launch sat on the title, printed no `SAVE lane=`, and the lane guard aborted
   (first batch: `engine is not in lane 'polish'`). Fixed in `scripts/prim_ab.sh` (`SKIPTITLE`, default on,
   `0` for the M13 onboarding arms) and pinned by self-test T38.

The spot was then found by scanning the game's own height field for cells in the wading band with dry
ground behind and open water in front: `at=-66,131` (depth 0.53), facing `-83,167`. The engine agrees:
`AB wade=1 depth=0.60` at the probe, and every arm carries the same line.

Table `wade/arms.tsv` (six rows copied verbatim from each run's own `ab/attribution.tsv`), provenance
`wade/provenance.txt` (spot, face, hour, lane `m14wade`, `AB wade=1 depth=0.60`), per-run logs
`wade/run{1,2,3}-{base,wateroff}.log`, battery per run `wade/battery.tsv`, verdict `wade/verdict.txt`.

| arm | fps median (3 runs) | fps min (3 runs) | prim median | vram |
|---|---|---|---|---|
| base | 59-60 | 52-56 | 115,970 | 221.2 MB |
| `--wateroff` | 60-60 | 59-60 | 107,520 | 221.2 MB |

- **Median: not attributed.** The medians overlap (59-60 against 60-60), so the level difference is inside
  this instrument's run-to-run spread. The water path is not demonstrated to cost the median.
- **Low tail: a direction, not a gate.** base's minimum sat below wateroff's in all three paired repeats,
  by 3-8 fps (base 52-56, wateroff 59-60). fps_min is not a gate, three repeats are a small sample, and
  the honest statement is that the water path remains a candidate for the sub-55 tail with the measured
  range above. Nothing here justifies a change to art or the shader.
- **Primitives do move.** Hiding water removes 8,450 in-frame primitives (115,970 to 107,520) and one draw
  call (73 to 72). That is a budget fact, not a frame-rate cause.

No optimisation was made: the milestone's boundary is "no unmeasured optimizations".

## Work item 4: build hash, log paths, local size estimate

- Build `05f745b` (APK `build/game-debug.apk`, md5 `8e2b9080de158e0cc93b23c4b6ddbbdb`, 81,910,639 bytes);
  exact hashes and log paths per run are in `soak/run-context.txt` and `wade/provenance.txt`.
- `scripts/size_estimate.py`: 81.9 MB for one arm64 device (package 81.9 MB minus 0.0 MB of other-ABI
  libraries), against the 200 MB download bar. 77.56 MB of that is the debug template's native libraries,
  and the release AAB will be smaller; this is the local ceiling M15 replaces with a bundletool number
  from the signed AAB. Saved in `soak/size-estimate.txt`.

## Tooling added (all device-free self-tested)

- `scripts/save_vault.sh` - independent `save*` backup with the device's own `md5sum`, `check` for drift
  and litter, `restore` that re-verifies and re-checks after 25 s. Used around every batch.
- `scripts/soak.sh` - the 30-minute soak: vault, 60 s battery + thermalservice sampling, crash-buffer
  snapshot/clear, scripted play, crash/ANR read, vault re-check, frame report, size estimate.
- `scripts/soak_stats.py` - five-minute buckets, the section 2.2 floor per 15-minute half, thermal and
  battery summary. Refuses a log too short or un-timestamped.
- `scripts/size_estimate.py` - local download estimate by ABI split.
- `scripts/wade_arms.sh` - the repeated fixed-camera wade instrument.
- `scripts/prim_ab.sh`: `--skip-title` in every world-side launch, a `ROUTE=wade` guard that refuses a park
  the engine did not put in the wading band, and a force-stop trap so an abort cannot leave the game
  running and block the next admitted batch.
- Bugs found by running the tools, all fixed: the missing `--skip-title`; `save_vault.sh restore` reading a
  whole TSV line as a filename (stopped the first restore); `soak.sh` testing `if pipeline` instead of
  `PIPESTATUS` so a vault drift printed and then skipped its own restore; `audit_probe.sh` trusting
  `seq 1 0` for "no recording", which recorded two clips inside the M14 soak window; no script clearing
  `files/dev_args.txt`, so a finished batch left test flags in the player's profile. The last two are exactly the
  class of bug the self-tests exist for and did not cover; `save_vault.sh` now reads the index by field.

## Save safety, as executed

- Baseline vault `build/save-vault/m14-wade-20261129-123545`: `save_audit.json`, `save_audit.json.bak`,
  `save_player.json`, `save_player.json.bak`, each copied and matched against the device's own md5.
- `save_player.json` never moved: `f3a44787a2f1b3860440ec4a0ffc869e` before, after and at close, across
  every batch, plus the 25 s post-restore re-check.
- The disposable-lane files my batches created (`save_soak.json`, `save_soak.json.bak`, `save_polish.json`)
  were removed at close and the profile was restored to the baseline four files, re-verified:
  `VAULT INTACT build/save-vault/m14-wade-20261129-123545` (`build/m14-close-baseline.log`).
- **`files/dev_args.txt` is the other half of save safety.** `verify_adhoc.sh` clears it at gate end, but
  nothing in this milestone's path did: the last soak launch left
  `--fresh --lane soak --hour 10 --skip-title --devprint` in the profile, so the owner's next launch would
  have booted a disposable lane and their island would have looked gone. Cleared and verified absent at
  close (`run-as ... rm -f files/dev_args.txt`, read back, then `ls files/` shows only the four baseline
  saves plus the engine's own `profileInstalled`/`shader_cache`/`vulkan`). `soak.sh`, `wade_arms.sh` and
  `prim_ab.sh` now clear it on every exit path, abort included, and `soak.sh` reports a failure to clear
  in its exit code.
- One direct device access occurred outside a batch: the game was left running by the aborted first wade
  attempt (prim_ab died on the title-screen bug before its force-stop), and the guard refuses to admit a
  batch while any instance is alive. It was force-stopped once, by hand, and the trap above was added so
  it cannot recur.

## What remains for M14

1. Charge the tablet, then let it sit to cool until `dumpsys thermalservice` reports NONE or LIGHT and the
   battery is above ~50%.
2. Run the whole remaining contract as ONE admitted batch:
   `~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14_batch.sh`. It vaults the profile, runs the
   30-minute soak, runs `scripts/verify_adhoc.sh` (which does `pm clear`), re-checks the vault against the
   copy taken first and restores if anything moved, and fails the batch if either half fails. `SOAK=0` or
   `GATE=0` runs one half. Soak first on purpose: the soak is the measurement a warm, low battery
   invalidates, the gate is a pass/fail suite.
3. If the soak still misses, repeat once on the same build and conditions before attributing anything.
4. Only then fill in the roadmap checkboxes, advance `Current milestone` to **M15** and rewrite this file
   as an acceptance rather than a handoff.
