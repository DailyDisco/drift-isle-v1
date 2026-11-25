# Drift Isle 1.0: roadmap to a professional cozy slice-of-life game

Status: executable plan, written 2026-11-24 against `d2d8507` plus the uncommitted row 4 work.
Owner: the project owner. Executor: one local agent session per milestone.
Current milestone: **M0**.
Next after it passes: M1.

This file is the work order, not a vision document. Every milestone has a measurable exit, a
budget, and a stop rule. A local `/goal` executor reads this file and runs exactly one milestone.
When a milestone passes, change the `Current milestone` line to the next one and commit it in
the same commit as the milestone. That line is the handoff; do not keep state anywhere else.

## Why this plan exists

Drift Isle is already a working cozy exploration game: five regions, 125 hand-written
discoverables, 10 residents (five of them on the harbour), four traversal abilities, a day
cycle, a fog-of-war atlas, a versioned save, and a 17-check device gate that passes. The gap
to a professional release is no longer "more island". It is:

- **Ship engineering**: no release keystore, no CI, no save recovery, and no game-code tests
  outside the ad-hoc device harness (the tool self-test covers the measurement scripts only).
- **Feel**: no gamepad, no coyote time, no stick deadzone, the run threshold at 0.92, and
  second-finger taps likely dead.
- **Presentation**: no title screen, no pause menu, plain journal and atlas, 22 hardcoded UI
  literals, no localization, four wav files with no buses.
- **The genre layer**: 125 things to find and 10 people with multi-step stories, but no daily
  rhythm, no schedules, and two of the five regions have nobody in them. That is a
  collectathon. "Slice of life" needs a reason to come back tomorrow.
- **The release path**: store assets, privacy policy, content rating, closed test, production.

The plan is ordered by dependency, not by taste. Foundations first (clean baseline, save
integrity, strings, release plumbing), then feel, then craft, then the slice-of-life layer,
then the ship.

## 0. How to run a milestone

One milestone per `/goal`. Never two. Never start with a dirty tree.

Before touching anything, read:

1. `docs/ROADMAP-1.0.md` section 0, section 2, and your milestone's section. Read the rest
   only if your milestone names it. On a small context window, this is the whole plan you need.
2. `docs/AGENT-RULES.md` (commands, budgets, string rule, `PERF` contract).
3. `docs/STATUS.md` (what exists and is verified) and the milestone's named evidence.
4. For any content, art, audio or onboarding decision, `docs/DESIGN-1.0.md` (the experience
   bar). For art specifics, `docs/ART-DIRECTION.md`. For perf work, `docs/POLISH-REPORT.md`.

Paste block shape for Hermes, or pass the same text to omp as one argument
(`omp --goal "<text>"`). If your harness spells the command `/goals`, paste the same block;
only the command name changes:

```
/goal M4 of docs/ROADMAP-1.0.md: release engineering and CI.
verify: ./scripts/ci.sh exits 0; scripts/build_aab.sh refuses a missing keystore and produces an apksigner-verified AAB with a throwaway keystore.
constraints: standing rules in docs/ROADMAP-1.0.md section 2. No spending, accounts, publishing or pushes. No keystore in the repo.
boundaries: no gameplay, UI, art or content changes.
stop when: two failed corrections to the same issue, the tablet is unavailable for a required device check, or turn 20.
```

Session rules:

- Budget: 20 continuation turns, native where the harness supports it (`goals.max_turns` on
  Hermes, `--max-time` on omp). Report at turn 10 whether the milestone is still reachable.
- Every continuation turn produces an artifact: a diff, a measurement, a frame, a test
  result. Two consecutive turns without one: stop and write the handoff.
- End every milestone with: gate green, evidence written, one commit, `docs/STATUS.md`
  updated, and a handoff note (state, evidence, blockers, next step).
- One commit per milestone, unless the milestone names phase commits. Use the repo's existing
  message style: lowercase type, then what changed and why (`fix:`, `feat:`, `perf:`, `docs:`,
  `build:`).
- Stale claim found in a doc: fix the doc in the same commit, do not build on it.

## 1. The bar

"Professional, industry standard" is defined here as eight observable properties. A milestone
is not done because the code compiles; it is done when its line in this table is true with a
file path behind it.

| Dimension | Measured now | 1.0 bar | Milestone |
|---|---|---|---|
| Ships | 27 MB AAB, debug-signed; no keystore; no Console account | Signed AAB, Play internal then closed then production; installs and launches clean on a 4 GB tablet | M15, M16 |
| First five minutes | Cold start 10,448 ms; a knowledge-free 15-minute probe met zero residents | First frame under 3 s, `WORLD READY` under 10 s, first find under 60 s, first resident under 3 min, first daily ritual under 5 min | M13 |
| Frame contract | 60 median, 12.3% under 55 fps, min 48, 213,822 prims, 149 draws, 212.8 MB VRAM | Median >= 58, under-55 <= 5%, min >= 48 reported, prims <= 230k, VRAM < 250 MB, no 30-minute drift | M14 |
| Save integrity | Versioned JSON, autosave 0.5 s / 4 s, type-checked; direct write, no backup, no migration table, no tests | Power loss costs at most the autosave window; a truncated or corrupt file self-heals from backup; schema migrations tested; Android Auto Backup on | M1 |
| Input parity | Touch only. No gamepad. No deadzone, run at 0.92, no coyote, second-finger taps unproven | Touch, gamepad and keyboard through one router; every menu navigable with a pad; stick held plus second-finger tap works | M5, M6 |
| Readability | 5 settings; no title, pause or credits; plain journal and atlas; 22 hardcoded UI strings; no i18n | Title, pause and credits; contrast >= 4.5:1 day and night; three aspect ratios; every string keyed; EN and ES proven on device | M2, M3, M7, M8 |
| Slice of life | 125 finds, 10 residents (5 on the harbour, none on the moor or hollow) with multi-step stories but no schedules and no daily loop | 14 residents across five regions, 5 daily rituals with a shared grammar, dialogue that changes by day and quest step | M11, M12 |
| Craft floor | Cones for trees, faceted rocks, no character face or poses, 4 wav files, no buses, no footsteps | Layered trees, beveled rocks, a character with a face and 7 poses, 5 audio buses, music, footsteps, volume settings | M9, M10 |

