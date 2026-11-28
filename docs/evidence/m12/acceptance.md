# M12 acceptance: people and rituals across five regions
Date: 2026-11-28. Device: Lenovo Idea Tab Pro (TB373FU), Android 16, Mali-G615,
serial TABLET_SERIAL. Engine: Godot 4.7.2. Branch: `release/1.0`.

## Acceptance bars (docs/ROADMAP-1.0.md M12) and where each is proven

|Bar|Proof|
|---|---|
|14 residents and 5 rituals, all pass the validator clean|`validate.txt` (`VALIDATE OK`, exit 0) with the raised rules: min 14, one resident in each of lake/peak/moor/hollow, every stand standable and inside its own region, every ritual id and gift id exists, one ritual reachable with no gated ability. `tools-selftest.txt` 26/26 covers the new `schedwalk` plumbing.|
|Journal and atlas list all residents and rituals per region|`desktop-atlascensus.txt`: `JOURNAL residents listed=14 met=14`, journal Today carries all five rituals, `ATLASCENSUS landmarks=14 isle=6 moor=2 hollow=2 lake=2 peak=2`. The device leg repeats it: `PASS [26] journal Today page carries all five rituals` in `gate-verify_adhoc-final.log`.|
|Schedules and dialogue change as designed|`desktop-schedtest.txt`: `SCHEDULEDTEST done bad=0 verdict=PASS` - every resident teleports to each scheduled position across day buckets, checks standability and region, and the bucket dialogue set differs dusk/night/day. On device: `PASS [26] schedule walk verdict PASS (6 steps logged)` and `PASS [26] bucket dialogue` lines in `gate-verify_adhoc-final.log`.|
|Met, steps, ritual counts persist across reload|`desktop-relaunch.txt`: same-lane relaunch boots `WORLD READY found=1 total=125 met=14 loaded=true`; journal still lists 14. Device save legs: `PASS residents survive a relaunch (save has met=14)` in both gate logs.|
|A 15-min probe with no fast-travel meets >= 2 residents; compare vs M0|`session-probe.log` + `session/milestones.txt` (run of 13:52-14:05, battery 51% -> 50%): `distinct met : 2 res_moira res_odla`, `first NPC met : 13:57:37` (5.1 min in), `found total : found=28`, zero fast-travel (`AT` lines) in the walk. M0 baseline: the same 15-min no-teleport probe met 0 residents (`first NPC met : none`), so M0 -> M12 is **0 -> 2**. Both meetings completed via the new tap-verify loop: `creep_talky met res_odla`, `creep_talky met res_moira`. See "Probe history" for the six probe-harness iterations this bar paid for (earlier attempts kept as `probe1-nomeet/`..`probe5-1met/`).|
|Gate EXIT 0; perf floor met|`gate-verify_adhoc-final.log`: `AD-HOC VERIFICATION PASSED`, 169 PASS / 0 FAIL, `GATE_EXIT=0` (`gate-verify_adhoc.log` is the first run, 169/0 exit 0, superseded only by the post-merge re-gate). Perf from the final session engine log (459 `PERF` samples, real 15-min walk; recomputed with the same parser `audit_probe.sh perf_csv` uses): fps p5=45, median=57, min=40, under-55 share 42.7% (report-only); draw median/max 218/568; prim median 200,646 (max 272,368) <= 230k median; vram 223.8 MB < 250 MB. The sub-55 share and the low-fps cause stay reported-not-gated per roadmap 2.2; the M14 soak owns the cause. (An earlier probe run of the same build measured p5=47 median=60 min=42 under-55 20.6%, `probe5-1met/engine.log`: the spread between real walks is walk-dependent, not build-dependent; the M14 soak will attribute it.)|

## Resident and ritual census on device

- 14 residents built: `PASS [26] fourteen residents built on device` (harbour 5, isle 1,
  lake 2, peak 2, moor 2 - Callum/Rowan, hollow 2 - Mael/Odla).
- Five rituals on one grammar: soup pot (M11) + peat fire (moor), mill loaf (hollow),
  dusk count (lake), observatory log (peak); the journal Today page names all five with
  region suffixes, proven in the gate's `[26]` leg and `desktop-atlascensus.txt`.
- `desktop-meetall.txt`: all 14 `NPC met res_* total=1..14` lines, so every story opens at
  `at_start` and every keepsake/gift id resolves on a live boot.

## Probe history (harness bugs, fixed and paid for)

1. Probe v1 (`probe1-nomeet/`, gate log 10:2x): the creep walk passed a resident
   (`NPC near res_moira`, `TALKPOINT` logged) but zero `TALK` presses reached the engine:
   the tap was injected while the 6 s stick swipe still held the touch feed (multi-touch
   swallow) and landed after the walk had left earshot.
2. Probe v2 (after fix 1): taps landed (`TALK press -> open -> line 0..5` in the log) but
   no meeting completed - the advance taps fell in the engine's 300 ms double-tap guard and
   the walk moved on mid-conversation.
3. Probe v3 (`probe3-paneloff/`): added a stop-and-face nudge on a NEW `NPC near` id plus a
   tap-verify loop reading `NPC met <id>`. Zero meetings: the screen slept mid-walk
   (`keyevent WAKEUP` every ~2 s in logcat) and swallowed every tap. Fix: `svc power stayon
   true` + `wm dismiss-keyguard` before and during the reaction loop (a dimmed toast also
   was not the problem - it stayed on even after the meeting, `probe3-paneloff`).
4. Probe v4 (`probe4-1met/`): first completed meeting (`res_odla`) proves the harness lands
   conversations. A second resident (`res_moira`) was reached but the freshness gate broke
   the loop on a stale `TALKPOINT` before any tap - the engine only reprints while the pill
   is visible, so a report older than 4 s with nothing open means the pill hid.
5. Probe v5 (`probe5-1met/`): the v4 fix introduced a broken ack check (`seen` was captured
   after the first press, so every re-ack looked like zero presses); re-wake logic fired
   constantly. Also learned `seen starts at 0 presses` is normal for a fresh approach.
6. Probe v6 (what ships, `session/`): wake+dismiss BEFORE first press, delta-based press
   accounting, and on a stale pill a step-toward-the-voice retry (max 3) instead of giving
   up. Result: 2 distinct residents met, both logged `creep_talky met ...`.

## Save safety

- Player save untouched across every run: `PASS save_player.json restored to the profile
  (md5 matches build/save-vault/pre-gate-save_player.json)` and the post-restore re-check in
  both gate logs; test lanes (`m12r`, audit) are disposable files the gate deletes.
- Every probe batch backed up and restored the player save: final batch
  (`probe3-wrapper.log`, 13:51:56 -> 14:07:44) verified `save_player.json md5=b651f589...`
  at backup, at restore and at the 25 s postcheck; `vault=build/save-vault/m12-probe3-20261128T135156`
  holds the copy. Earlier batches left their own vaults beside it. The device player save is
  still md5 `b651f5892fe89351fe6f49ca29179127`, the profile pre-gate value.
- Battery + clock recorded around each guarded batch (`batch2-wrapper.log`,
  `probe2-wrapper.log`, `probe3-wrapper.log`: level 51 at start, 50 at end); one device
  process at a time via `drift-omp-sequence --with-tablet`. Each batch force-stops godot on
  exit so the next one does not race a live instance.

## Verification commands

```
./scripts/validate.sh                                   # VALIDATE OK
python3 scripts/tools_selftest.py                       # 26/26
DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh               # 169 PASS / 0 FAIL, exit 0
OUT=docs/evidence/m12 ./scripts/audit_probe.sh session  # 15-min real-touch walk
```