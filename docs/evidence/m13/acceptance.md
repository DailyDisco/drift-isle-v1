# M13 acceptance: onboarding and the first five minutes

Date: 2026-11-29. Branch `release/1.0`. Device `TABLET_SERIAL` (Lenovo TB373FU via wireless adb, serial reported as `TABLET_IP:5555`), battery recorded per batch (`m13-batch16-run.log`), `low_power 0`. Game code changed after the batch-2 gate only by two additive diagnostics: the pot prompt's exit edge (`RIT far pot`, `world.gd`) and two `--touchlog`-gated debug prints (`ui_layer.gd`: prompt-visibility changes, press-time pill hit-test). The final gate run below re-validated this exact tree.

## The bar and the measurement contract

Numbers per `docs/ONBOARDING-1.0.md`. `ONBOARD t=` is Godot's tick clock
(`Time.get_ticks_msec()`/1000): starts with the process, <1 s behind ActivityManager's
`Start proc`, identical across all three lines. The boot CSV's `first_frame_s` /
`world_ready_s` are anchored to `Start proc` from logcat; `world_ready_s` subtracts the
harness's own tap-reaction latency (the NEW tap is a human action the machine timing must
not bill to the game), i.e. `world_ready_s = first_frame_s + (WORLD READY - tap)`, both
deltas measured on the harness wall clock.

## Boot timings (three cold launches, `boot.csv`, `boot-run.log`, `boot-{1,2,3}.log`)

| run | first title frame | WORLD READY (empty lane) | bar |
|---|---|---|---|
| 1 | 1.03 s | 7.36 s | < 3 s / < 10 s |
| 2 | 1.03 s | 7.71 s | pass |
| 3 | 1.08 s | 7.57 s | pass |

(batch-16 launch, the kept pass; `process_start=yes`, `title_marker=yes` on all, `TITLE boot
lane=onboardb<i>` + `SAVE lane=onboardb<i>` per log prove each row measured its own fresh
lane. Three earlier launches on the identical build printed 1.02-1.21 s / 7.27-8.16 s, every
row also under bar (`boot-b10.csv`, `boot-b12.csv`, `boot-b14.csv`).)

## The three funnel runs (fresh lanes, real touch, `run{1,2,3}/funnel.csv`)

| run | first find | first resident | first ritual | bar |
|---|---|---|---|---|
| 1 | 33.98 s (`dock`) | 49.26 s (`res_maren`) | 119.01 s (`harbor_soup`) | <= 60 / <= 180 med / <= 300 med |
| 2 | 33.94 s | 49.11 s | 114.70 s | pass |
| 3 | 34.23 s | 49.91 s | 116.18 s | pass |

Medians 33.98 / 49.26 / 116.18 s. Verbatim lines per run in `run<i>/session/milestones.txt`;
the engine's own `ONBOARD` prints are the contract (`ONBOARD first_find=dock t=33.98`,
`ONBOARD first_resident=res_maren t=49.26`, `ONBOARD first_ritual=harbor_soup t=119.01` in
run 1). Hints fired exactly once each (`OBNOTE hint=walk t=28.9`, `OBNOTE hint=pot t=100.0`)
and retired on the action; `hint=talk` correctly never fired (Maren arrived before the talk
beat was due).

## What the runs prove beat by beat (run 1 lines, verbatim in `run1/session/engine.log`)

- `ONBOARD first_find=dock t=33.98` - spawn faces the dock (`HARBOUR_LOOK_YAW`), the player
  walking only forward trips the dock crystal at 34 s. `OBNOTE hint=walk t=28.87` fired
  under the 60 s find bar and retired on the find.
- `ONBOARD first_resident=res_maren t=49.26` - Maren stands on the walked line; the talk
  hint (`OBNOTE hint=talk`) was correctly NOT needed (the resident came first; the beat
  machine skips a beat whose event already happened).
