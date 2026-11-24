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

Status: **in progress, one cut landed and measured.** Nothing was cut before the engine said what
each system charges.

### What the world is made of, measured

Attribution harness `scripts/prim_ab.sh`: same build, same deterministic route
(`--fresh --lane polish --hour 12.0 --demo --abilities`, pinned noon, 90 s per config, median of the
engine's own `PERF` line, first three load frames dropped), one system hidden per row. Table:
`docs/evidence/polish/ab/attribution.tsv`.

| config | fps med/min | draw med/max | prim med/max | vram med |
|---|---|---|---|---|
| base | 60 / 59 | 258 / 274 | 329,582 / 329,584 | 212.7 |
| `--skioff` (clouds, stars, sun, moon, birds) | 60 / 59 | 257 / 274 | 321,902 / 321,904 | 212.7 |
| `--wateroff` | 60 / 59 | 256 / 273 | 295,782 / 295,784 | 212.7 |
| `--grassoff` (every MultiMesh under 500 instances) | 60 / 57 | 229 / 246 | 184,710 / 184,712 | 212.7 |
| **`--shadowoff`** | 60 / 59 | **158 / 162** | **117,308 / 134,214** | **202.7** |
| `--noadjust` (Environment adjustment) | 60 / 58 | 258 / 275 | 329,582 / 329,582 | 212.7 |

Three things follow from that table, and none of them was visible from the code:

- **The shadow pass is the budget.** Turning it off removes 212,274 of 329,582 primitives (64%) and
  100 of 258 draw calls. The scene itself is ~117k primitives, i.e. already inside the 230k budget;
  what broke the budget was the same instanced geometry being drawn again into four shadow cascades.
- **The sky is not a cost.** Hiding all clouds, stars, sun, moon and birds moves primitives 2.3% and
  draw calls by one. Phase 2 can spend sky budget freely.
- **The colour grade is free.** `--noadjust` changes nothing measurable (draw 258 -> 258, primitives
  within 0.01%), so the Phase 2 look pass does not have to buy its grade back in frames.

A second instrument, `MM` lines printed by `world.gd` at boot (census in
`docs/evidence/polish/ab/mm-layers.txt`): 28 instanced layers, 3,235 instances, of which **614 cast
shadows** - 148 carr canopies in the hollow, four layers x 64 broadleaf, four layers x 50 firs, and
10 hero willows. Trees are 19% of the instances and 96% of the shadow casters.

### Cut 1: the shadow pass, aimed instead of switched off

ART-DIRECTION pillar 2 wants shadows as form, so the pass stays. Two changes, both on the brief's own
lever list:

1. `sun.directional_shadow_max_distance` 100 m -> **50 m** (`world.gd:775-787`), with
   `directional_shadow_fade_start` 0.8 -> 0.7. The engine default covers 100 m over four cascades,
   wider than half the island, so nearly everything on screen was drawn twice. Halving the range
   *sharpens* what survives, because the same atlas now spans half the distance - the previous
   comment at `world.gd:773` complains about "smudges rather than form-defining shapes", and range,
   not the light disc, was making the smudge.
2. Secondary canopy layers stop casting (`world.gd:1580-1601`): each broadleaf keeps trunk + largest
   blob, each fir keeps trunk + lowest skirt; the two smaller blobs and the two upper skirts go.
   They sit inside the silhouette the keeper already throws, so their shadow falls on ground the tree
   is already darkening. 228 of the 614 casters removed.

Measured on the same instrument (`docs/evidence/polish/cut1/ab/attribution.tsv`, save md5 unchanged
across the run):

| metric | before | after cut 1 | budget |
|---|---|---|---|
| primitives median | 329,582 | **273,406** (-17.1%) | <= 230k |
| draw calls median | 258 | **189** (-26.7%) | <= 100 |
| fps median / min | 60 / 59 | 60 / 59 | >= 58 / >= 48 |
| VRAM median | 212.7 MB | 212.7 MB | < 250 MB |

### Cut 2: the ground and the sea stop drawing themselves into the shadow map

Cut 1 left the shadow pass charging 156,098 primitives for only 31 draw calls (`cut2` table above:
base 273,406 vs `--shadowoff` 117,308). Five thousand primitives per draw call is not a forest, it is
one big mesh: the terrain is a single `MeshInstance3D` of 110 x 110 quads = 24,200 triangles
(`world.gd:814-843`) and nothing had ever disabled its `cast_shadow`, so every cascade re-drew the
whole island. The water plane is the same shape of mistake. Both now have
`cast_shadow = SHADOW_CASTING_SETTING_OFF` (`world.gd:844-852`, `world.gd:915-919`): they still
*receive* every tree, hut and jetty shadow, they just stop casting a silhouette that a smooth
heightmap and a flat plane do not have.

Measured on the same instrument (`docs/evidence/polish/cut3/ab/attribution.tsv`, save md5 unchanged):

| metric | baseline | after cut 1 | after cut 2 | budget |
|---|---|---|---|---|
| primitives median | 329,582 | 273,406 | **159,706** (-51.5%) | <= 230k |
| draw calls median | 258 | 189 | **187** (-27.5%) | <= 100 |
| fps median / min | 60 / 59 | 60 / 59 | 60 / 59 | >= 58 / >= 48 |
| VRAM median | 212.7 MB | 212.7 MB | 212.7 MB | < 250 MB |

The primitive budget is met with room to spare, which is exactly the headroom the Phase 2 look pass
needs. Draw calls are not: 187 against ~100. With shadows off the same build reports 158, so the main
pass itself is over budget before a single shadow is drawn, and 158 does not reconcile with what the
world is built from: a boot census counts 28 instanced layers (`mm-layers.txt`), `world.gd` creates
six `MeshInstance3D` nodes in total, plus terrain, water and sky. That is a few dozen, not 158, and
the difference has not been attributed. The obvious candidates are the code-built HUD (every Control
in the canvas item list is its own draw) and the sky/cloud shells, but a first attempt to explain
this line as "many separate kit nodes" was wrong - the code does not contain many separate kit nodes
- so the number stays unexplained rather than confidently wrong. The instrument that would settle it
is two more A/B toggles in the existing block at `world.gd:563-596` (`--nohud`, `--nokit`), one build
and two 90-second runs. This is the open item for Phase 1, and it is the reason Phase 1 is reported
as partially green rather than green.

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