## 2. Standing rules

Every milestone inherits these. They are not optional.

### 2.1 Save safety

The player save is `files/save_player.json` (`SaveService`, lane `player`). Test runs use
`--fresh --lane <name>` only.

Before any device work:

```sh
mkdir -p build/save-vault
adb -s TABLET_SERIAL exec-out run-as com.craftdigital.driftisle cat files/save_player.json \
  > build/save-vault/pre-<TAG>-save_player.json
md5 build/save-vault/pre-<TAG>-save_player.json
```

The md5 must read back unchanged at the end of the milestone. If it moves, restore the copy,
verify the md5, and report. Do not run the device harness while the tablet is being played by
hand. `verify_adhoc.sh` already rescues and repairs lanes; do not write a second harness.

### 2.2 Performance floor

Judged on a 15-minute session against the M0 baseline, per the amended acceptance in
`docs/POLISH-BRIEF.md`:

- fps median >= 58
- under-55 share <= 12.3% and not worse than baseline; a miss counts only if a second confirm
  session on the same build also misses
- primitives median <= 230k
- VRAM < 250 MB
- fps minimum is reported, not gated

The 1.0 ship bar is stricter (under-55 <= 5%, ship floor <= 8% with owner sign-off). Do not
apply the ship bar to intermediate milestones; apply the floor.

### 2.3 Scope discipline

- No new gameplay outside M11 and M12. No new regions, abilities or discoverables anywhere.
- No save-format break. Additive keys only, unless the milestone is M1 and the migration is
  tested.
- No paid assets, external packs, analytics, ads, accounts or network permissions.
- No pushing, publishing, spending, or creating store/console/billing accounts. Local commits
  only. The owner performs Console actions.
- Never edit `game/.godot/`, `game/android/build/`, `build/` by hand, or any keystore.
- Never commit a keystore, password or signing material.
- Pre-existing modified `docs/tablet-*.jpg` files stay untouched and uncommitted.

### 2.4 Evidence

- Device evidence goes under `docs/evidence/<milestone>/`. Frames are `.jpg`, text is
  `.txt`/`.csv`/`.log`. No `.mp4` (gitignored anyway).
- Every number in a report names the file it came from.
- A green gate that measured nothing is worse than a red one. If a check is skipped, say so.

### 2.5 Stop rules

- Stop if the tablet is unavailable for a required device check.
- Stop if the player save md5 changes and the restore fails.
- After two failed corrections to the same issue, revert that change, record it with numbers,
  and continue with the next item.
- Stop at turn 20 and write the handoff. Do not claim done without the milestone's acceptance
  evidence.

## 3. Owner decisions

The plan assumes the recommended default for each. Changing one changes the named milestones,
not the whole plan. None of these blocks M0 through M10.

| # | Decision | Recommended default | Impact if changed |
|---|---|---|---|
| D1 | Business model | Paid upfront, one price, no IAP, no ads | Free first region plus one unlock adds Play Billing, the `com.android.vending.BILLING` permission, a privacy-policy change, and a second build variant. It is the larger M15. |
| D2 | Release keystore | Owner creates it once, backs it up outside the repo, passes the path and passwords through environment variables | Without it, no uploadable AAB exists. M15 is blocked, everything before it is not. |
| D3 | Spanish | Ship EN and ES; agent drafts ES, owner reviews the flagged lines | Drop M3, keep M2. The game ships EN only. |
| D4 | Phones | Support phones in landscape (`screen/support_small=true` is already on) | Tablet-only means setting `support_small=false`, which cuts a large part of the Play audience. |
| D5 | Closed test | 12 testers opted in for 14 continuous days | Fewer than 12 or a broken streak resets the clock and delays production access. |
| D6 | Slice-of-life depth | 5 rituals, 14 residents, no farming, crafting or currency | The game remains a cozy collectathon with better presentation. This is the one decision that changes what genre the store listing claims. |

## 4. Dependency order

```mermaid
flowchart LR
  M0 --> M1
  M0 --> M2
  M2 --> M3
  M1 --> M4
  M0 --> M5
  M5 --> M6
  M6 --> M7
  M7 --> M8
  M0 --> M9
  M0 --> M10
  M1 --> M11
  M3 --> M11
  M11 --> M12
  M5 --> M13
  M12 --> M12b
  M12b --> M13
  M8 --> M14
  M13 --> M14
  M4 --> M15
  M14 --> M15
  M15 --> M16
```

M0 must land before any other milestone. M1, M2, M5, M9 and M10 can run in any order after
M0 if they are run in separate sessions on separate branches merged locally. In practice, run
them in number order; it keeps the tree and the docs coherent.

| Milestone | Closes | Device needed |
|---|---|---|
| M0 Baseline and reconciliation | A clean, measured starting point | yes |
| M1 Save integrity | Data loss on a kill or corrupt file | yes (recovery check) |
| M2 String extraction | Hardcoded player text | no |
| M3 Spanish | A second language, proven on device | yes |
| M4 Release engineering and CI | Unverifiable and unsigned builds | no |
| M5 Input router and touch feel | Deadzone, coyote, run threshold, second finger | yes |
| M6 Gamepad and menu navigation | No controller support | yes |
| M7 UI shell | No title, pause, credits or haptics | yes |
| M8 UI art and HUD memory | HUD VRAM, plain journal and atlas, layouts, contrast | yes |
| M9 Audio director | Four wav files with no buses or volume | yes |
| M10 Character and world shapes | Programmer art | yes |
| M11 Slice-of-life framework | No daily rhythm | yes |
| M12 People and rituals | Empty moor and hollow | yes |
| M12b Warmth pass | Non-collectible interactions, readable keepsakes, a gull, letters | yes |
| M13 Onboarding | A cold, unguided first five minutes | yes |
| M14 Performance and thermal | 12.3% under 55 fps, no soak | yes |
| M15 Store and closed test | No installable, signed, listed build | yes (plus owner) |
| M16 Production launch | Not shipped | yes (plus owner) |

---

# Milestones

## M0: Baseline, reconciliation, and the 1.0 contract

**Why.** The plan's numbers must come from one clean build. Row 4 is already measured and
committed as `a082016`, but later probes left in-flight work in the tree (`AGENTS.md`,
`game/scenes/world.gd`, `scripts/prim_ab.sh`, and new evidence folders). Reconcile that first,
then measure, so the baseline names one commit.