- `ONBOARD first_ritual=harbor_soup t=119.01` - after the meeting, `OBNOTE hint=pot
  t=100.01` told the player where the pot is; the walker found it by the engine's own
  `RIT near pot` / `RITPROMPT` lines and completed pick-potato, three stirs, ladle
  (`RITUAL pick ok=1 want=potato got=potato`, `RITUAL stir n=1/2/3`, `RITUAL done`).

## Instrumentation (`world.gd`)

`ONBOARD first_find|first_resident|first_ritual=<id> t=<s>` print once per fresh lane from
the tick clock, at the moment the event completes (conversation closes; ritual done state
set). A relaunch on a used lane prints nothing (flags seeded from the save). The lines never
duplicate `WORLD READY`'s `found`/`met`/`loaded`. `--obdemo` (AB line `AB obdemo=1`) proves
the three lines on a staged lane; `--ob` (AB `AB ob=1`) arms the beat-hint clock on device.
Both switches have `prim_ab.sh` arms (`ob`, `obdemo`); `base` rows unchanged.

## Diegetic hints

Three shipped-catalog keys (`hint.onboard_walk`, `hint.onboard_talk`, `hint.onboard_pot` in
`game/content/i18n/strings.csv`, EN+ES), one on screen at a time, each fired only on a fresh
lane when the beat's progress is absent, faded on the event they ask for, and never blocking
movement (toast path, `OBNOTE hint=<beat> t=` proves each fire; no hint repeats). They are
distinct in code from the blocked-affordance `hint.swim`/`hint.climb` family: the beat clock
(`world.gd` `_ob_beat*`) fires on absence of progress, never on a gated action.

## No-ANR, save safety, lanes

- `anr-lines.txt`: 0 `ANR in com.craftdigital.driftisle` lines over the probe window
  (`logcat-tail.log.gz`).
- Player save md5 `f3a44787a2f1b3860440ec4a0ffc869e` before and after every launch
  (each `funnel-*.log` prints `player save md5 unchanged`; the batch wrapper's `md5_recheck`
  verified the full profile - `save_player(.json|.bak)`, `save_audit(.json|.bak)` - after
  boot, and after the sweep at batch end).
- Every launch used `--fresh --lane onboard*` and logged `SAVE lane=onboard<i>`; probe lanes
  (`save_onboard*`) were swept at batch end; the profile holds exactly the backed-up files
  (batch log `== batch end ... profile holds exactly the backed-up files`).
- Independent backup vault: `build/save-vault/m13-batch4-*` (full md5 verified at capture).

## Knowledge-free discipline

No teleports, no coordinates of the world, no injected progress, no routing notes, no
scripted camera. The walker reads only the engine's own report lines (`TPOINT`,
`CONFIRMPOINT`, `TALKPOINT`, `RITPROMPT`, `RITPANEL`, `UPOINT`) for button coordinates -
the same discipline the device gate's tap legs use - and drives the shipped touch UI.
One documented harness exception: after the harness's own profile footprint (a surviving
disposable lane file) raises the New-game overwrite guard, the walker taps GO on that dialog
(the same `CONFIRMPOINT` channel), because KEEP would defeat the fresh-lane contract the run
exists to test. A first-run player never sees this dialog.

## Iteration record (stop-rule honesty)

- Batch 1 (23:46-23:56): boot CSV `world_ready=missing` (harness tapped `x,y` with a comma:
  no-op), resident met at 95 s (Pell), find and ritual missed. Harness bugs, kept as
  `funnel-run1.log`, `run*-run1/`.
- Batch 2 (00:15-01:01): gate PASSED 185/0 on this game code; boot 1.01-1.09 s / 7.18-7.54 s;
  funnel missed find (~410 s, walk direction bug) and resident (talk pill tap opened the
  modal soup sheet - 7 px away - which froze the walker; `run*-b2/`, `funnel-b2-wrapper.log`).
  Batch was killed by the supervision cap mid-run3; its post-restore never ran, which left
  `save_onboard*` lanes behind (see exception above).
- Batch 3 (01:33): aborted at the title on the surviving-lane CONFIRM dialog (before that
  dialog existed in the walker); died safely, saves verified.
