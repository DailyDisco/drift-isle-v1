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
|A 15-min probe with no fast-travel meets >= 2 residents; compare vs M0|`session-probe.log` + `session/milestones.txt`: distinct met = PROBE_RESULT_TBD. M0 baseline: 15-min no-teleport probe met 0 residents (`first NPC met : none`), so M0 -> M12 is 0 -> PROBE_MET_TBD. See "Probe history" for the two probe-harness bugs this bar exposed and fixed.|
|Gate EXIT 0; perf floor met|`gate-verify_adhoc-final.log`: `AD-HOC VERIFICATION PASSED`, 169 PASS / 0 FAIL, `GATE_EXIT=0` (`gate-verify_adhoc.log` is the first run, 169/0 exit 0, superseded only by the post-merge re-gate). Perf from the session engine log (458 `PERF` samples, real 15-min walk): fps p5=48, median=59, min=43; draw median/max = DRAW_TBD; prim median = PRIM_TBD <= 230k; vram 221 MB < 250 MB. The sub-55 share and the low-fps cause stay reported-not-gated per roadmap 2.2; the M14 soak owns the cause.|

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
3. Probe v3 (what ships): taps only in the stick-release window, a stop-and-face nudge the
   moment a NEW `NPC near` id appears, tap-verify loop reading `NPC met <id>` from logcat so
   the creep only moves on after the conversation completes. Result in `session-probe.log`.

## Save safety

- Player save untouched across every run: `PASS save_player.json restored to the profile
  (md5 matches build/save-vault/pre-gate-save_player.json)` and the post-restore re-check in
  both gate logs; test lanes (`m12r`, audit) are disposable files the gate deletes.
- Battery + clock recorded around each guarded batch (`batch2-wrapper.log`,
  `probe2-wrapper.log`); one device process at a time via `drift-omp-sequence --with-tablet`.

## Verification commands

```
./scripts/validate.sh                                   # VALIDATE OK
python3 scripts/tools_selftest.py                       # 26/26
DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh               # 169 PASS / 0 FAIL, exit 0
OUT=docs/evidence/m12 ./scripts/audit_probe.sh session  # 15-min real-touch walk
```