**Work.**

1. Confirm the plan of record is committed: `docs/ROADMAP-1.0.md` and `docs/DESIGN-1.0.md`
   are already at `2495010` and `4e9f740`. Commit any remaining in-flight work on the branch, or
   park it on its own branch with a note. Do not measure a dirty tree.
2. Save protocol (section 2.1).
3. Merge `gfx/harbor-first-five-minutes` into `main` locally. Create `release/1.0` from it.
   No push.
4. Row 4 is already measured and committed as `a082016`; do not redo it. Read
   `docs/QUESTIONS.md`, close any question the commits already answered with the decision, and
   make sure `docs/POLISH-REPORT.md` carries the numbers.
5. Run `./scripts/validate.sh`, `python3 scripts/tools_selftest.py`, and
   `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh`.
6. Write `docs/BASELINE-1.0.md` with: commit hash, APK and AAB sizes, cold start empty and
   restored, 15-minute session (median, under-55, min, prims, draws, VRAM), save md5, gate
   check count, and the current version code and name.
7. Set `Current milestone: **M1**` at the top of this file, then tag `m0-baseline`.

**Out of scope.** Any new feature, any art change, any doc rewrite.

**Acceptance.**

- [ ] `git status` clean except the pre-existing `docs/tablet-*.jpg`.
- [ ] `./scripts/validate.sh` prints `VALIDATE OK`.
- [ ] `python3 scripts/tools_selftest.py` prints 23/23.
- [ ] `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` exits 0 with 17 checks.
- [ ] `docs/BASELINE-1.0.md` contains every number above, each with its log path.
- [ ] `main`, `release/1.0` and tag `m0-baseline` exist locally.
- [ ] `docs/ROADMAP-1.0.md` and `docs/DESIGN-1.0.md` are tracked, and the roadmap's
      `Current milestone` line reads `M1`.
- [ ] Player save md5 unchanged.

**Stop rule.** If the in-flight work cannot be committed or parked inside the session, stop and
write the handoff. Do not measure a dirty tree and do not leave it dirty.

**Paste as `/goal`.**

```
/goal M0 of docs/ROADMAP-1.0.md: baseline, reconciliation, and the 1.0 contract.
verify: plan of record committed, git status clean, validate OK, tools_selftest 23/23, verify_adhoc EXIT=0, docs/BASELINE-1.0.md complete, Current milestone reads M1, tag m0-baseline, player save md5 unchanged.
constraints: docs/ROADMAP-1.0.md section 2. Local commits only. Do not push or publish.
boundaries: no features, no content, no art beyond deciding the in-flight row 4 work.
stop when: two failed corrections to the same issue, tablet unavailable, or turn 20.
```

---

## M1: Save integrity

**Why.** The save is written directly over the live file. A kill during a write truncates it,
and `load_game()` then starts fresh and loses the island. There is no backup, no migration
table, and no test. This is the first thing a professional release fixes, because it is the
one failure a player never forgives.

**Work.**

1. Atomic write: write `save_<lane>.json.tmp`, flush, close, then rename over the live file.
   Keep the previous good file as `save_<lane>.json.bak`.
2. Load: try the main file; on parse failure or type failure, try `.bak` and log
   `SAVE recovered from backup`. If both fail, move the bad file to
   `save_<lane>.corrupt.<timestamp>.json` and start fresh. Never silently delete.
3. Add an explicit `schema` integer (keep `v` readable for older builds) and a migration
   table. A newer schema than the build supports must refuse to load, keep the file, and say
   so in one log line.
4. Enable Android Auto Backup: `user_data_backup/allow=true` in `export_presets.cfg`.
   Document the 25 MB limit and why the save is far under it.
5. Headless tests: `game/tools/test_save.gd` plus `scripts/test.sh`. At least 10 cases:
   round trip of every key, unknown key ignored, missing key default, wrong type rejected,
   truncated JSON recovers from backup, both files corrupt quarantines and starts fresh,
   future schema refused, legacy `save.json` adopted only on the player lane, lane isolation,
   fog base64 round trip, position/time/day round trip, no `.tmp` left after success.
6. Add a device recovery check to `verify_adhoc.sh` (check 18) on the audit lane: truncate the
   lane save with `run-as`, relaunch, assert the backup recovery line, assert the player md5
   unchanged.
7. `docs/SAVE-FORMAT.md`: fields, guarantees, migration rules, what is deliberately not
   stored.

**Out of scope.** Cloud saves, Play Games Services, manual export UI, telemetry.

**Acceptance.**

- [ ] `./scripts/test.sh` exits 0 with >= 10 cases.
- [ ] `verify_adhoc.sh` exits 0 with 18 checks, including the recovery check.
- [ ] A deliberately truncated save recovers from `.bak` and logs it.
- [ ] Both corrupt: the file is preserved as `.corrupt.*`, the game starts fresh, no crash.
- [ ] `user_data_backup/allow=true` is in the preset and the built manifest reflects it.
- [ ] Player save md5 unchanged.
- [ ] `./scripts/validate.sh` still prints `VALIDATE OK`.

**Paste as `/goal`.**

