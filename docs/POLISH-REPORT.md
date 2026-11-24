# Drift Isle polish report

Executing `docs/POLISH-BRIEF.md`. One section per phase, filled as the phase finishes. A phase is
not done when it looks better; it is done when the numbers and the frames say so, and the evidence
for it sits in `docs/evidence/polish/`.

Target hardware: Lenovo Idea Tab Pro TB373FU (`TABLET_SERIAL`), Android 16 / API 36, Mali-G615,
2944x1840 at 340 dpi (1 dp = 2.125 px, so a 48 dp minimum is about 102 physical px).
Player save under test: `files/save_player.json`, md5 `a4c22fadab8e0b081908f0e26e55242a`
(17 finds, day 74), vaulted at `build/save-vault/polish-pre.json`.

## Safety work before any phase

| Change | Why | Verified |
|---|---|---|
| Gate check [12] renders the day frame in `--fresh --lane gate` | it was composing a pixel judgement of the sky on the default save lane, protected only by the restore step at the end of the same script (audit finding 7, whose mechanism I then corrected: the profile is `pm clear`ed and a rescue is held, so the risk was the rescue chain, not live data) | canonical: `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` -> **`AD-HOC VERIFICATION PASSED`, `GATE_EXIT=0`**, plus 16/16 ad-hoc structural checks against a stubbed adb |
| `audit_probe.sh` `OUT` overridable | polish evidence must land under `docs/evidence/polish` without touching the audit's committed tree | ad-hoc: default still `docs/evidence/audit`, override honoured, `state` phase really wrote into the overridden path, committed audit evidence md5 unchanged |
| `scripts/prim_ab.sh` new | Phase 1 refuses an unmeasured cut; this measures what each system charges | ad-hoc 15/15 with stubbed adb (see Phase 1). Not suite green |

Commits: `252d545` (brief + safety), `c45cac6` (checklist), `f80964d` (`prim_ab.sh`).

## Baseline, and the noise floor

The build at the start of this goal is the audit's final build, so this is the same binary the
audit measured, run again. Free-roam 15-minute session, `docs/evidence/polish/session/engine.log`,
455 PERF samples:

| Metric | Audit session | This session | Budget | Target after Phase 1 |
|---|---|---|---|---|
| fps median | 55 | **57** | 60 | >= 58 |
| fps 5th pct / min | - / 41 | **47 / 44** | - | >= 50 / >= 48 |
| samples under 55 fps | 44.2% | **39.1%** | - | <= 5% |
| draw calls median / max | 146 / 659 | **183 / 384** | ~100 | <= 100, no step over 2x median |
| primitives median / min | 309,752 / 201,964 | **325,968 / 272,214** | ~230k | <= 230k median |
| VRAM median | 212.8 MB | **212.0 MB** | < 250 MB | unchanged |

Two things follow, and both change how the rest of this goal has to be argued.

**The budget is not marginal.** Every single sample in 15 minutes was over the 230k primitive
budget, and the *minimum* observed (272k) is already 18% over it. This is not a spike problem, it is
the standing cost of the world as built, so Phase 1 has to remove roughly 30% of the standing
primitive load and roughly half the standing draw-call load.

**Run-to-run variance is about 4 fps and up to 25% on draw calls.** Same binary, same harness, two
runs: fps median 55 vs 57, draw median 146 vs 183, primitive median 310k vs 326k. Any before/after
claim in this report smaller than that is noise, so Phase 1's cuts are judged on the attribution
table (same route, one system toggled per run) and on medians over a full 15-minute session, not on
a single short sample.

## Phase 1: win back the frame budget

Status: **in progress**. Attribution running; see `docs/evidence/polish/ab/attribution.tsv`.
Nothing has been cut yet, and nothing will be cut before the engine says what it costs.

## Phase 2: the look pass

Not started. Blocked behind Phase 1 by the brief's own gate: "Do not start the look pass before
Phase 1 is green." Checklist of tablet-verifiable rules is already written:
`docs/evidence/polish/art-checklist.md` (30 rows, one ART-DIRECTION rule each, one closed by
measured supersession: WorldEnvironment glow costs 27 fps on this GPU).

## Phase 3: touch and gamepad

Not started.

## Phase 4: HUD and UI

Not started.

## Final gate

Not run yet. Required for this goal to be done: `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` EXIT 0
once, the 15-minute session inside the Phase 1 targets, and the player save md5 identical to
`a4c22fadab8e0b081908f0e26e55242a`.