# Drift Isle 1.0: roadmap to a professional cozy slice-of-life game

Status: executable plan, reconciled with the November 25 polish close-out (`docs/STATUS.md`).
Owner: the project owner. Executor: one local agent session per milestone.
Current milestone: **M14e**.

This file is the work order, not a vision document. Every milestone has a measurable exit, a
budget, and a stop rule. A local `/goal` executor reads this file and runs exactly one milestone.
When a milestone passes, change the `Current milestone` line to the next one and commit it in
the same commit as the milestone. That line is the handoff; do not keep state anywhere else.

## Why this plan exists

Drift Isle is already a working cozy exploration game: five regions, 125 hand-written
discoverables, 10 residents (five of them on the harbour), four traversal abilities, a day
cycle, a fog-of-war atlas, a versioned save, and a 19-check device gate (last recorded 94 PASS). The gap
to a professional release is no longer "more island". It is:

- **Ship engineering**: no release keystore, no CI, no save recovery, and no game-code tests
  outside the ad-hoc device harness (the tool self-test covers the measurement scripts only).
- **Feel**: touch tuning, gamepad and glyph switching have shipped. Direct two-finger Talk
  proof and real controller pairing remain unverified.
- **Presentation**: compact HUD and parchment panels have shipped. No title or pause, player
  text is embedded in scripts, and four WAV files share the default audio bus.
- **The genre layer**: 125 things to find and 10 people with multi-step stories, but no daily
  rhythm, no schedules, and two of the five regions have nobody in them. That is a
  collectathon. "Slice of life" needs a reason to come back tomorrow.
- **The release path**: store assets, privacy policy, content rating, closed test, production.

The plan is ordered by dependency, not by taste. Foundations first (clean baseline, save
integrity, strings, release plumbing), then feel, then craft, then the slice-of-life layer,
then the ship.

## 0. How to run a milestone

One milestone per `/goal`. Never two. Start work only on a clean checkout of the intended branch.

Before touching anything, read:

1. `docs/ROADMAP-1.0.md` section 0, section 2, and your milestone's section. Read the rest
   only if your milestone names it. On a small context window, this is the whole plan you need.
2. `docs/AGENT-RULES.md` (commands, budgets, string rule, `PERF` contract).
3. `docs/STATUS.md` (what exists and is verified) and the milestone's named evidence.
4. For any content, art, audio or onboarding decision, `docs/DESIGN-1.0.md` (the experience
   bar). For art specifics, `docs/ART-DIRECTION.md`. For perf work, `docs/POLISH-REPORT.md`.

If older briefs disagree, use this roadmap's standing rules and the latest owner amendment.

In the Hermes terminal, paste the entire milestone block below as one message, then press
Enter. The labeled lines are a native goal contract, not separate messages. For omp, pass a
single objective to `omp --goal` and explicitly reference the milestone's full acceptance
and section 2; see `PLAN.md` for M0.

Session rules:

- Budget: stop at 20 continuation turns. Report at turn 10 whether the milestone is still
  reachable. Hermes auto-pauses at the configured `goals.max_turns`; if that is higher, the
  20-turn project cap is tracked by the executor. In omp, `--max-time` caps elapsed time, not turns.
- Every continuation turn produces an artifact: a diff, a measurement, a frame, or a test
  result. Two consecutive turns without one: stop and write the handoff.
- End every milestone with its applicable gates green, evidence written, one commit,
  `docs/STATUS.md` updated, and a handoff note (state, evidence, blockers, next step).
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
| Ships | Debug-signed AAB path; no upload key or Console account | Signed AAB, internal then closed testing, then production; clean install and launch on a supported 4 GB tablet | M15, M16 |
| First five minutes | Empty-lane `WORLD READY` 7,702 ms; later harbour probe met Maren, full funnel unmeasured | First frame under 3 s, `WORLD READY` under 10 s, first find under 60 s, first resident under 3 min, first daily ritual under 5 min | M13 |
| Frame contract | Polish close-out: 59 median fps, 27.0-36.3% under 55, 139k-163k median prims, 199.3 MB max VRAM | Median >= 58, median prims <= 230k, VRAM < 250 MB, sustained in a 30-minute soak; low-fps stats report-only | M14 |
| Save integrity | Versioned JSON, autosave 0.5 s / 4 s, type-checked; direct write, no backup, no migration table, no tests | Power loss costs at most the autosave window; a truncated or corrupt file self-heals from backup; schema migrations tested; Android Auto Backup on | M1 |
| Input parity | Touch, keyboard and injected gamepad paths shipped; two-finger Talk proven (M5, gate [13b]); M6 padtest covers every panel plus camera settings on desktop and tablet; physical Bluetooth walkthrough pending M15 | Touch, gamepad and keyboard reach every relevant action and menu; stick held plus second-finger Talk works | M5, M6, M7 |
| Readability | Five settings, parchment journal and atlas, no title/pause/credits or localization | Title, pause and credits; contrast >= 4.5:1 day and night; three aspect ratios; every string keyed; EN and ES proven on device unless D3 drops ES | M2, M3, M7, M8 |
| Slice of life | 125 finds, 10 residents (5 on the harbour, none on the moor or hollow) with multi-step stories but no schedules and no daily loop | 14 residents across five regions, 5 daily rituals with a shared grammar, dialogue that changes by day and quest step | M11, M12 |
| Craft floor | Layered canopy and comparison board shipped; character, props and audio still need finishing | Layered trees, beveled rocks, a readable character with 7 poses, 5 audio buses, music, footsteps, volume settings | M9, M10 |

## 2. Standing rules

Every milestone inherits these. They are not optional.

### 2.1 Save safety

The player save is `files/save_player.json` (`SaveService`, lane `player`); preserve any
legacy `files/save.json` too. M1 adds recovery files to this invariant. Use named disposable
lanes for probe launches: `--fresh --lane <name>` to seed and `--lane <name>` to restore.
The existing gate's clean-install check runs after `pm clear`, with the real saves already
rescued off device. Never probe against a live player save.

Before any device work, confirm the tablet is idle and the app is stopped. The device gate
runs `pm clear`. Independently copy each existing protected save out with
`adb -s TABLET_SERIAL exec-out run-as com.craftdigital.driftisle cat files/<file>` into a unique
ignored directory under `build/save-vault/`. Check command success, nonempty copies, and
matching local and on-device full MD5s. Distinguish absence from a failed read. If any
expected copy cannot be verified, stop before the gate.

Re-check each file's full MD5 (or absence) after the gate and at milestone close. If a save
changed, stop the app, restore the verified copy and check again before any launch. Never
commit save contents. Reuse the existing device harness; do not run concurrent device work.

### 2.2 Performance floor

Use a 15-minute session for changes that call for a perf check, measured against M0 on the
same device and route, with the same settings and a complete sample log. The November 25
amendment in `docs/POLISH-BRIEF.md` sets the hard gates:

- fps median >= 58
- primitives median <= 230k
- VRAM < 250 MB

Report fps p5, minimum, under-55 share, and draw median/max; none is a gate. Report ranges
over repeated runs. The cause of the low-fps readings is still open. M14 adds a sustained
release soak; it does not reinstate the withdrawn targets.

### 2.3 Scope discipline

