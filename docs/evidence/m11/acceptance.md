# M11 acceptance: slice-of-life design and the ritual framework

Date: 2026-11-28. Device: Lenovo Idea Tab Pro (TB373FU), Android 16, Mali-G615,
serial TABLET_SERIAL. Engine: Godot 4.7.2. Branch: `release/1.0`.

## Acceptance bars (docs/ROADMAP-1.0.md M11) and where each is proven

|Bar|Proof|
|---|---|
|`docs/SLICE-OF-LIFE.md` committed and specific enough to implement without questions|The file ships the grammar, five sketched rituals, the soup pot in full (three states, three tactile steps, mistake reset, skip rule, persistence boundary vs the existing clock) and the exact log-line contract the gate greps|
|Choose, stir, ladle and mistake-reset work|`headless-day1-full.txt` (pick ok=1 -> stir n=1..3 -> done count=1) and `headless-day3-mistake-reset.txt` (pick ok=0 -> `RITUAL mistake -> reset phase=choose` -> still completed, count 3 not 4)|
|Skip unlocks after first completion|Day 1 open line carries `skip=0`; day 2 open line carries `skip=1` and one press logs `RITUAL skip` + `RITUAL done ... count=2` (`headless-day2-dayjump-skip.txt`)|
|Availability resets at the day boundary; relaunching on the same day does not reset it|Same-lane relaunch on day 1 boots `state=done_today count=1` (`headless-day1-relaunch-look.txt`); `--dayjump 1` boots `state=available day=2 count=1` (`headless-day2-dayjump-skip.txt`); the jumped day itself persists (`headless-day2-relaunch-look.txt` boots day=2 done_today count=2)|
|Journal note appears|`JOURNALTODAY harbor_soup=done_today count=N` at the journal rebuild in every done-day log|
|The world object changes|`RITPROP bowl/glow/worn` flips 0->1 at the finish (`headless-day1-full.txt`), reads bowl=0 worn=1 at a new-day boot, and 1 again after the next share|
|Count survives a relaunch|Every same-lane boot line carries the accumulated count (1 -> 2 -> 3 across the chain; save key `rituals` is additive, schema v2 unchanged)|
|Additive save key only|`save_service.gd` diff: one `rituals` dict + `ritual_state/can_do_ritual/do_ritual/ritual_count`; `scripts/test.sh` passes 16 cases incl. the M11 ones (`save-tests.txt`)|
|Gate exits 0; save md5 unchanged outside the test lane|**AD-HOC VERIFICATION PASSED, exit 0: 164 PASS / 0 FAIL** across all 25 checks (`docs/evidence/m11/gate-verify_adhoc.log`, sha256 `efe2406c33b6f002...`; check [25] extract in `gate-check25.txt`). All 19 [25] rows PASS on the tablet: fresh-day three-step do under real taps, same-day relaunch `done_today` with count kept, LOOK sheet close, mistake-reset still doable (count 1, not 2), dayjump reopen with `skip=1`, one-press skip to `count=2`, journal `done_today count=2`, zero script errors in the M11 legs. `save_player.json` and `.bak` md5-stable at `b651f589...` before the vault, after restore, and 25 s after the restore; every ritual probe ran `--lane m11r`. Battery 54% -> 47%, run clock 08:25-08:42 CST, single collector|

## What runs on the tablet (check [25], lane `m11r`, all taps on engine-reported coordinates)

1. `--ritwalk --fresh`: prompt staged at the pot (`AB ritwalk=1 ... verdict=prompt_visible`), boot state `available`, tap RITPROMPT -> open line, tap the chalked ingredient, three stir taps each at the freshly reported coordinate, ladle tap -> `RITUAL done ... count=1`.
2. Same lane relaunch (no `--fresh`): boots `done_today`, LOOK panel opens and offers no action, close button dismisses it (`RITUAL panel closed`).
3. Fresh lane, wrong pick: `pick ok=0` + `mistake -> reset`, then the right pick completes the day (count stays 1).
4. `--dayjump 1`: `DAYJUMP` then `available` again with `skip=1`; one skip press finishes the day (`count=2`); the FINISH pill retires Pell's line; the journal Today page reports `done_today count=2`.
5. A script-error scan over exactly these logs (`RITTEST`/ritual legs run after gate check [17]).

`prim_ab.sh` gained a `ritwalk` staging arm (self-verifying; `base` row unchanged) so the pot's frame bill can be attributed in a later perf pass.

## Verification commands

```
scripts/test.sh                      # SAVE TEST OK (16 cases)
scripts/validate.sh                  # VALIDATE OK (content + parse + headless boot)
python3 scripts/tools_selftest.py    # 26/26 PASS
DEVICE=TABLET_SERIAL scripts/verify_adhoc.sh   # 25 checks; see gate log
```