- Batch 4 (01:43-04:52): all walker fixes in (forward up-drag, sheet close-on-pop,
  cursor-tracked pot state, growing spiral, clean funnel logcat, CONFIRM GO tap).
  Run 1 passed every funnel bar end to end (`run1-b4/`: find 34.62 s, Maren 50.08 s,
  soup 271.80 s, kept as evidence). Run 2 aborted in the lane guard: wifi adb dropped a
  `dev_args.txt` write, the title silently booted run 1's stale args, `assert_lane` caught
  it (`funnel-b4-wrapper.log`). The batch's final sweep then read the device while it was
  briefly offline and reported `absent` files it could not restore; manual verification
  minutes later proved all four saved files md5-identical to the vault (nothing was lost;
  the profile holds exactly the backed-up files). Fixes since: write-verify the staged
  `dev_args.txt` (`audit_probe.sh devargs`, `onboard_runs.sh boot_once`), wait for the
  link before the sweep.
- Batch 5 (07:35-07:5x): boot rows passed again, run 1 met Maren at 60 s, but the funnel's
  120 s screenrecord clip pulled over wifi adb for ~12 min - the pot walk could not start
  inside the 5 min bar. Killed the batch (exit 143, guard released, saves verified: all four
  profile md5s equal the vault); funnel mode now records no clip - the ONBOARD lines, md5s
  and logcat are the M13 evidence, and the M12 clip path is untouched (`run1-b5/`).
- Batch 6 (08:12-08:27): first full clean pass for find+resident on all three runs
  (35.56/50.92, 35.03/50.65, 34.39/50.23 - `funnel-b6.csv`, `run*-b6/`). All three missed
  only the ritual: the growing spiral drifted west along the shore to (38,10,103) and never
  re-tripped `RIT near pot`.