- New gameplay only in M11/M12, plus the explicitly limited warmth interactions in M12b.
- No save-format break. Additive keys only, unless the milestone is M1 and the migration is
  tested.
- No paid assets, external packs, analytics, ads, accounts or network permissions.
- No pushing, publishing, spending, or creating store/console/billing accounts. Local commits
  only. The owner performs Console actions.
- Never edit `game/.godot/`, `game/android/build/`, `build/` by hand, or any keystore.
- Never commit a keystore, password or signing material.
- Leave unrelated changes alone. Keep new player-facing text in M2's catalog; if Spanish is
  selected, fill both locales and check changed UI at the largest text size.

### 2.4 Evidence

- Device evidence goes under `docs/evidence/<milestone>/`. Frames are `.jpg`, text is
  `.txt`/`.csv`/`.log`. No `.mp4` (gitignored anyway).
- Every number in a report names the file it came from.
- A green gate that measured nothing is worse than a red one. If a check is skipped, say so.

### 2.5 Stop rules

- Stop if the tablet is unavailable for a required device check.
- Stop if the player save md5 changes and the restore fails.
- After two failed corrections to the same issue, revert only your failed change if safe,
  record the evidence, and stop the milestone without advancing its state.
- Stop at turn 20 and write the handoff. Do not claim done without the milestone's acceptance
  evidence.

## 3. Owner decisions

The plan assumes the recommended defaults. Record an owner's deviation and reconcile the
affected acceptance and dependencies before running them. None of these decisions blocks M0.