```
/goal M1 of docs/ROADMAP-1.0.md: save integrity.
verify: ./scripts/test.sh exits 0 with >=10 cases, verify_adhoc EXIT=0 with the new recovery check, a truncated lane save recovers from backup, player save md5 unchanged.
constraints: docs/ROADMAP-1.0.md section 2. Test on a disposable lane only.
boundaries: no cloud saves, no export UI, no new gameplay.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M2: String extraction and the string guard

**Why.** Player-facing text lives in `island.gd` constants and 22 literals in `ui_layer.gd`.
That blocks localization and it is already a maintenance trap. Extract once, guard it
forever, and change no behaviour.

**Work.**

1. Create `game/content/i18n/strings.csv` with columns `keys,en`. Godot CSV translation, one
   row per key.
2. Key scheme: `disc.<id>.name|text`, `res.<id>.name|role|note`,
   `res.<id>.line.<n>` (every greeting line, 2 to 4 per resident),
   `res.<id>.step.<step_id>.ask.<n>|reply.<n>|keepsake`, `region.<id>.name|blurb`, `ui.*`,
   `hint.*`, `journal.*`, `atlas.*`, `settings.*`.
3. Replace every literal at its call site with `tr(KEY)`. Content constants may keep ids,
   numbers, conditions and colors; all prose moves. `role`, `keepsake` and the step asks and
   replies are prose too.
4. `validate_content.gd` gains a string guard with two halves:
   - key integrity: a missing key, an empty English value, a duplicate key, or a `tr()` key
     absent from the CSV fails.
   - no stray prose: after extraction, no string literal containing a space survives in
     `island.gd`'s content constants or in `ui_layer.gd`, except explicit `print` /
     `push_warning` / `push_error` lines and a short allowlist of non-player strings. This is
     what stops a half-extracted `island.gd` from passing, which a `ui_layer.gd`-only scan
     cannot see.
5. No visual change: compare the gate's day, night and journal frames against M0; identical
   within pixel noise.

**Out of scope.** Translation, language setting, font changes.

**Acceptance.**

- [ ] `./scripts/validate.sh` passes with the guard active.
- [ ] The CSV covers all 125 discoverables (name and text), all 10 residents (name, role
      where present, every greeting line, note, every step's ask and reply lines, keepsake),
      all 5 region names and blurbs, and every UI label.
- [ ] The guard fails when a key is removed from the CSV (demonstrate it once, then restore).
- [ ] The guard fails when one resident line is pasted back into `island.gd` (demonstrate it
      once, then restore). A `ui_layer.gd`-only scan must not be able to pass here.
- [ ] Day, night and journal frames from the gate match M0 within noise.
- [ ] Gate exits 0.

**Paste as `/goal`.**

```
/goal M2 of docs/ROADMAP-1.0.md: string extraction and the string guard.
verify: validate.sh passes with the key guard and the no-stray-prose guard over both island.gd and ui_layer.gd, every player-facing string is keyed, frames match M0 within noise, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. English output must not change.
boundaries: no translation, no language setting, no font changes.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M3: Spanish and locale switching

**Why.** A second language proves the string spine and widens the market at almost no runtime
cost. The owner reviews the idiomatic lines; the agent does the volume.

**Work.**

1. Add an `es` column to `strings.csv` and translate every row. Lines with wordplay, dialect
   or a pun get a `[REVIEW]` marker in the report and are listed for the owner.
2. Add the additive setting `language: system|en|es` in `SaveService.settings`, applied at
   boot and live. `set_setting` already rejects unknown keys; register it in `reset_settings`.
3. Font proof: verify the bundled font covers Spanish glyphs and the 1.3 text scale. If it
   does not, bundle a permissive-license font and record the decision in
   `docs/decisions.md`.
4. Device frames in ES at text scale 1.0 and 1.3: journal, atlas, settings, dialogue, toast.
   Check 1280x720 and 2944x1840 for clipping and overflow.
5. `docs/LOCALIZATION.md`: key scheme, adding a language, what is not translated (dev logs,
   ids).

**Out of scope.** Any other language, voice, right-to-left scripts.

**Acceptance.**

- [ ] ES renders in every panel on the tablet, no clipped or overflowing text at 1.3 scale.
- [ ] Language survives relaunch (log line `SETTINGS language=es`).
- [ ] `validate.sh` passes with both columns filled.
- [ ] `docs/LOCALIZATION.md` exists.
- [ ] Owner review list handed over (not a blocker).

**Paste as `/goal`.**

```
/goal M3 of docs/ROADMAP-1.0.md: Spanish and locale switching.
verify: every string row has ES, ES renders in all panels on device at 1.3 scale without clipping, language persists across relaunch, validate OK.
constraints: docs/ROADMAP-1.0.md section 2. Audit the translation; do not rewrite English.
boundaries: no third language, no RTL, no voice.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M4: Release engineering and CI

**Why.** There is no remote, no CI, no changelog, no version bump path, and no proof that the
release signing path works. This milestone makes the build reproducible and the checks
device-free, so a broken tree cannot look green.

**Work.**

1. `scripts/version.sh bump patch|minor|major`: update `version/code` and `version/name` in
   `game/export_presets.cfg`, prepend to `CHANGELOG.md`, print the new version.
2. `scripts/build_aab.sh`: require `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`,
   `..._USER`, `..._PASSWORD`. Missing keystore: exit 2 with the exact owner instructions,
   never call the output release. With a keystore: build, `apksigner verify --print-certs`,
   `zipalign -c -P 16 -v 4`, print SHA-256, refuse to label a debug-signed artifact release.
3. `scripts/ci.sh`, device-free: `validate.sh`, `tools_selftest.py`, `test.sh`, the headless
   boot stage, `check_frame.sh` on committed frames, and the string guard. Nonzero exit on
   any failure. This is the gate that runs on every change.
4. `.github/workflows/ci.yml` present and correct for when a remote exists; it must not be
   claimed as running while there is no remote. `docs/RELEASE.md` is the owner's checklist.
5. Prove the signing path with a throwaway keystore in `build/ci-keystore.jks` (gitignored).
   Never commit it.

**Out of scope.** Creating a remote, a Play account, or a real keystore. Store assets.

**Acceptance.**

- [ ] `./scripts/ci.sh` exits 0 on a clean tree and exits nonzero on a deliberately broken
      script.
- [ ] `./scripts/build_aab.sh` with no keystore exits 2 and prints the owner command.
- [ ] With the throwaway keystore it produces an AAB that `apksigner verify` accepts,
      `zipalign -c -P 16` passes, and the script prints the SHA-256.
- [ ] `CHANGELOG.md` exists and `version.sh bump` updates code and name.
- [ ] `docs/RELEASE.md` is complete enough for the owner to sign and upload.
- [ ] No keystore or password in git.

**Paste as `/goal`.**

```
/goal M4 of docs/ROADMAP-1.0.md: release engineering and CI.
verify: ./scripts/ci.sh green and red on a broken tree, build_aab.sh refuses a missing keystore and produces an apksigner-verified AAB with a throwaway keystore, docs/RELEASE.md complete.
constraints: docs/ROADMAP-1.0.md section 2. Throwaway keystore only, inside build/.
boundaries: no remote, no accounts, no real keystore, no publishing, no store assets.
stop when: two failed corrections or turn 20.
```

---

## M5: Input router and touch feel

**Why.** The audit measured no deadzone, run needing 92% stick deflection, no coyote time,
and a single pointer path that likely kills second-finger taps. Those are the numbers between
"works" and "feels good".

**Work.**

1. `game/scripts/input_router.gd` autoload: touch, keyboard and (later) gamepad map to named
   actions. Player, camera and UI consume actions, not raw events.
2. Touch tuning: radial deadzone 0.12 with output rescale, run threshold 0.75 or an explicit
   run toggle setting, coyote time 0.10 s, keep the 0.15 s jump buffer.
3. Second finger: prove or fix the path so a stick held on pointer 0 plus an action tap on
   pointer 1 fires. Do not fix the probe; fix the input path.
4. Remove the two STOP-filter touch sinks (top-right preview panel, 9 px stamina band) or make
   them pass-through.
5. Add `--input-trace` (debug builds): one line per action with pointer id, so a test can
   assert the two-pointer case.
6. Headless input-map test; add the two-pointer check to the device gate.

**Out of scope.** Gamepad, menu focus navigation, remapping UI.

**Acceptance.**

- [ ] Measured before/after table in `docs/POLISH-REPORT.md`: deadzone, run threshold,
      coyote, two-pointer `TALK press` on desktop and tablet.
- [ ] Stick held on pointer 0 plus tap on pointer 1 opens Talk, with the trace line.
- [ ] All touch targets still >= 48 dp after the sink removal.
- [ ] 15-minute session meets the perf floor.
- [ ] Gate exits 0.

**Paste as `/goal`.**

```
/goal M5 of docs/ROADMAP-1.0.md: input router and touch feel.
verify: before/after table for deadzone, run threshold, coyote and the two-pointer TALK press on desktop and tablet; gate EXIT=0; perf floor met.
constraints: docs/ROADMAP-1.0.md section 2. Fix the input path, not the probe.
boundaries: no gamepad, no menu focus, no remap UI.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M6: Gamepad and menu navigation