- Batch 7 (08:2x-08:38): boot clean (1.04-1.07 s / 7.17-7.51 s - `boot.csv`), find+resident
  again 34-36 s / 49-52 s (`funnel-b7.csv`), ritual missed the same way (drift pair replaced
  the spiral but crossed the pot's 3.4 m ring between samples; `run*-b7/`).
- Batch 8 (08:46-08:57): spiral restored, and run 1 tripped `RIT near pot dist=3.4` +
  `RITPROMPT` at 08:48:30 (`run1-b8prep/`, `run*-b8prep/`) - but a newly added Pell-earshot
  branch stole that step, and a cursor-anchored sticky near-flag then re-armed taps at the
  hidden pill from 6 m for 24 steps (PERF pos pinned at 91,2,94).
- Batch 9 (08:58): killed in boot after reading the engine log properly: the spiral's
  forward step GREW with the step count (`900+250*i` ms: ~25 m sides by step 21), so the
  6.8 m prompt ring could only ever be crossed between samples; batch 4's hit had been luck
  (that walker was already parked on the pot by the modal freeze when it spiralled).
  `pot_walk` rewritten: edge-triggered tapping - `RIT near pot` fires only on the engine's
  enter-transition, so a count GROWTH between samples is exactly "pill on screen now", and
  a stale count can never arm a tap - plus a fixed 1.2 s (~5.3 m) side shorter than the
  ring diameter, so any side entering the ring ends inside it. Boot wake added to
  `boot_once` (batch 6's run-1 missed tap).
- Batch 10 (09:05-09:13): boot triple clean (`boot-b10.csv`: 1.06 / 1.06 / 1.06 s first
 frame, 7.43-7.51 s WORLD READY). Funnel kept `first_find` 33.1-33.6 s and
 `first_resident` 47.4-48.3 s in all three runs, ritual still missing. Cause found in
 `run1-b10/session/engine.log`: PERF positions circle a ~6 m square around (108,85) -
 the fixed 5.3 m side + fixed 90-degree look CLOSES into a square that re-walks forever,
 ~12 m from the pot. `RIT near pot` printed 0 times all walk.
- Batch 11 (09:13-09:24): 105-degree rosette (a turn that never closes). Find 33.6-34.0 s,
 resident 49.0-54.7 s kept; ritual still missing: a constant turn closes into a bounded
 star (~3 m radius) around the START, never reaching the pot 12 m away. Boot runs 2/3 of
 this batch lost their single NEW tap over wifi adb (title printed, no `CONFIRM` ever
 followed) - boot evidence stays batch 10's; `boot_once` now re-taps NEW up to 3x until
 the engine acks. Lawnmower search: 6 parallel 16 m sweep lines, 3.1 m apart, relative
 motions only (no world coordinates), covering the strip forward of the meeting spot.
- Batch 12 (09:31-09:40): boot triple clean again with the NEW-tap retry
 (`1.02 / 1.02 / 1.21` s frame, `7.27 / 7.41 / 7.53` s WORLD READY). Find 34.2-36.1 s,
 resident 50.5-51.7 s kept. Lawmower worked: run 1 tripped `RIT near pot dist=3.3` +
 `RITPROMPT` at step 19 and the PERF rows sit on the pot (96,2,102) - but the ritual
 still missed. Root cause (`run1/session/engine.log`): the crossing step was a grazing
 chord - it ENTERED and LEFT the 3.4 m ring inside one 5.3 m swipe, so at tap time the
 pill was already gone and six taps hit empty world. The engine printed the truth
 (enter edge) but had no exit edge for the harness to see. Fix, island+harmony: the
 near-transition print became a two-edge contract (`RIT near pot` / `RIT far pot`,
 world.gd 6089; the gate's [25] leg reads neither), and `pot_walk` now derives pill
 state from the alternating edge counts (up iff near>far), backs into the ring on a
 graze, and retires any dialogue a stray tap opened. Desktop re-validated:
 `validate.sh` OK, selftest 26/26.
- Batch 13 (09:47-09:57, after one tablet wifi drop re-admitted clean): all three runs
 kept `first_find` 34.4-35.1 s and `first_resident` 50.4-51.5 s; boot triple stayed in
 bar. The pill-state oracle worked exactly as designed - every run reached the pot,
 saw the pill UP with the player parked inside the ring, and tapped the engine's own
 `RITPROMPT tend=` point four to six times - and NO run opened the panel (`RITUAL open`
 never printed). Static reading of the pill slot, the hudpass shim and the router found
 no reason; a dedicated A/B probe (`build/tend_probe.sh`: gate-style `--ritwalk` park +
 same tap vs walked arrival + `--touchlog`) decides whether the press reaches the pad
 and the button at all.
- Diagnostic (10:29-10:44, `run-d1`/`run-d2` under `--touchlog`): the APK the batches had
 been running predated the `RIT far` edge (batches 12-13 never saw a far line at all).
 With the rebuilt APK the oracle works: the d2 walk printed `RIT near pot` then
 `RIT far pot` from ONE step (a grazing chord), the walker said `crossed the ring,
 backing into it`, and the press-time hit-test log (`TOUCHLOG pill ...`) showed the
 pill honest at every press: `rit vis=1` while inside, `vis=0` only after walking off.
 Earlier batches' taps at the pill pixel reached the PAD because the pill really was
 gone - the walker just could not know it. One real harness flaw left: a shallow graze
 overshoots the ring by up to a full stride, and the single 2.6 m back-up did not
 always re-enter. Recovery made iterative: back up in three short steps, and the
 engine's OWN near edge ends the loop.
- Batch 14 (10:37-10:47): boot triple in bar (`1.09 / … / 1.07` s frame, WORST 8.16 s
 READY, one NEW-tap retry fired and saved run 3). Find 35.3 s x3, resident ~51 s x3.
 Every run: `crossed the ring (step 19), backing in` - the far-edge detection works -
 but the three 2.6 m back-steps then walked the WRONG way: the player had already
 turned 180 degrees at a lawnmower corner, so "back" pointed away from the ring
 (batch run 1 engine log: PERF drifted from (100,100) to (94,104)-outward). A "heard
 Pell" branch then hijacked alternating steps with undirected forward strides. Both
 fixed: the Pell branch is deleted (the voice line carries no direction, batch 8's
 lesson re-learned), and the recovery is deterministic - flip 180 degrees, one short
 step, then mow on at the SHORT stride (2.2 m): with line spacing 3.1 m some line
 passes within 1.55 m of the pot, its chord is >= 5.8 m, and a 2.2 m stride cannot
 cross it without a sample landing inside - where the pill-state oracle taps it.
- Batch 15 (10:50-10:58): find 33.6-34.9 s, resident 49.0-50.3 s. The whole search chain
 finally works end to end: graze detected (`crossed the ring, flipping and re-entering`),
 short-stride mow re-enters (`pot in reach, opening the panel`), the panel opens
 (`RITUAL open state=available want=potato`), the chalked ingredient is accepted
 (`RITUAL pick ok=1 want=potato got=potato`), and two stirs land. Every run then died
 the same way three taps from done: the drive phase costs ~9 loop iterations
 (open/pick/3 stirs/ladle/line), the walk reached the pot at step 21, and the 24-step
 cap ended the loop after `stir n=2`. Cap raised to 40; nothing else touched.
- Batch 16 (11:00-11:08): the kept three-run pass. All three runs completed the whole loop
  under every bar: find 33.94-34.23 s, resident 49.11-49.91 s, and the ritual landed on
  every run (`pot_walk: RITUAL done landed`; `ONBOARD first_ritual=harbor_soup
  t=119.01/114.70/116.18`, rows in `run{1,2,3}/funnel.csv`, verbatim `ONBOARD` lines in
  `run{1,2,3}/session/milestones.txt`). Runs 2-3 crossed the ring on a grazing chord and
  recovered via `flipping and re-entering`, then opened the panel on step 21 - both
  recovery paths (direct and recovered) proven on device in the same pass. Boot
  1.03-1.08 s / 7.36-7.71 s. Zero ANR, md5 invariant, lanes swept (`m13-batch16-run.log`).
- The island's shipped behaviour never changed across batches; every fix was harness-side
  except two additive diagnostics that went into the shipped tree: the prompt exit edge
  (`RIT far pot`) and the two `--touchlog`-gated debug prints, neither of which alters
  gameplay. `verify_adhoc.sh` (batch 2, then re-run on this final tree below) covers the
  game half: `[25]` soup-ritual leg and `[19]` title leg pass with real taps. The
  batch-1/batch-2 find misses were two harness bugs (comma tap never entered the world;
  the walker's swipe dragged the camera, not the stick), never the arrival failing; every
  pass since shows the shipped arrival meeting the 60 s bar with the first crystal tripped
  by simply walking forward.

## Gate

- `gate-run.log` end: `AD-HOC VERIFICATION PASSED`, exit 0, 185 PASS rows, 0 FAIL
  (sha256 `61c616d3...`, 11:49-12:16 on the kept tree). Two earlier attempts corrupted on
  the wireless link (`gate-run-wifidrop.log`, `gate-run-drop2.log`): the gate's [3] APK
  build idles adb for minutes, the tcp transport dropped, [5] `install` failed and every
  later leg ran on stale staged args. Harness fix: a 5 s keepalive/reconnect heartbeat for
  host:port serials (`verify_adhoc.sh` preamble); the kept run armed it and held the link
  end to end. The orphaned game of the second killed attempt autosaved the player lane
  (`e9a51fc8`); all four saves were md5-verified back from the pre-gate vault (`f3a44787...`)
  before the clean run.
- Perf floor: the same 185/0 run reports `PASS fps=58` on the frame-floor row and the day-sky
  fps row (section 2.2); `--demo` rows untouched by this milestone.
- Save safety at gate end: every `save*` md5-restored and re-checked 25 s later
  (`PASS save_player.json still intact 25 s after the restore (md5 f3a44787...)`),
  `dev_args` cleared.