| # | Decision | Recommended default | Impact if changed |
|---|---|---|---|
| D1 | Business model | **Decided 2026-11-29: 1.0 is free and complete.** All five regions, 14 residents, 5 rituals and the letters ship free. Anything added after 1.0 is sold as its own paid release (new regions or a new island); fixes and polish to shipped content stay free. | A paid pack adds Play Billing, internet, a Data safety change and a rating resubmission on that release, and may not lock anything 1.0 gave away |
| D2 | Upload keystore | Owner creates and backs it up outside the repo, passes the path and passwords through environment variables | Without it, M15 cannot produce an uploadable AAB. |
| D3 | Spanish | Ship EN and ES; agent drafts ES, owner reviews the flagged lines | Skip M3 and its ES checks, keep M2. The game ships EN only. |
| D4 | Phones | Support phones in landscape (`screen/support_small=true` is already on) | Tablet-only requires explicitly updating the supported-device and store-asset checklist. |
| D5 | Closed test | 12 testers opted in for 14 continuous days | Project policy, also a [Play requirement for qualifying new personal accounts](https://support.google.com/googleplay/android-developer/answer/14151465). Confirm eligibility in Console before M16. |
| D6 | Slice-of-life depth | 5 rituals, 14 residents, no farming, crafting or currency | Dropping the daily layer changes the genre; a full life-sim is a different plan. Re-scope M11-M13 and the store claims before proceeding. |

## 4. Dependency order

```mermaid
flowchart LR
  M0 --> M1
  M0 --> M2
  M2 --> M3
  M1 --> M4
  M2 --> M4
  M2 --> M7
  M2 --> M9
  M0 --> M5
  M5 --> M6
  M6 --> M7
  M7 --> M8
  M8 --> M10b
  M10b --> M11
  M0 --> M9
  M0 --> M10
  M1 --> M11
  M2 --> M11
  M11 --> M12
  M5 --> M13
  M7 --> M13
  M12 --> M13
  M12 --> M12b
  M12b -. if included .-> M13
  M8 --> M14
  M9 --> M14
  M10 --> M14
  M13 --> M14
  M4 --> M15
  M14 --> M14b
  M14b --> M14c
  M14c --> M14d
  M14d --> M14e
  M14e --> M15
  M15 --> M16
```

M0 must land before any other milestone. Run in number order on `release/1.0`; the graph
shows prerequisites, not permission to run concurrent goals. If the owner drops M3 or M12b,
record the decision before advancing past it. M13 requires M12, not the optional warmth pass.

| Milestone | Closes | Device needed |
|---|---|---|
| M0 Baseline and reconciliation | A clean, measured starting point | yes |
| M1 Save integrity | Data loss on a kill or corrupt file | yes (recovery check) |
| M2 String extraction | Hardcoded player text | yes (English parity frames) |
| M3 Spanish | A second language, proven on device | yes |
| M4 Release engineering and CI | Unverifiable and unsigned builds | no |
| M5 Touch verification | Direct two-finger Talk proof | yes |
| M6 Controller release checks | Physical pairing and remaining navigation gaps | yes |
| M7 UI shell | No title, pause, credits or haptics | yes |
| M8 UI accessibility | Verify shipped UI; close layout and accessibility gaps | yes |
| M9 Audio director | Four wav files with no buses or volume | yes |
| M10 Character and world shapes | Programmer art | yes |
| M10b HUD rebuild | HUD reads as chrome over pastel art | yes |
| M11 Slice-of-life framework | No daily rhythm | yes |
| M12 People and rituals | Empty moor and hollow | yes |
| M12b Warmth pass | Non-collectible interactions, readable keepsakes, a gull, letters | yes |
| M13 Onboarding | A cold, unguided first five minutes | yes |
| M14 Performance and thermal | 12.3% under 55 fps, no soak | yes |
| M14b Graphics I: water, terrain, foliage | Bare billiard-table ground, square water lattice, neon shrub spheres | yes |
| M14c Graphics II: landmarks and characters | Naked box buildings, mannequin residents | yes |
| M14d Sky and UI polish | Faceted cloud blobs, overlapping buttons, clipped journal text | yes |
| M14e Three visible defects | Grey contact slabs, a vertical sky streak, a gull lying flat | yes |
| M15 Store and closed test | No installable, signed, listed build | yes (plus owner) |
| M16 Production launch | Not shipped | yes (plus owner) |

---

# Milestones

## M0: Baseline, reconciliation, and the 1.0 contract

**Why.** Establish a clean, measured starting point for the current build. The previous
polish pass is closed with report, board, and gate evidence. Do not redo row 4 or the
shipped control and HUD work.

**Work.**

1. Confirm the three plan files are committed, `Current milestone` is `M0`, the source branch
   `gfx/harbor-first-five-minutes` is clean, and the tablet is available and idle. If there are
   unrelated changes, stop and report them; never commit, stash, or discard them.
2. Protect the saves (section 2.1). Fast-forward `main` locally from the source branch and
   start `release/1.0` there. Stop on divergence rather than merging or rewriting history.
   On resume, reuse the correct release branch. Record the exact clean gameplay commit.
3. Run `./scripts/validate.sh`, `python3 scripts/tools_selftest.py`, and
   `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh`. Archive stdout and fixed-state day, night
   and journal reference frames under `docs/evidence/m0/`. Archive the gate's tracked-image
   captures and return only those generated tracked images to the measured revision before
   the audit probes.
4. Build and size the debug AAB with `./scripts/build_aab.sh`; do not sign for Play. On
   the gate's installed APK, use `audit_probe.sh store` and `audit_probe.sh session` with
   `OUT` under `docs/evidence/m0/` and a disposable `LANE`. Prove restored cold start
   actually loaded a saved lane, `WORLD READY` is present, and the session log covers the
   full 15 minutes (roughly 450 `PERF` samples at the 2-second cadence).
5. Write `docs/BASELINE-1.0.md`: measured commit, version, APK and AAB sizes, fresh and
   restored cold start, 15-minute fps median/p5/min/under-55, primitive median, draw
   median/max, max VRAM, gate counts and safety checks. Cite a log path for each metric;
   distinguish the build commit from the evidence commit. Recheck saves, clear test args,
   and restore the tablet's original display and power settings.
6. Update `docs/STATUS.md` and `Current milestone: **M1**`, commit M0 evidence and docs on
   `release/1.0`, then tag that completed commit `m0-baseline`.

**Out of scope.** Any new feature, any art change, any doc rewrite.

**Acceptance.**

- [x] `git status` clean; no unrelated changes touched.
- [x] `./scripts/validate.sh` prints `VALIDATE OK`.
- [x] `python3 scripts/tools_selftest.py` prints 23/23.
- [x] `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` exits 0 with all 17 sections run and zero failures.
- [x] `docs/BASELINE-1.0.md` contains every number above, each with its log path.
- [x] `main`, `release/1.0` and tag `m0-baseline` exist locally.
- [x] `docs/ROADMAP-1.0.md` and `docs/DESIGN-1.0.md` are tracked, and the roadmap's
      `Current milestone` line reads `M1`.
- [x] Player and legacy save MD5s or recorded absence unchanged.

**Stop rule.** Stop on a dirty checkout, unavailable tablet, failed save verification or
an incomplete measurement. Report the blocker and keep `Current milestone` at M0.

**Paste as `/goal`.**

```
/goal Execute M0 only. Read PLAN.md and docs/ROADMAP-1.0.md sections 0, 2 and M0 before acting.
verify: All M0 acceptance items pass, including the fresh device gate, baseline with log paths, unchanged player saves, M1 state and m0-baseline tag.
constraints: Local commits only. Protect player saves before the gate. No pushing, publishing or spending.
boundaries: Baseline and documentation only. No gameplay, content or art changes; leave unrelated edits alone.
stop when: Dirty checkout, tablet unavailable or in use, save safety unverified, two failed corrections, or 20 continuation turns. Do not start M1.
```

---

## M1: Save integrity

**Why.** The save is written directly over the live file. A kill during a write truncates it,
and `load_game()` then starts fresh and loses the island. There is no backup, no migration
table, and no test. This is the first thing a professional release fixes, because it is the
one failure a player never forgives.

**Work.**

1. Write and validate a same-directory temporary save, flush and close it, then use an atomic
   replacement of the live file. Keep the previous known-good save as `.bak`; never rotate
   a corrupt payload over a valid backup or remove the live file before replacement.
2. On malformed data, try `.bak` and log `SAVE recovered from backup`. Restore the recovered
   contents to the live lane. If neither copy works, preserve each bad file in quarantine;
   start fresh only if neither file contains an unsupported future schema.
3. Add an explicit `schema` integer and a migration table for legacy saves. Refuse a newer
   schema with a clear message and disable all writes and backup rotation for that lane.
   Prove that a subsequent autosave attempt preserves bytes.
4. Enable Android Auto Backup: `user_data_backup/allow=true` in `export_presets.cfg`.
   Document the 25 MB limit and why the save is far under it.
5. Headless tests: `game/tools/test_save.gd` plus `scripts/test.sh`. At least 10 cases:
   round trip of every key, unknown key ignored, missing key default, wrong type rejected,
   truncated JSON recovers from backup, both files corrupt quarantines and starts fresh,
   future schema refused and not overwritten, legacy accepted only on the player lane, lane isolation,
   fog base64 round trip, position/time/day round trip, no `.tmp` left after success.
6. Extend `verify_adhoc.sh` save rescue around `pm clear` to protect the player `.bak` and
   quarantined saves, including absence and the delayed MD5 recheck. Add check 18: create a
   known-good backup in a disposable lane, truncate that lane's live file, relaunch and
   assert restored progress and the recovery line, not the log line alone.
7. `docs/SAVE-FORMAT.md`: fields, guarantees, migration rules, what is deliberately not
   stored.

**Out of scope.** Cloud saves, Play Games Services, manual export UI, telemetry.

**Acceptance.**

- [x] `./scripts/test.sh` exits 0 with >= 10 cases.
- [x] `verify_adhoc.sh` exits 0 with 18 checks, including the recovery check.
- [x] A deliberately truncated save recovers from `.bak` and logs it.
- [x] Both corrupt: the file is preserved as `.corrupt.*`, the game starts fresh, no crash.
- [x] Auto Backup is enabled in the built manifest; M15 tests restore on a throwaway profile.
- [x] Player save, legacy file and recovery files (or their absence) survive the gate unchanged.
- [x] `./scripts/validate.sh` still prints `VALIDATE OK`.

**Paste as `/goal`.**

```
/goal M1 of docs/ROADMAP-1.0.md: save integrity.
verify: At least 10 save cases pass including future-schema write refusal; device check 18 recovers actual progress from a truncated lane; all protected player files unchanged.
constraints: docs/ROADMAP-1.0.md section 2. Test on a disposable lane only.
boundaries: no cloud saves, no export UI, no new gameplay.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M2: String extraction and the string guard

**Why.** Player-facing prose is embedded in the island data, UI and world scripts. Extract
once, guard it and preserve the English output.

**Work.**

1. Create `game/content/i18n/strings.csv` with columns `keys,en`, one row per key. Register
   the imported English translation and use English as the fallback.
2. Key scheme: `disc.<id>.name|text`, `res.<id>.name|role|note`,
   `res.<id>.line.<n>` (every greeting line, 2 to 4 per resident),
   `res.<id>.step.<step_id>.ask.<n>|reply.<n>|keepsake`, `region.<id>.name|blurb`, `ui.*`,
   `hint.*`, `journal.*`, `atlas.*`, `settings.*`.
3. Replace prose with stable keys and resolve them at display time with `tr(KEY)`.
   Include labels, one-word actions, formatted strings, toasts, world hints and dialogue.
   Content constants keep IDs, numbers, conditions and colors.
4. `validate_content.gd` gains a string guard with two halves:
   - Key integrity: fail on duplicates, blank required-locale values or unknown key
     references, including the keys held in content data.
   - No stray prose: guard player-facing strings in `island.gd`, `ui_layer.gd`, `world.gd`
     and any additional player-facing sources, with a short allowlist for dev-only strings.
     Do not exempt one-word labels or treat a space heuristic as proof of full coverage.
5. No visual change: compare the gate's day, night and journal frames against M0; identical
   within pixel noise.

**Out of scope.** Translation, language setting, font changes.

**Acceptance.**

- [ ] `./scripts/validate.sh` passes with the guard active.
- [ ] The CSV covers all 125 discoverables (name and text), all 10 residents (name, role
      where present, every greeting line, note, every step's ask and reply lines, keepsake),
      all 5 region names and blurbs, and every UI label, toast and world hint.
- [ ] Removing a catalog key or reintroducing raw player text in content, UI or world fails
      validation; restore the deliberate mutations after checking.
- [ ] Day, night and journal frames match M0 at the same camera, clock and save state.
- [ ] Gate exits 0.

**Paste as `/goal`.**

```
/goal M2 of docs/ROADMAP-1.0.md: string extraction and the string guard.
verify: validate.sh proves catalog and source coverage; English matches the M0 reference states; device gate exits 0.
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
2. Add the additive setting `language: system|en|es` in `SaveService.settings` and its
   defaults. Apply it before first paint; refresh already-visible UI on a live switch.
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
2. Replace the current debug-only AAB path with a Godot release export using
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `..._USER` and `..._PASSWORD`. Missing credentials:
   exit 2 with owner instructions. Reject failed exports and unexpected signing certificates.
   Validate the AAB with `bundletool validate`, verify its JAR signature with `jarsigner`,
   compare the signer to the intended upload certificate and record SHA-256. On APKs
   generated from that exact bundle use `apksigner verify --print-certs` and
   `zipalign -c -P 16 -v 4`. Check bundle and native-library 16 KB compatibility per
   [Android guidance](https://developer.android.com/guide/practices/page-sizes).
3. After M1 and M2, wire `scripts/ci.sh` to run `validate.sh` (boot and string guard),
   `tools_selftest.py`, `test.sh`, and `check_frame.sh` on committed frames. No ADB.
4. `.github/workflows/ci.yml` present and correct for when a remote exists; it must not be
   claimed as running while there is no remote. `docs/RELEASE.md` is the owner's checklist.
5. Prove the signing path with a throwaway keystore in `build/ci-keystore.jks` (gitignored).
   Never commit it.

**Out of scope.** Creating a remote, a Play account, or a real keystore. Store assets.

**Acceptance.**

- [x] `./scripts/ci.sh` exits 0 on a clean tree and exits nonzero on a deliberately broken
      script.
- [x] `./scripts/build_aab.sh` with no keystore exits 2 and prints the owner command.
- [x] Throwaway key produces a validated AAB with matching certificate and SHA-256; its
      generated APKs pass signature and alignment verification.
- [x] `CHANGELOG.md` exists and `version.sh bump` updates code and name.
- [x] `docs/RELEASE.md` is complete enough for the owner to sign and upload.
- [x] No keystore or password in git.

**Paste as `/goal`.**

```
/goal M4 of docs/ROADMAP-1.0.md: release engineering and CI.
verify: ci.sh passes on clean source and rejects a broken script; build_aab.sh fails without credentials and verifies the throwaway-signed bundle and generated APKs; release checklist complete.
constraints: docs/ROADMAP-1.0.md section 2. Throwaway keystore only, inside build/.
boundaries: no remote, no accounts, no real keystore, no publishing, no store assets.
stop when: two failed corrections or turn 20.
```

---

## M5: Touch verification and remaining input gaps

**Why.** The 0.12 rescaled deadzone, 0.75 run threshold, 0.10 s coyote time and second-finger
jump shipped. The earlier device injector could not stage a resident for a direct held-stick
Talk check (`POLISH-REPORT.md`, Phase 3). Prove that path rather than rebuilding input.

**Work.**

1. Reuse `scripts/touch2_p3_run.sh` and `scripts/feeltest_run.sh`. Stage a resident on a
   disposable lane; hold movement on pointer 0 and press Talk on pointer 1.
2. Check walking plus camera drag and reproduce any blocked touch area on the shipped HUD.
   Preserve the current tuning and gamepad path. Fix only a demonstrated gap.
3. Add the two-pointer Talk case to the existing verification flow. Record the dialogue
   outcome, not just an input event.

**Out of scope.** Rebuilding the input stack, remapping, new controller features.

**Acceptance.**

- [ ] Held stick plus second-finger Talk opens dialogue on desktop and tablet.
- [ ] Walk/look and second-finger jump still work; touch targets remain >= 48 dp.
- [ ] Device gate exits 0. If input code changed, the 15-minute perf floor holds.

**Paste as `/goal`.**

```
/goal M5 of docs/ROADMAP-1.0.md: verify the shipped touch paths and fix proven gaps.
verify: held-stick Talk opens dialogue on desktop and tablet, walk/look and jump regressions checked, device gate exits 0.
constraints: docs/ROADMAP-1.0.md section 2. Preserve shipped touch tuning and gamepad support.
boundaries: no input-stack rewrite or remapping.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M6: Controller release checks

**Why.** `world._register_pad_maps()`, manual menu focus and last-input glyph switching are
shipped. Injected `--padtest` evidence does not prove a physical Android controller pairs or
feels right.

**Work.**

1. Reuse the runtime maps, focus path and `scripts/padtest_run.sh`. Verify movement, camera,
   abilities, dialogue, journal, atlas, settings, confirm/back and input switching.
2. Close confirmed navigation gaps on existing panels and add camera sensitivity and invert
   Y as additive settings. M7 handles title and pause navigation.
3. Run a physical Bluetooth walkthrough when the owner and controller are available.
   If unavailable here, log it as an explicit M15 release check, not as passed.

**Out of scope.** Remapping UI, haptics, controller-specific art.

**Acceptance.**

- [x] Injected-event logs on desktop and tablet prove mapped actions and menu navigation.
- [x] Visible focus and glyph changes captured; keyboard and touch continue working.
- [x] Camera sensitivity and invert Y persist and change camera behavior.
- [x] Physical-controller result recorded or explicitly pending M15. Device gate exits 0.

Evidence: `docs/evidence/m6/acceptance.md` (device gate log, desktop and tablet padtest
logs, caret/glyph frames, persistence lines). Physical Bluetooth walkthrough: no controller
and none reachable at milestone time; recorded as pending M15 work item 4, not passed.

**Paste as `/goal`.**

```
/goal M6 of docs/ROADMAP-1.0.md: finish controller release checks.
verify: desktop and tablet padtest pass; visible focus and glyph evidence; camera options persist and work; physical pairing honestly recorded; gate exits 0.
constraints: docs/ROADMAP-1.0.md section 2. Reuse the shipped input and focus paths.
boundaries: no remap UI, haptics or title/pause work.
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
   If the Android export requires `VIBRATE`, document that non-network permission for M15.
6. Keep probes working via a debug-only `--skip-title`. Exercise normal title boot separately
   without the bypass, on a disposable lane.

**Out of scope.** The HUD VRAM work, journal/atlas art, layouts, contrast (M8).

**Acceptance.**

- [ ] Title, pause and credits frames in `docs/evidence/m7/`.
- [ ] New over a save asks first; declining leaves the md5 unchanged.
- [ ] Pause saves; quitting to title and continuing resumes at the same position.
- [ ] Touch, keyboard and pad navigate every panel; new UI renders in all selected locales.
- [ ] Normal title boot and gate with `--skip-title` both pass on the tablet.

**Paste as `/goal`.**

```
/goal M7 of docs/ROADMAP-1.0.md: UI shell, title, pause, credits, haptics.
verify: title/pause/credits frames, New-over-save confirmation with md5 unchanged on decline, pause saves, both input paths navigate, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Local commits only.
boundaries: no HUD VRAM work, no journal/atlas art, no layout pass.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M8: UI accessibility, readability, and layout

**Why.** The round HUD and parchment journal and atlas are shipped. Freeing the HUD now
accounts for about 0.6 MB, not the old 132.8 MB claim. Close the remaining readability gaps.

**Work.**

1. Check HUD and total VRAM on the current build. Do not shrink assets unless a new
   measurement identifies a regression. Target HUD <= 40 MB and total < 250 MB.
2. Preserve parchment, contours and the player marker. Verify maximum text scale in
   all selected locales, including on the M7 panels.
3. Contrast >= 4.5:1 for HUD, journal, atlas and dialogue text, sampled from day and night
   frames. Record the sampled values.
4. Layouts: 2944x1840, 1280x720 and 2400x1080 phone landscape. No clipping or overlap.
   Restore `wm size` after each.
5. Accessibility: colorblind-safe marker shapes, captions for existing meaningful sound
   cues, hold/toggle run, UI scale and reduced motion for camera and HUD. M9 applies
   the caption rule to new cues.

**Out of scope.** New panels, new systems.

**Acceptance.**

- [ ] HUD and total VRAM measured and within budget; no required reduction from M0.
- [ ] Contrast samples with frame paths, all >= 4.5:1.
- [ ] Three-aspect frame set with no clipping.
- [ ] Accessibility checklist with a frame or log per item.
- [ ] 15-minute session meets the perf floor; gate exits 0.

**Paste as `/goal`.**

```
/goal M8 of docs/ROADMAP-1.0.md: verify the shipped UI and close accessibility gaps.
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

1. Register the default audio bus layout: Master, Music, Ambience, SFX, UI.
2. Settings: a persisted, live slider per bus and a master mute, additive keys only.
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
- [ ] Every slider and mute persist across relaunch and affect the intended output.
- [ ] Runtime evidence covers crossfade, surface footsteps, dialogue duck/restore and cues.
      Listen to the mix and loop transitions, not only the logs.
- [ ] `audio_check.py` green, no clipping.
- [ ] Gate exits 0; owner listening check listed.

**Paste as `/goal`.**

```
/goal M9 of docs/ROADMAP-1.0.md: audio director.
verify: Five buses with persisted sliders and mute; runtime cues, ducking and crossfade proven; mix reviewed; audio check and gate pass.
constraints: docs/ROADMAP-1.0.md section 2. Procedural audio only, no paid assets.
boundaries: no voice, no licensed music.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M10: Character and world shapes

**Why.** The polish pass shipped layered canopy treatments. Finish the character,
foreground rocks and hero props against the remaining `ART-DIRECTION.md` targets.

**Work.**

1. Character: readable silhouette, simple face (eyes, brows), hair or hat, scarf or cloak,
   warm outfit, boots, palette colors. No giant anime eyes, no chibi proportions.
2. Poses: idle breathe, walk, run, jump, climb, glide, talk. Procedural animation on the
   existing pivot is acceptable if it reads at gameplay distance.
3. Inventory trees against the three-species layered-canopy target. Retain shipped shapes
   where they meet it, and keep MultiMesh.
4. Rocks: beveled, three sizes. Hero props (boat, mill, lighthouse, dock, wreck) get a detail
   pass.
5. Eight before/after shots: harbour noon, harbour dusk, night, aerial day, moor, hollow,
   lake shore, peak.

**Out of scope.** New regions, new props that change gameplay, skeletal rigs, paid assets.

**Acceptance.**

- [ ] Before/after board with eight shots and frame paths.
- [ ] Readable character close-up and all seven poses shown at gameplay distance.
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

## M10b: HUD rebuild

**Why.** The shipped HUD is dark glass over pastel art: a blank beige minimap square with no
player arrow, a "Found 0 / 125" fraction that reads as a chore list, five identical dark
circles including an X that means nothing at rest, and a joystick ring that is white on pale
sand. It also repaints two canvas items every frame whether anything changed or not
(`ui_layer.gd` lines 604-605). Give the HUD a language that matches the journal parchment and
stop the waste.

**Work.**

1. Plates become translucent parchment/cream with dark-brown text. No near-black plates.
   Every text pair clears 4.5:1 against its own worst backdrop, day and night.
2. Clock and counter: keep day and time, replace `Found 0 / 125` with an icon plus a count.
3. Minimap: parchment corner map, player arrow that rotates with facing, soft fog edge, north
   tick, discoveries shown. No empty square at spawn.
4. Thumb cluster: four buttons (journal, settings, pause, ascend). Drop the X, fold the atlas
   into journal navigation, one icon weight, labels on first use and pad focus.
5. Caption bar: constrained to its text, above the cluster.
6. Joystick: ring with a dark rim so it reads on sand, snow and water; hidden until first
   touch, faded while held.
7. Stop the per-frame repaint: `pad` and `preview_fog` redraw only on state change
   (`Atlas.rev`, fog revision, stick position). Prove it with a redraw counter under a dev
   flag that stays flat while standing still.
8. Gate the frame-counter `print()` calls in `world.gd` behind the dev flag.

**Out of scope.** New panels, new systems, touch-control changes, the water shader (M14).

**Acceptance.**

- [x] Day and night device frames of the new HUD beside the M8 "before" frame.
- [x] Every HUD text pair >= 4.5:1 against its own worst backdrop, day and night.
- [x] Redraw counter flat while standing still; no `queue_redraw()` in `_process` outside a
      state-change branch.
- [x] Minimap shows a rotating player arrow and a soft fog edge at spawn and after a discovery.
- [x] Four thumb buttons, each proven by touch on the tablet.
- [x] Gate exits 0; save md5 unchanged outside the test lane.

**Paste as `/goal`.**

```
/goal M10b of docs/ROADMAP-1.0.md: rebuild the HUD in the journal's own visual language.
verify: day and night device frames, HUD contrast >=4.5:1 sampled, redraw counter flat while still, minimap arrow and soft fog edge, four working thumb buttons, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2 and docs/DESIGN-1.0.md tone. No near-black plates.
boundaries: no new panels or systems, no touch-control changes, no water shader work.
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
   - What persists (count, keepsake, journal note) and what resets (availability). Define
     a boundary consistent with the existing clock so reloading cannot repeat today's ritual.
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

- [x] `docs/SLICE-OF-LIFE.md` committed and specific enough to implement without questions.
- [x] The daylight harbour ritual requires no gear. Choose, stir, ladle and mistake-reset
      work; skip unlocks after first completion and availability resets at the day boundary.
      Relaunching on the same day does not reset it.
- [x] The journal note appears, the world object changes, and the count survives a relaunch.
- [x] Gate exits 0; save md5 unchanged outside the test lane.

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
   Two verifiable slices: moor/hollow; then the original residents' schedules and the
   lake/peak rituals. A passed slice may land separately; keep M12 current until both pass.
   If the session cap is reached, stop with evidence of the landed slice.

**Out of scope.** New discoverables, abilities, regions, farming, crafting, currency,
seasons or a sleep meter (see `docs/DESIGN-1.0.md`).

**Acceptance.**

- [x] 14 residents and 5 rituals, all validator-clean.
- [x] Journal and atlas list every resident and ritual by region.
- [x] A no-teleport 15-minute probe meets at least two residents; report the M0 comparison.
- [x] Schedules and dialogue change as designed; `met`, steps and ritual counts survive reload.
- [x] Gate exits 0; perf floor met.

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
4. Letters: one for each of the ten original residents after their story ends. Deliver
   to the hut door, keep on the shelf, and use the M2 catalog and an additive save key.
5. Validator: every keepsake has a provenance line; every micro-interaction has standable
   ground and a region; every letter key exists.

**Out of scope.** New residents, new rituals, the old lighthouse community project, currency,
or systems outside the four additions above.

**Acceptance.**

- [x] 15 micro-interactions, three per region, each with a prompt and a line.
- [x] The shelf inspect shows the provenance line for every keepsake.
- [x] The gull appears at the harbour and follows without mechanics.
- [x] All ten letters resolve to their story endings; delivered letters survive relaunch.
- [x] Validator green; gate exits 0; perf floor met.

**Paste as `/goal`.**

```
/goal M12b of docs/ROADMAP-1.0.md: the warmth pass.
verify: 15 micro-interactions, shelf provenance for every keepsake, the gull, a letter after a completed step surviving relaunch, validator green, gate EXIT=0.
constraints: docs/ROADMAP-1.0.md section 2. Additive save keys only.
boundaries: no new residents or rituals, no lighthouse project, no systems beyond the specified warmth work.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M13: Onboarding and the first five minutes

**Why.** The latest empty lane reached `WORLD READY` in 7,702 ms and a harbour probe met
Maren. Neither proves the full first-visit loop from title to the soup ritual.

**Work.**

1. Arrival beat: spawn faces the dock and Maren; one visible goal (the unlit lighthouse); no
   text wall, no modal tutorial.
2. Diegetic hints: one at a time, fade on action, never block movement.
3. Record `ONBOARD first_find=`, `ONBOARD first_resident=`, `ONBOARD first_ritual=` from
   `WORLD READY`, counting a completed conversation and a completed ritual.
4. Time the first rendered title frame and `WORLD READY` from process launch, using
   repeatable New/Continue timing. If needed, stage world assembly within main-thread
   frame budgets; a static loading screen alone does not prove responsiveness.
5. Three fresh-lane runs may use visible prompts and normal movement, Talk and ritual
   inputs. No coordinates, teleports, injected progress or routing notes. Count missing
   events as misses. Repeat with uncoached testers in M15.

**Out of scope.** New content, new systems, difficulty or tutorial menus.

**Acceptance.**

- [x] Three runs, median first resident <= 3 min and first ritual <= 5 min.
- [x] First find <= 60 s in all three runs.
- [x] Empty-lane cold start under 10 s, first frame under 3 s; no ANR in logcat.
- [x] Gate exits 0; perf floor met.

**Paste as `/goal`.**

```
/goal M13 of docs/ROADMAP-1.0.md: onboarding and the first five minutes.
verify: Three fresh-lane runs meet the M13 funnel and boot timings; no ANR; device gate and perf floor pass.
constraints: docs/ROADMAP-1.0.md section 2. No teleports in the knowledge-free runs.
boundaries: no new content or systems, no tutorial menu.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M14: Performance, thermal, and the shipping frame contract

**Why.** M8 measured two 15-minute sessions on the same route and missed the fps median gate
both times (55 and 53 against `>= 58`, M0 was 60) while primitives and VRAM passed. The dip
concentrates in water (91-94% of in-water samples under 55, against 54% at M0) and while
stationary, with the water path byte-identical to M0, so the cause is not established and was
carried here by the owner rather than fixed inside M8 (`docs/evidence/m8/acceptance.md`).
Measure sustained performance and investigate against repeatable evidence.

**Work.**

1. Use repeated fixed-camera `--wade` measurements or at least three same-route runs per
   arm before attributing a cost to water, canopy or another term. Fix only a demonstrated
   cause; if unresolved, report the measured range and limits.
2. Run a 30-minute disposable-lane soak on shipping settings. Log fps median/p5/min,
   under-55 share, primitive median and peak VRAM by five-minute bucket. Record battery
   and `dumpsys thermalservice` status. Apply the hard floor to each 15-minute half.
3. Repeat any hard-floor miss on the same build and conditions before attributing it.
   Require a complete passing soak and record misses.
4. Record the exact build hash and log paths; estimate download size locally for M15.

**Out of scope.** New optimizations outside the measured cause; art changes.

> **Status 2026-11-29.** The instrument is built (`soak.sh`, `soak_stats.py`, `wade_arms.sh`)
> and the first 30-minute soak ran: half 1 passed (median 58, prims 202k, VRAM 223.9 MB),
> half 2 failed (median 49 to 50) **with fewer primitives in the failing half**, so the cause is
> not scene load. The fix measured that sitting landed too: FSR scale 0.78 to 0.70, and the
> water ripple's four transcendentals gated by distance. Because M14b and M14c replace the art,
> the frame contract is proven there on the shipping look, not here on art about to change.

**Acceptance.**

- [ ] Both halves: fps median >= 58, primitives median <= 230k, max VRAM < 250 MB.
- [ ] No crash, ANR or sustained severe thermal condition. Battery and thermals logged.
- [ ] Low-fps and draw statistics reported, not gated; local size estimate recorded.
- [ ] Gate exits 0.

**Paste as `/goal`.**

```
/goal M14 of docs/ROADMAP-1.0.md: performance, thermal, and the shipping frame contract.
verify: Both halves of a 30-minute soak meet section 2.2 hard gates; thermals and low-fps stats reported; device gate exits 0.
constraints: No under-55, p5, minimum-fps or draw-count gate.
boundaries: no art changes, no unmeasured optimizations.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M14b: Graphics I, water and ground

**Why.** The frames read as programmer art exactly where a player spends their time: the
ground is flat pastel facets with no grain or paths, ground cover is cones and neon spheres,
and the water shows a square lattice of blurred cells that washes into the sky at noon.
`docs/GRAPHICS-1.0.md` ranks these two first because they cover most of the screen, cost the
least, and prove the fill-rate budget before any new geometry lands.

**Work.**

1. Water: replace the quantised hashes with one seamless 128x128 tileable noise texture for
   foam and glints, add a wet-sand band above the waterline from the existing height texture,
   and separate sea from sky by tuning the fog colour. No heightmap reshaping.
2. Ground: three-blade wind-swayed grass tufts, muted multi-lobe heather and sage shrubs in
   place of cones and magenta spheres, three to five lobe tree canopies, one batched
   multiplied contact layer under rocks and shrubs, and low-frequency ground tone plus a path
   mask in the terrain shader.
3. Budget: grass at three to six triangles, shadow casting limited to trunks and primary
   canopies, total primitives under 230k.

**Out of scope.** Buildings, characters, clouds and HUD (M14c). No new post effects, no
photoreal textures, no heightmap change, no save change.

**Acceptance.**

- [ ] Matched-camera before/after frames, harbour noon, dusk and night, plus hollow and moor
      noon, from the same pose and hour.
- [ ] No square lattice; continuous foam; visible wet-sand band; sea distinct from sky at noon.
- [ ] Grass and shrubs are meshes, not cones and spheres; rocks and shrubs are grounded.
- [ ] `validate.sh` and `verify_adhoc.sh` exit 0.
- [ ] Frame contract closed on the new art: both halves of the 30-minute soak at median >= 58,
      primitives <= 230k, VRAM < 250 MB.
- [ ] `wade_arms.sh` shows no median or minimum regression against the pre-graphics build.
- [ ] Player save md5 unchanged.

**Paste as `/goal`.**

```
/goal M14b of docs/ROADMAP-1.0.md: water, wet sand and ground, ranks 1 and 2 of docs/GRAPHICS-1.0.md.
verify: matched-camera before/after frames at noon, dusk and night; no square water lattice; grounded foliage and rocks; both soak halves median >= 58; wade_arms no regression; gate EXIT=0; save md5 unchanged.
constraints: docs/GRAPHICS-1.0.md "What not to change". No post effects, no heightmap change.
boundaries: no buildings, characters, clouds or HUD work; no new art packs.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M14c: Graphics II, landmarks, people and sky

**Why.** With water and ground fixed, the eye lands on the built things: the hollow mill is a
blank grey box, the moor lighthouse a cream tube, the dock a yellow plank, the residents
faceless mannequins, the clouds faceted blobs, and the journal still clips its text. This is
rank 3 to 5 of `docs/GRAPHICS-1.0.md`.

**Work.**

1. Hero architecture and props: gabled mill with eaves, framing, plinths and warm windows;
   tapered stonework and a lantern gallery on the lighthouse; planked dock with pilings and a
   curved-hull boat; arched gull wings; glowing cairns instead of translucent beacons.
2. Materials: baked vertex-colour AO under eaves, bases and seams, one shared paper grain
   texture, roughness varied 0.65 to 0.90, rim light kept.
3. Characters: rounded proportions, flared tunics, sculpted boots and satchels, a simple face
   with two oval eyes and a cheek tint, distinct hats, hoods, aprons and vests across the 14
   residents, and a clean proximity cue instead of the floating orb.
4. Rank 5 (cloud cards, HUD sizing, button overlaps, journal wrap, minimap ink) is M14d, split
   off so this session lands sooner. Nothing above depends on it.

**Out of scope.** Water, terrain and foliage (M14b). Sky and UI polish (M14d). No new post
effects, no save or gameplay changes. Collision footprints and interaction anchors must match
current bounds.

**Acceptance.**

- [ ] Matched-camera before/after frames for hollow noon, moor noon, harbour noon, dusk and
      night, plus the journal, dialogue and minimap.
- [ ] No hat or body clipping into walls; boulders and shrubs grounded.
- [ ] Journal has no clipped lines or horizontal scrollbar; `NEXT` legible on sand; corner HUD
      hidden behind modals.
- [ ] Touch targets >= 48 dp and text contrast >= 4.5:1 day and night.
- [ ] `validate.sh` and `verify_adhoc.sh` exit 0; both soak halves still median >= 58.
- [ ] Existing saves load at their coordinates without falling through terrain or clipping
      inside a remodeled building; player md5 unchanged.

**Paste as `/goal`.**

```
/goal M14c of docs/ROADMAP-1.0.md: landmarks and characters, ranks 3 and 4 of docs/GRAPHICS-1.0.md.
verify: before/after frames for hollow mill, moor lighthouse, harbour dock, and a resident close-up; no wall or body clipping; soak halves median >= 58; gate EXIT=0; saves load at their coordinates.
constraints: docs/GRAPHICS-1.0.md "What not to change". Keep collision footprints and interaction anchors.
boundaries: no water or terrain work, no sky or UI work (that is M14d), no post effects, no save or gameplay changes.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M14d: Sky and UI polish

**Why.** Rank 5 of `docs/GRAPHICS-1.0.md`: the clouds are faceted ellipsoids, the HUD buttons
overlap (`TEND` on `JOURNAL`), `NEXT` goes white-on-sand, the journal clips its lines behind a
horizontal scrollbar, and the minimap contours are cream-on-cream. All of it is visible in
every screenshot, and none of it touches geometry, so it needs its own short session.

**Work.**

0. Start from `docs/UI-SPEC-M14d.md`: it carries the measured numbers (48 dp = 110 px authored,
   the 96 px discs that must grow, the 1.12:1 cream-on-parchment pair, the clipped sheet fix) and
   the exact verification for each item below.
1. Soft-edged pastel cloud cards tinted by hour, twelve to eighteen at most, no fullscreen post.
2. HUD buttons about 20 percent smaller but never below 48 dp; `TEND`/`NEXT` overlaps fixed;
   corner buttons hidden behind open modals.
3. Journal text wrapped instead of scrolled; no horizontal scrollbar at LARGE text size.
4. Minimap ink darker so contours read on parchment; discovery dots and the north tick stay.

**Out of scope.** Any geometry, landmark, character or water work. No new post effects, no save
or gameplay changes, no icon or store asset work.

**Acceptance.**

- [ ] Matched-camera panel frames for journal, dialogue and minimap, before and after.
- [ ] No overlapping buttons at default and LARGE text size; `NEXT` contrast >= 4.5:1 on sand.
- [ ] Journal has no clipped line and no horizontal scrollbar in any entry.
- [ ] Touch targets >= 48 dp; corner HUD hidden while a modal is open.
- [ ] The settings sheet fits: scrolled to its end, every row including the five audio bus rows
      is reported by the engine and reachable by a tap, with nothing hidden behind the thumb
      cluster. This is what makes gate leg `[16d]` pass instead of flaking.
- [ ] `validate.sh` and `verify_adhoc.sh` exit 0; both soak halves median >= 58.
- [ ] Player save md5 unchanged.

**Paste as `/goal`.**

```
/goal M14d of docs/ROADMAP-1.0.md: sky and UI polish, rank 5 of docs/GRAPHICS-1.0.md.
verify: panel and sky before/after frames; no overlapping buttons at LARGE size; journal not clipped; NEXT contrast >= 4.5:1; gate EXIT=0; soak halves >= 58; save md5 unchanged.
constraints: docs/GRAPHICS-1.0.md "What not to change". No fullscreen post.
boundaries: no geometry, landmark, character or water work; no store assets.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M14e: Three visible defects

**Why.** The launch media pass found three defects that are invisible in the milestone boards because
those framed the landmarks: flat grey slabs lying on the ground (the contact layer drawn as opaque
plates), a vertical white streak in the sky over the lake at dusk, and the gull companion lying flat
on the sand at the harbour. All three are in the first frame a stranger sees.

**Work.**

1. Contact layer: the batched soft discs under rocks and shrubs read as opaque grey plates at noon.
   There is a `--nocontact` switch and a `CONTACT discs=N` line, so A/B it first: if turning the
   layer off removes the slabs, the layer's alpha or blend is wrong (it should be a soft darkening,
   invisible on open sand); if the slabs survive, they are rock meshes, not the contact layer.
2. Sky streak: over the lake at dusk a vertical white column appears. **Confirm what it is first:**
   `shafts[]` is a deliberate per-find pillar that shows when you are near a discovery, so a pillar
   near that camera is intended and not a defect. If it is the shaft, leave it and re-frame the
   shot; if it is the moon or a glint doing this, fix the drawing so the moon reads as a disc.
3. Gull at rest: the companion lies on its side on the sand. It needs a resting pose with folded
   wings that reads as a bird at gameplay distance, and it must never intersect the ground.

**Out of scope.** Anything already accepted in M14b to M14d. No new content, no post effects.

**Acceptance.**

- [ ] Matched frames: harbour noon (ground and contact layer), lake dusk (sky), gull close-up.
- [ ] No grey plate visible on open ground at noon; contact reads as soft darkening only.
- [ ] No vertical streak in the dusk sky; the moon reads as a disc.
- [ ] The gull reads as a bird at gameplay distance and does not clip the ground.
- [ ] `validate.sh` and `verify_adhoc.sh` exit 0; both soak halves median >= 58.
- [ ] Player save md5 unchanged.

**Paste as `/goal`.**

```
/goal M14e of docs/ROADMAP-1.0.md: three visible defects - contact slabs, sky streak, gull pose.
verify: matched frames for harbour noon, lake dusk and the gull; no grey plates on open ground; no vertical sky streak; gull reads as a bird and does not clip the ground; gate EXIT=0; soak halves >= 58; save md5 unchanged.
constraints: docs/GRAPHICS-1.0.md "What not to change". No post effects.
boundaries: no new content, no work on already-accepted milestones.
stop when: two failed corrections, tablet unavailable, or turn 20.
```

---

## M15: Store assets, signed build, closed test

**Why.** A tester must be able to install the build you intend to ship. Prepare the
release candidate and hand Console actions to the owner.

**Work.**

1. Owner: create and back up the upload key outside the repo; complete Console setup;
   check the name and recruit testers. Distinguish the upload key from Play's signing key.
2. Build version 1.0 with a version code higher than any uploaded version. Run M4's AAB
   and generated-APK checks. Inspect the final manifest for unexpected permissions,
   especially network and billing. Record SHA-256 and signer fingerprints.
3. Assets: eight tablet screenshots and four supported-phone screenshots, 1024x500 feature
   graphic, 512 icon, descriptions, `docs/store/privacy.html`, Data safety and rating
   answers, tester kit and feedback channel, trailer script and capture.
4. Owner does the internal smoke test, supplies the pre-launch report and opens closed
   testing. Check clean install on a supported 4 GB tablet, Play-delivered size, physical
   controller if still pending, and Android Auto Backup restore on a throwaway profile.
   Do not uninstall or test signed installs over the developer's live save.
5. Use uncoached testers for the first-five-minutes walkthrough and record the opt-in
   start. M16 starts after the required test interval, not while its clock runs.

**Out of scope.** Production release, pricing changes after D1, paid promotion.

**Acceptance.**

- [ ] AAB and generated APKs verified per M4; final manifest matches approved permissions.
- [ ] Store kit complete; internal smoke and pre-launch report recorded; Play download < 200 MB.
- [ ] Closed test live with 12 opt-ins and 14-day clock started; install, save restore,
      controller and uncoached onboarding evidence recorded.
- [ ] Nothing published to production.

**Paste as `/goal`.**

```
/goal M15 of docs/ROADMAP-1.0.md: store assets, signed build, closed test.
verify: M4 artifact and Play smoke checks pass; store kit and pre-launch report recorded; closed test live with 12 opt-ins; no production release.
constraints: docs/ROADMAP-1.0.md section 2. Owner performs Console and keystore actions; agent prepares and verifies.
boundaries: no production release, no spending, no paid promotion.
stop when: two failed corrections, owner access missing, or turn 20.
```

---

## M16: Production launch

**Why.** The closed-test interval is complete. Triage feedback and ship the verified build.

**Work.**

1. Confirm tester eligibility and compile feedback. Owner applies for production access
   if required; do not launch until approved. If waiting, leave M16 current and stop.
2. Fix P0/P1 issues only. Re-run tests, device gate, soak and save checks on the final
   release candidate. If rebuilt, record the new version code and bundle hash.
3. Owner selects markets and submits the first production release. Play percentage staging
   applies to updates, not the [first release](https://support.google.com/googleplay/android-developer/answer/9859348).
4. Tag `v1.0.0`, finalize `CHANGELOG.md` and `docs/STATUS.md`, and write
   `docs/POST-LAUNCH.md`: owned vitals checks, thresholds, triage and a forward-fix procedure
   with a higher version code and save compatibility. Report unavailable vitals as such.
   Mark `Current milestone: **Complete**` only when production is live.

**Out of scope.** New content, a second platform, a sequel.

**Acceptance.**

- [ ] Owner confirms the verified build is live in the selected production markets.
- [ ] Crash/ANR monitoring has an owner, thresholds and a first review date; no claims
      about rates without enough Play data.
- [ ] `v1.0.0` points to the shipped source; docs and recovery plan are final.

**Paste as `/goal`.**

```
/goal M16 of docs/ROADMAP-1.0.md: production launch.
verify: Closed test and production access confirmed, P0/P1 triage done, final build verified and live, v1.0.0 tagged, monitoring assigned.
constraints: docs/ROADMAP-1.0.md section 2. Owner performs Console actions.
boundaries: no new content, no second platform.
stop when: two failed corrections, owner access missing, or turn 20.
```

---

## 5. Cut list, in order

If the schedule slips, the owner approves cuts from the top and updates the affected
acceptance first. Keep required store assets and license attribution.

1. Trailer and feature graphic polish (keep a static screenshot set).
2. Haptics and credits.
3. Phone-specific layout tuning (keep the 2400x1080 smoke check; drop the bespoke layout).
4. Spanish (keep M2's string spine so a later language is cheap).
5. The warmth pass (M12b). It is warmth, not a ship blocker.
6. Fewer residents and rituals, with at least one resident per region and the onboarding ritual preserved.
7. Peak ritual and observatory log, if a reduction is approved.
8. Camera sensitivity and invert Y settings.

Never cut: M0, M1, M4, M13, M14, M15. Those are the difference between a demo and a product.

## 6. Definition of done for 1.0

A single page the owner can check without reading the whole roadmap:

- [ ] The Play closed-test build installs and runs on a clean, supported 4 GB Android tablet.
- [ ] Cold start: first frame under 3 s, world ready under 10 s, no ANR on a cold first run.
- [ ] First five minutes: a player who reads nothing finds something, meets someone, and does
      one daily ritual.
- [ ] Both halves of the 30-minute soak meet section 2.2 hard gates; no crash, ANR or
      sustained severe thermal condition; Play download < 200 MB.
- [ ] Save: kill during a write, relaunch, at most the last autosave window is lost; corrupt
      file recovers from backup; reinstall restores via Android Auto Backup.
- [ ] Input: touch, gamepad and keyboard all reach every action and every menu; stick held
      plus second-finger tap works.
- [ ] Text: every player string keyed; all selected locales render without clipping at the
      largest text size; contrast >= 4.5:1 day and night.
- [ ] World: 14 residents across five regions, 5 daily rituals, dialogue that changes by day
      and quest step.
- [ ] Craft: character has a face and poses; hero props are not naked primitives; five audio
      buses with persisted volume sliders.
- [ ] Ops: `./scripts/ci.sh` green on the release commit; gate exits 0; `docs/STATUS.md` and
      `CHANGELOG.md` current; `v1.0.0` tagged.