**Why.** `project.godot` has keyboard bindings and zero joypad references. A tablet game with
a USB or Bluetooth controller should work out of the box, and every menu should be navigable
without a finger.

**Work.**

1. InputMap entries for move, camera, jump/glide, run, interact/talk, journal, atlas,
   settings, back, confirm, pause. Radial deadzone 0.15 on both sticks.
2. Settings additions (additive): camera sensitivity, invert Y.
3. Focus navigation for journal, atlas, settings, dialogue and pause: `focus_neighbor_*`,
   a visible focus ring, D-pad or stick plus confirm/back.
4. On-screen prompts switch glyph family based on the last device used (touch or pad).
5. `--pad-demo` injects joypad motion and button events through the router, so desktop and
   tablet can prove every action without a human.

**Out of scope.** Remapping UI, haptics, controller-specific art.

**Acceptance.**

- [ ] Injected-event logs prove move, camera, jump, talk and full menu navigation on desktop
      and tablet.
- [ ] Focus ring screenshot in `docs/evidence/m6/`.
- [ ] Glyph switch proven by a log line naming the last device.
- [ ] Owner manual Bluetooth controller check listed (not a blocker for the gate).
- [ ] Gate exits 0.

**Paste as `/goal`.**

```
/goal M6 of docs/ROADMAP-1.0.md: gamepad and menu navigation.
verify: injected joypad events prove move, camera, jump, talk and every menu on desktop and tablet; focus ring frame; gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Additive settings only.
boundaries: no remap UI, no haptics, no controller art.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M7: UI shell (title, pause, credits, haptics)

**Why.** `main.tscn` boots straight into the world. There is no title screen, no pause, no
credits, and no quit path. A paid game that cannot be paused is not shippable.

**Work.**

1. `game/scenes/title.tscn` and script: Continue (if a save exists), New, Settings, Credits,
   Quit. Boot into the title, not the world.
2. New over an existing save requires an explicit confirmation. The save md5 must be unchanged
   if the player declines.
3. Pause panel: Resume, Journal, Atlas, Settings, Quit to title. Pauses the world clock and
   audio, and saves immediately.
4. Credits: engine, fonts, generated audio, no external assets.
5. Haptics setting and `Input.vibrate_handheld` on discovery, talk and pause, 20 to 40 ms.
6. `--skip-title` dev switch so existing probes keep working; update `audit_probe.sh` and
   `verify_adhoc.sh` to use it.

**Out of scope.** The HUD VRAM work, journal/atlas art, layouts, contrast (M8).

**Acceptance.**

- [ ] Title, pause and credits frames in `docs/evidence/m7/`.
- [ ] New over a save asks first; declining leaves the md5 unchanged.
- [ ] Pause saves; quitting to title and continuing resumes at the same position.
- [ ] Touch and pad both navigate every panel.
- [ ] Gate exits 0 with `--skip-title` wired into the harness.

**Paste as `/goal`.**

```
/goal M7 of docs/ROADMAP-1.0.md: UI shell, title, pause, credits, haptics.
verify: title/pause/credits frames, New-over-save confirmation with md5 unchanged on decline, pause saves, both input paths navigate, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Local commits only.
boundaries: no HUD VRAM work, no journal/atlas art, no layout pass.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M8: UI art, HUD memory, layouts, accessibility

**Why.** The HUD holds 132.8 MB of the 212.7 MB VRAM in use. The journal and atlas are
functional but plain. Layouts are unproven on phone aspect, and contrast has never been
sampled.

**Work.**

1. HUD VRAM: profile the textures the HUD holds. Downscale the atlas and journal parchment
   where the panel allows (1024 or 512), enable mipmaps, release panel textures when closed.
   Target HUD <= 40 MB and total < 250 MB.
2. Journal and atlas art per ART-DIRECTION pillar 8: parchment, ink lines, terrain silhouette,
   category icons, clear player marker, legible at text scale 1.3.
3. Contrast >= 4.5:1 for HUD, journal, atlas and dialogue text, sampled from day and night
   frames. Record the sampled values.
4. Layouts: 2944x1840, 1280x720 and 2400x1080 phone landscape. No clipping or overlap.
   Restore `wm size` after each.
5. Accessibility: colorblind-safe marker shapes (shape plus color), captions for sound cues
   that matter, hold/toggle run, UI scale, reduced motion covers camera and HUD animation.

**Out of scope.** New panels, new systems.

**Acceptance.**

- [ ] VRAM table before/after with the HUD share dropping to <= 40 MB.
- [ ] Contrast samples with frame paths, all >= 4.5:1.
- [ ] Three-aspect frame set with no clipping.
- [ ] Accessibility checklist with a frame or log per item.
- [ ] 15-minute session meets the perf floor; gate exits 0.

**Paste as `/goal`.**

```
/goal M8 of docs/ROADMAP-1.0.md: UI art, HUD memory, layouts, accessibility.
verify: HUD VRAM <=40MB and total <250MB, contrast >=4.5:1 sampled day and night, three-aspect frames without clipping, accessibility checklist, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Measure every look change against the perf floor.
boundaries: no new panels or systems.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M9: Audio director

**Why.** The game has four wav files and no buses, no volume control, no footsteps and no
music system. Audio is half of "cozy" and the cheapest remaining craft win.

**Work.**

1. `game/audio/default_bus_layout.tres`: Master, Music, Ambience, SFX, UI.
2. Settings: four sliders plus mute, persisted, applied live, additive keys.
3. Music: three procedural beds (day, dusk, night) generated by `gen_audio.py`, crossfaded by
   time of day. No paid assets.
4. Ambience: ocean, wind and pad by region and time; one-shots for gulls, fire, mill and the
   lighthouse.
5. Footsteps by surface (sand, grass, rock, wood, water); dialogue blip; UI click; discovery
   chime.
6. Ducking: music -6 dB during dialogue, restored after.
7. `scripts/audio_check.py`: peak and RMS on every generated file, fail above -1 dBFS or on
   silence. `AUDIO` log lines for bus volumes so a device run can assert them.

**Out of scope.** Voice acting, licensed music, positional audio beyond the existing 3D nodes.

**Acceptance.**

- [ ] Five buses visible in the settings and in the log.
- [ ] Four sliders persist across relaunch, with log proof.
- [ ] Day/night crossfade proven by `AUDIO` log lines, not by ear alone.
- [ ] `audio_check.py` green, no clipping.
- [ ] Gate exits 0; owner listening check listed.

**Paste as `/goal`.**

```
/goal M9 of docs/ROADMAP-1.0.md: audio director.
verify: five buses, four persisted sliders with log proof, day/night crossfade log, audio_check.py green with no clipping, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Procedural audio only, no paid assets.
boundaries: no voice, no licensed music.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M10: Character and world shapes

**Why.** Trees are cones, rocks are faceted primitives, and the player has a pivot and a cape.
This is the deferred ART-DIRECTION phases 2 and 3. It is the difference between "programmer
art" and "a game someone would screenshot".

**Work.**

1. Character: readable silhouette, simple face (eyes, brows), hair or hat, scarf or cloak,
   warm outfit, boots, palette colors. No giant anime eyes, no chibi proportions.
2. Poses: idle breathe, walk, run, jump, climb, glide, talk. Procedural animation on the
   existing pivot is acceptable if it reads at gameplay distance.
3. Trees: three species, layered trunk plus 2 to 3 canopy shells, per-instance height and
   color variation. Keep MultiMesh.
4. Rocks: beveled, three sizes. Hero props (boat, mill, lighthouse, dock, wreck) get a detail
   pass.
5. Eight before/after shots: harbour noon, harbour dusk, night, aerial day, moor, hollow,
   lake shore, peak.

**Out of scope.** New regions, new props that change gameplay, skeletal rigs, paid assets.

**Acceptance.**

- [ ] Before/after board with eight shots and frame paths.
- [ ] Character close-up with a readable face and rim light.
- [ ] Fps floor met, primitives <= 230k, draw calls reported.
- [ ] Gate exits 0.
- [ ] Owner judges the board (not a gate).

**Paste as `/goal`.**

```
/goal M10 of docs/ROADMAP-1.0.md: character and world shapes.
verify: eight-shot before/after board, character close-up with face and rim light, perf floor met, primitives <=230k, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2 and docs/ART-DIRECTION.md anti-goals. No paid assets.
boundaries: no new regions, no gameplay props, no skeletal rig.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M11: Slice-of-life design and the ritual framework

**Why.** This is the genre decision (D6). The game has 125 finds and 10 residents with
multi-step stories, but nothing to do on a given day after the story is done. A slice-of-life
game has a daily rhythm: a small thing worth doing today, someone who notices, and a world
that changes because you did it.

**Work.**

1. Write `docs/SLICE-OF-LIFE.md` against `docs/DESIGN-1.0.md`, one page of design:
   - Grammar: one daily action, one line of dialogue, one journal note, one persistent object
     in the world. Resets at dawn. No currency, no timers, no fail, no buffs.
   - Five rituals sketched: harbour soup pot, moor peat fire, hollow mill loaf, lake dusk
     count, peak observatory log.
   - One ritual specified in full, including the three states (available, done today, done
     before) and what the player sees in each.
   - What persists (count, keepsake, journal note) and what resets (availability).
2. Framework: `RitualService` (or an extension of `SaveService`) with
   `rituals: {id: {last_day, count}}`, `can_do(id)`, `do(id)`, one prompt, one line, one
   journal note, one world change. Additive save key, type-checked on load.
3. Implement the harbour ritual (Pell's soup pot) end to end on the tablet. Make it a
   three-step tactile process (choose, stir, ladle), skippable after the first time, and a
   mistake resets rather than punishes. Borrow the shape from Coffee Talk's brewing, not its
   ingredients.
4. Journal gains "Today on the island": available rituals, done ones, and the count.

**Out of scope.** The other four rituals, new residents, new regions.

**Acceptance.**

- [ ] `docs/SLICE-OF-LIFE.md` committed and specific enough to implement without questions.
- [ ] Harbour ritual works on day 1, is unavailable again on day 1, resets on day 2.
- [ ] The journal note appears, the world object changes, and the count survives a relaunch.
- [ ] Gate exits 0; save md5 unchanged outside the test lane.

**Paste as `/goal`.**

```
/goal M11 of docs/ROADMAP-1.0.md: slice-of-life design and the ritual framework.
verify: docs/SLICE-OF-LIFE.md committed, harbour ritual available/done/reset proven across two days, journal note and world change proven, count persists, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Additive save key only.
boundaries: one ritual, no new residents or regions.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M12: People and rituals across five regions

**Why.** Greydown Moor and Wren Hollow have nobody who lives in them, so two of the five regions
read as scenery. The other three regions already have people; this milestone finishes the map and
gives every region a daily reason to be there.

**Work.**

1. 14 residents total: keep the existing 10 (harbour 5, isle 1, lake 2, peak 2), add 2 on the
   moor and 2 in the hollow.
2. Each resident: the existing schema and validator bars (2 to 4 story steps opening at
   `at_start`, a keepsake, a gift where it fits, a journal note, standable ground in its own
   region), plus what is new here: 2 to 3 daily positions and a dialogue set that varies by the
   day bucket. Reuse `RESIDENTS`, `steps`, `quest` and `flags`; do not invent a second schema.
3. Four more rituals, one per region, on the M11 framework: moor peat fire, hollow mill loaf,
   lake dusk count, peak observatory log.
4. Dialogue varies by day bucket and quest step; the last line remains the journal note.
5. Validator rules: raise the resident minimum from 10 to 14, require at least one resident in
   each of `lake`, `peak`, `moor` and `hollow` (the current list only checks lake and peak),
   and add: positions are standable and in-region, every ritual id exists, every gift id exists,
   and at least one ritual is reachable without a gated ability.
6. Check every resident and ritual against the tone rules and the 1.0 boundary in
   `docs/DESIGN-1.0.md`. A ritual that is a chore, a streak or a currency is out.

**Out of scope.** New discoverables, new abilities, new regions, a fourth region, farming,
crafting, currency, seasons or a sleep meter (see `docs/DESIGN-1.0.md`).

**Acceptance.**

- [ ] 14 residents and 5 rituals, all validator-clean.
- [ ] Journal and atlas list every resident and ritual by region.
- [ ] A knowledge-free 15-minute probe meets at least 2 residents (baseline was 0).
- [ ] Save persists `met`, steps and ritual counts across relaunch.
- [ ] Gate exits 0; perf floor met.

**Paste as `/goal`.**

```
/goal M12 of docs/ROADMAP-1.0.md: people and rituals across five regions.
verify: 14 residents and 5 rituals validator-clean, journal/atlas list them, knowledge-free probe meets >=2 residents, save persists, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Reuse the existing resident and quest schemas.
boundaries: no new discoverables, abilities or regions.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M12b: The warmth pass

**Why.** M12 makes the island inhabited. This milestone makes it feel lived in: small
interactions that are not collectibles, keepsakes you can read, a gull that keeps you company,
and letters that arrive after a story step. It is separate so M12 fits inside one session.

**Work.**

1. Micro-interactions: three per region, 15 in total. Sit, lean, ring, feed, light. One
   prompt, one short line, no journal entry, no reward, no state beyond the animation and the
   line.
2. Keepsake provenance: one line per keepsake in the content table, shown when the shelf is
   inspected. The shelf already exists; this makes it readable.
3. A gull: one non-human companion at the harbour, follows at a distance, no feeding meter, no
   mechanics. It never blocks a prompt.
4. Letters: one letter per resident at the end of their story, delivered to the hut door and
   kept on the shelf. Ten letters, not thirty. Data-driven, through the M2 string table,
   additive save key.
5. Validator: every keepsake has a provenance line; every micro-interaction has standable
   ground and a region; every letter key exists.

**Out of scope.** New residents, new rituals, the old lighthouse community project, any new
system or currency.

**Acceptance.**

- [ ] 15 micro-interactions, three per region, each with a prompt and a line.
- [ ] The shelf inspect shows the provenance line for every keepsake.
- [ ] The gull appears at the harbour and follows without mechanics.
- [ ] A letter appears after a resident's story ends and survives a relaunch.
- [ ] Validator green; gate exits 0; perf floor met.

**Paste as `/goal`.**

```
/goal M12b of docs/ROADMAP-1.0.md: the warmth pass.
verify: 15 micro-interactions, shelf provenance for every keepsake, the gull, a letter after a completed step surviving relaunch, validator green, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Additive save keys only.
boundaries: no new residents or rituals, no lighthouse project, no new systems.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M13: Onboarding and the first five minutes

**Why.** A new player boots for 10.4 s into an island with no instruction, and a knowledge-free
scripted walk met nobody in 15 minutes. The first five minutes decide the review.

**Work.**

1. Arrival beat: spawn faces the dock and Maren; one visible goal (the unlit lighthouse); no
   text wall, no modal tutorial.
2. Diegetic hints: one at a time, fade on action, never block movement.
3. Instrument the funnel: `ONBOARD first_find=`, `ONBOARD first_resident=`,
   `ONBOARD first_ritual=`, each with seconds since `WORLD READY`.
4. Cold start: first frame under 3 s, `WORLD READY` under 10 s on an empty lane. If the world
   build is still slow, show a progress screen and move assembly off the blocking path. Never
   block the main thread for 5 s (ANR risk on touch).
5. Three knowledge-free scripted runs: walk forward and turn only, no teleports.

**Out of scope.** New content, new systems, difficulty or tutorial menus.

**Acceptance.**

- [ ] Three runs, median first resident <= 3 min and first ritual <= 5 min.
- [ ] First find <= 60 s in all three runs.
- [ ] Empty-lane cold start under 10 s, first frame under 3 s; no ANR in logcat.
- [ ] Gate exits 0; perf floor met.

**Paste as `/goal`.**

```
/goal M13 of docs/ROADMAP-1.0.md: onboarding and the first five minutes.
verify: three knowledge-free runs with first find <=60s, first resident <=3min, first ritual <=5min; empty-lane cold start <10s and first frame <3s; no ANR; gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. No teleports in the knowledge-free runs.
boundaries: no new content or systems, no tutorial menu.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M14: Performance, thermal, and the shipping frame contract

**Why.** The floor is met, the ship bar is not: 12.3% of samples under 55 fps, and the cause
is fill/shading at the waterline around Lantern Cove, not draw calls or primitives. A 30-minute
soak has never run.

**Work.**

1. Lantern Cove: test water overdraw and fill at the waterline. A/B `--wateroff`, lower
   render scale, foam cost, transparent sorting. Fix what the measurement names; if it cannot
   be fixed, document the number and the accepted floor.
2. 30-minute soak on a disposable lane: fps median and under-55 per 5-minute bucket, battery
   %/hour, `dumpsys thermalservice` status, no drift greater than 5 points between halves.
3. Two confirm sessions on the same build for any floor miss.
4. Final numbers table for the 1.0 claim, with the exact build hash.

**Out of scope.** New optimizations outside the measured cause; art changes.

**Acceptance.**

- [ ] Under-55 <= 5% (ship floor <= 8% only with owner sign-off and a second confirm).
- [ ] Median >= 58, min >= 48 reported, prims <= 230k, VRAM < 250 MB.
- [ ] Download under 200 MB.
- [ ] No thermal drift; battery and thermals logged.
- [ ] Gate exits 0.

**Paste as `/goal`.**

```
/goal M14 of docs/ROADMAP-1.0.md: performance, thermal, and the shipping frame contract.
verify: 30-minute soak with under-55 <=5% (or <=8% owner-approved and confirmed twice), median >=58, prims <=230k, VRAM <250MB, no thermal drift, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Two confirm sessions for any miss.
boundaries: no art changes, no unmeasured optimizations.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M15: Store assets, signed build, closed test

**Why.** Everything above is invisible if the game cannot be installed by a tester. This is
the only milestone that depends on owner actions (keystore, account, testers).

**Work.**

1. Owner actions, listed in `docs/RELEASE.md`: create and back up the release keystore outside
   the repo; create the Play Console account; complete identity verification; check the name
   "Drift Isle" for conflicts; recruit 12 testers.
2. Agent: version 1.0 / code >= 3, signed AAB, `apksigner verify --print-certs`,
   `zipalign -c -P 16`, `aapt2 dump badging` (no permissions), SHA-256. Run the Play
   pre-launch report and record it.
3. Assets: eight tablet screenshots plus four phone screenshots, 1024x500 feature graphic,
   512 icon, short and full description, `docs/store/privacy.html`, Data safety answers,
   content rating answers, tester kit with known issues and a feedback form, trailer script and
   capture.
4. Start the closed test: 12 testers opted in continuously for 14 days.

**Out of scope.** Production release, pricing changes after D1, paid promotion.

**Acceptance.**

- [ ] Signed AAB verified by `apksigner` and `zipalign`; no permissions in the manifest.
- [ ] Store kit complete under `docs/store/`.
- [ ] Closed test live with 12 testers and a 14-day clock started.
- [ ] Nothing published to production.

**Paste as `/goal`.**

```
/goal M15 of docs/ROADMAP-1.0.md: store assets, signed build, closed test.
verify: apksigner-verified AAB, zipalign 16KB pass, no permissions, store kit complete, closed test live with 12 testers.
constraints: docs/ROADMAP-1.0.md section 2. Owner performs Console and keystore actions; agent prepares and verifies.
boundaries: no production release, no spending, no paid promotion.
stop when: two failed corrections, owner access missing, or turn 20.
```

---

## M16: Production launch

**Why.** The closed test has run. This is triage, a staged rollout, and the post-launch plan.

**Work.**

1. Triage closed-test feedback. Fix only P0 and P1. Re-run the gate, the perf soak and the
   save recovery check after every fix.
2. Owner: grant production access, create the production release, staged rollout 10% then 50%
   then 100%.
3. Post-launch: watch Play vitals (ANR, crash rate, start time), respond to reviews, tag
   `v1.0.0`, finalize `CHANGELOG.md` and `docs/STATUS.md`.
4. Write `docs/POST-LAUNCH.md`: the patch policy, the next content candidate, and what was
   deliberately left out.

**Out of scope.** New content, a second platform, a sequel.

**Acceptance.**

- [ ] Production release live, staged to 100%.
- [ ] ANR and crash rate below Play's bad-behavior thresholds.
- [ ] `v1.0.0` tagged; docs final.
- [ ] Rollback plan written (previous AAB, save compatibility).

**Paste as `/goal`.**

```
/goal M16 of docs/ROADMAP-1.0.md: production launch.
verify: P0/P1 triage done, gate and soak green on the release build, production live and staged, v1.0.0 tagged, docs final.
constraints: docs/ROADMAP-1.0.md section 2. Owner performs Console actions.
boundaries: no new content, no second platform.
stop when: two failed corrections, owner access missing, or turn 20.
```

---

## 5. Cut list, in order

If the schedule slips, cut from the top. Do not cut the bottom.

1. Trailer and feature graphic polish (keep a static screenshot set).
2. Haptics and credits.
3. Phone-specific layout tuning (keep the 2400x1080 smoke check; drop the bespoke layout).
4. Spanish (keep M2's string spine so a later language is cheap).
5. The warmth pass (M12b). It is warmth, not a ship blocker.
6. Residents from 14 to 10 (keep at least one per region), rituals from 5 to 3.
7. The peak ritual and the observatory log.
8. Camera sensitivity and invert Y settings.

Never cut: M0, M1, M4, M13, M14, M15. Those are the difference between a demo and a product.

## 6. Definition of done for 1.0

A single page the owner can check without reading the whole roadmap:

- [ ] A signed AAB installs on a clean 4 GB Android tablet from the Play closed test.
- [ ] Cold start: first frame under 3 s, world ready under 10 s, no ANR on a cold first run.
- [ ] First five minutes: a player who reads nothing finds something, meets someone, and does
      one daily ritual.
- [ ] 30-minute session: median >= 58 fps, under-55 <= 5% (or <= 8% signed off), no thermal
      drift, VRAM < 250 MB, download < 200 MB.
- [ ] Save: kill during a write, relaunch, at most the last autosave window is lost; corrupt
      file recovers from backup; reinstall restores via Android Auto Backup.
- [ ] Input: touch, gamepad and keyboard all reach every action and every menu; stick held
      plus second-finger tap works.
- [ ] Text: every player string keyed; EN and ES render without clipping at the largest text
      size; contrast >= 4.5:1 day and night.
- [ ] World: 14 residents across five regions, 5 daily rituals, dialogue that changes by day
      and quest step.
- [ ] Craft: character has a face and poses; hero props are not naked primitives; five audio
      buses with persisted volume sliders.
- [ ] Ops: `./scripts/ci.sh` green on the release commit; gate exits 0; `docs/STATUS.md` and
      `CHANGELOG.md` current; `v1.0.0` tagged.
