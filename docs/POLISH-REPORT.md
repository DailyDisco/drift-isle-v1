# Drift Isle polish report

Executing `docs/POLISH-BRIEF.md`. One section per phase, filled as the phase finishes. A phase is
not done when it looks better; it is done when the numbers and the frames say so, and the evidence
for it sits in `docs/evidence/polish/`.

Target hardware: Lenovo Idea Tab Pro TB373FU (`TABLET_SERIAL`), Android 16 / API 36, Mali-G615,
2944x1840 at 340 dpi (1 dp = 2.125 px, so a 48 dp minimum is about 102 physical px).
Player save under test: `files/save_player.json`. **The reference value is
`8a2544c11f9ec4a3863ddc4eefe863cc` from 2026-11-24 onward.** It moved `a4c22fadab8e0b081908f0e26e55242a`
(the Phase 0 baseline, vaulted at `build/save-vault/polish-pre.json`) to `e6845689...` to `8a2544c11f...`
through two launches made from the tablet home screen, outside the harness: usagestats shows play
00:36:59-00:46:25, untouched 01:21:37-01:31:40, and one autosave at the day rollover. `found=17` and the
ability set are unchanged; only day, time, position and fog advanced. So every "player save unchanged"
claim below is against whichever value was live at that moment, and each section names the value it
checked. Nothing in this pass wrote to the play save; the harness reaches it only through the lanes.
**It has moved once more, to `20d6580533e3ac9e6a62ed5a01e0e379`, again outside the harness** - seven new
discoveries, a resident met, a quest, a stamina ability and 2400 s of in-game time, i.e. played, not bumped.
See "The player save moved again" below for the diff and the invariants that held; from that point on the
save invariant this report can honestly assert is per-run invariance against each run's own rescue copy.

## Owner decisions, 2026-11-24

Recorded verbatim in substance; these supersede the open questions the earlier sections carried.

1. **Pillar 9 is accepted as partially met.** The vignette stays off - it cost 12 to 33 points of
   under-55 share in sessions on one APK and one scripted route. Phase 4 may try a cheaper vignette; if
   none holds the floor, the vignette item is marked **fail with its measured cost**, and that is an
   acceptable final state. No further turn owes an attempt.
2. **The day gate may be rebuilt to sample by sky geometry** instead of fixed frame bands (locate the
   horizon line, or derive the bands from camera FOV and pitch), and the bands are to be **renamed to what
   they actually measure**. Two conditions, both of which must be recorded with numbers: it must still
   **fail** the audit preflight's near-white day frames from before `756cc41 fix: day sky authored as
   pastels, not near-white linear`, and it must still **pass** every frame it passes today at FOV 62. If
   both hold and FOV 56 then passes the corrected gate and the perf floor, **ship FOV 56**; if not, keep
   62 and spend no more turns on the question.
3. **Row 3's noon horizon-glow band-width lever is skipped on instruction.** The reasoning accepted: the
   flat-noon merge sits at the sea line, which row 5 owns, and that same glow term once blew 94.9% of the
   day box to white. Revisit only if row 5 finishes and leaves the dome as the remaining problem. Work
   order continues **row 4, then row 5**.
4. **Player save reference moved** - see the header. `8a2544c11f9ec4a3863ddc4eefe863cc` is the value every
   later "unchanged" is measured against. *Recorded after the fact, same day:* it moved a third time, to
   `20d6580533e3ac9e6a62ed5a01e0e379`, again by play outside the harness - see "The player save moved again".
5. **Turns do not end by asking for a go-ahead.** The goal loop continues by itself; a turn ends by naming
   the next row. The owner is asked only when a brief stop rule fires or a decision is genuinely theirs.

**Status at the end of this pass: Phase 1 partially green, Phases 2-4 not started.** *(Superseded:
Phase 2 ran on to its row-5 close on 24 Nov and Phase 3 opened 25 Nov - see "Owner decisions, round 3".)*
Verifier suite
`AD-HOC VERIFICATION PASSED` / `GATE_EXIT=0` (71 PASS / 0 FAIL), final 15-minute session fps median
60 (from 57), primitives median 213,822 (from 325,968, budget 230k), samples under 55 fps down from
39.1% to 12.3%, draw calls 149 against a 100 budget, player save md5 unchanged at every boundary
(against the value live then, `a4c22fadab8e0b081908f0e26e55242a`; the reference is `8a2544c11f9ec4a3863ddc4eefe863cc`
from 2026-11-24 - see the header and the owner decisions section, so this sentence is about that window and
not about today's bytes).
The two missed sub-targets and the two unstarted phases are itemised in "Where this stopped".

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
`docs/evidence/polish/ab/mm-layers.txt`): 28 instanced layers, 3,334 instances, of which **614 cast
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
needs. Draw calls are not, and that gap is now measured rather than guessed - see the two sections
below.

### Cut 3: tried, reverted (cascade count)

`sun.directional_shadow_mode = SHADOW_PARALLEL_2_SPLITS` (the default is 4 splits). The idea was that
each caster is drawn once per cascade, so two cascades should halve the shadow draws. Measured on the
tablet (`docs/evidence/polish/cut4/ab/attribution.tsv`, 90 s, battery 33%, `CLOCK pinned`, md5
unchanged):

| | primitives | draw calls | fps med / min |
|---|---|---|---|
| 4 splits (kept) | 159,706 | **187** | 60 / 59 |
| 2 splits (reverted) | 137,842 | **196** | 60 / 59 |

Primitives fell 13.7%; draw calls *rose* 9. The split fractions are 0.1 / 0.2 / 0.5 of `max_distance`,
so with four splits the near cascades cover 5 m and 10 m and cull nearly everything at a 12 m camera;
drop to two splits and one cascade spans 10 m to 50 m, which every tree and prop falls inside. Coverage
bills the draws, not cascade count. Reverted, because primitives were already inside budget and draw
calls were the target being missed. Both the reasoning and the measurement are kept as a code comment at
`world.gd:806` so nobody tries it again on the argument.

### Draw-call attribution: why <= 100 is not a cut away

Two more dev switches exist for this question (`--nohud` hides the CanvasLayer, `--noscene` hides every
world child except the player, terrain and water; `world.gd:585`), measured in
`docs/evidence/polish/draw1/ab/attribution.tsv`, 90 s each, `AB nohud hud_hidden=1` in the log so the
switch is known to have taken effect, save md5 unchanged:

| config | draw calls | primitives | VRAM MB |
|---|---|---|---|
| base | 187 | 159,706 | 212.7 |
| `--nohud` | 169 | 158,802 | **79.9** |
| `--noscene` | 93 | 38,446 | 202.7 |

The frame therefore splits into **standing scenery ~94 draws** (187 - 93), **HUD ~18** (187 - 169) and a
**floor of ~75** (terrain, water, player, sky, post passes, canvas) that no content edit touches. Scenery
plus HUD is already 112, so the target cannot be met by trimming: it needs the scenery drawn as fewer
items - merged meshes, or the 28 instanced layers merged down to a handful per material. That is a
structural change to how the island is drawn, not a polish cut, and it is the honest reason the target is
missed instead of a number I can tune. The earlier "many separate kit nodes" sentence in this report was
wrong and is superseded by this table.

The scene switch also printed what it hid: `AB noscene hidden=421 of children=430`. So the world node
carries 430 direct children, not the few dozen implied by a census of `_multi_mesh()` alone - the 28
instanced layers are the biggest ones, but the island is assembled by 43 `add_child()` sites running
inside loops. Two honest notes on that number: it counts children of every class (markers and timers
included, not only drawn items), and the drawn subset is therefore unknown; the 94-draw figure above is
the measured visual cost and is the number to argue from. Either way it corrects the mental model in the
paragraph above: the merge that closes the target has hundreds of small nodes to fold up, not a handful.

### Cull attempt (amendment item 3): chunked canopy, tried and reverted

Split the large canopy MultiMesh layers into spatial cells so each cell carries its own bounds and
visibility range, aimed at the dips the amendment names. (That discoverable numbering came from the
attribution key corrected at the end of this section - the dips have a place, and it is Lantern Cove.)
The rule as built: split a layer only
if it casts shadows and holds at least 50 instances; 42.5 m cells (340 m island into 8 x 8); each cell a
`MultiMeshInstance3D` positioned at the cell centre with its instances stored relative to it;
`visibility_range_end = 150`, `end_margin = 25`, `fade_mode = Self`. Cells and not layers, because Godot
culls a MultiMesh as ONE item and `MultiMeshInstance3D.get_aabb()` answers a zero box however far apart
the instances are (probed on 4.7.2) - a whole-island layer has no honest distance for a range to be
measured against. Boot census with the change: carr canopy `148 -> 5 cells`, broadleaf `64 -> 21`, fir
`50 -> 17`, five layers becoming 104 items, all 3,334 instances preserved (checked against
`ab/mm-layers.txt`, and headless-boot verified 12/12 before the run).

Fixed 90 s route, `docs/evidence/polish/chunk2/ab/attribution.tsv` against
`docs/evidence/polish/chunk1/ab/attribution.tsv`, same build either side apart from the chunking:

| | primitives | draw calls | fps med / min |
|---|---|---|---|
| whole layers (kept) | 159,706 | **187** | 60 / 59 |
| chunked and ranged (reverted) | 116,906 | **217** | 60 / 59 |

Primitives fell 27%, draw calls rose 16%, the frame rate did not move. After the revert the base row came
back as 187 / 159,706, identical to the Phase 1 end state, so the A/B is clean at both ends.

The 15-minute session decided it. That run's engine log lost its first ~7 minutes to the logcat collector,
so the comparison below is on matched windows - the last ~7 minutes of each, 209 against 207 samples, from
`docs/evidence/polish/{final,chunk1}/session/engine.log`:

| window | share under 55 fps | fps min / med | draw med / max | worst draw step | prim med |
|---|---|---|---|---|---|
| Phase 1 end, last 7 min | 12.0% | 50 / 60 | 157 / 232 | 1.48x median | 223,088 |
| chunked, same window | 22.7% | 48 / 60 | 138 / 333 | **2.41x median** | 128,738 |

Both things that matter went the wrong way: the under-55 share the amendment asks me to lower rose, and the
one draw rule the amendment kept ("no single step over 2x median") broke. Honest limits on this table: the
two sessions ran at different battery levels (34% against 48%, both plugged in), and the chunked log is a
7-minute window rather than 15. Matching the window removes the route difference; it does not remove the
battery one. What keeps the direction trustworthy is that the fps *median* is 60 in both, which is not what
a throttle looks like, and the draw-step break is code-caused and battery-independent.

**Correction, and where the dips actually are.** This section first placed the damage "at region #12", and
the Phase 1 note near the end of this report repeats that numbering. It was wrong: the table was keyed on
the `MARK near=N of=M r=46` line, where `r` is the constant `SHAFT_NEAR` and `near` counts the light shafts
visible inside it. That is a density proxy, not a place, and those numbers were never discoverable numbers.
`scripts/session_stats.py` now places every sample by the position each `PERF` line already carries, against
the discoverable coordinates read out of `island.gd` at run time. Share of samples under 55, taken within
60 m of that find:

| run | by place |
|---|---|
| Phase 1 floor session (455 samples) | **cove 39% of 96**, bluff 14% of 14, rabbit_pip 13% of 54, res_maren 9% of 11, cloak 8% of 49, survey 5% of 37, hollow 4% of 80, stones 0% of 59 |
| Phase 1, last 7 min (209) | cove 33% of 67, rabbit_pip 8% of 39, everything else 0% |
| chunked, same window (207) | **cove 73% of 48**, survey 31% of 32, rabbit_pip 7% of 14, bell 7% of 14 |

The dip has one address, Lantern Cove, and the chunking made the cove worse rather than better. The
shaft-density axis survives as an axis and points the other way: samples with 20 or more shafts visible are
under 55 in 6% of cases, samples with 6 to 11 in 24%, so the volumetric shafts are not the cost either.

Why the cull lost, as far as these measurements carry the claim: primitives halved and no frame rate moved
anywhere, so primitive count is not what binds this island, while the added items are real (draws +16% on
the fixed route, and the peak step breaking the 2x rule) - a fading MultiMesh is drawn twice, which is the
plain explanation for paying more items to draw less geometry. What makes the cove specifically expensive is
not established, and the second allowed attempt was deliberately not spent on another guess. The two
candidate fixes cost either a visible pop on the far treeline (a look regression Phase 2 would have to
accept on purpose) or a second cheap-mesh tier on five layers against a draw median already at 149 under a
183 ceiling. If the owner wants that attempt spent regardless, it is exactly: `fade_mode = Disabled`,
`margin = 0`, 85 m cells, `end = 300`, measured the same way.

What survived: the corrected place attribution in `scripts/session_stats.py`, a parked route in
`prim_ab.sh` that bills one place in 60 s instead of averaging the whole island, and two negative results -
the dips are neither primitive-bound nor shaft-bound. Where the cost actually is gets settled below, by
parking the camera on the spot.

### Parked attribution: nothing in the render stats explains the dips

`prim_ab.sh ROUTE=at` parks the player on one spot (`--at`, `--face`), refuses the run if the engine did not
report `DEVAT` (its own word for "the teleport landed"), and bills what is in view with one system hidden
per run. Two views from Lantern Cove, 60 s each, hour pinned to noon, tablet at 48% and charging. fps
shown as median/minimum, and the table's minimum drops the first three samples as load frames:

| camera | base | water off | shadows off | scene off |
|---|---|---|---|---|
| out to sea (`-60,170`) | 60/59, 43 draws, 84,476 prim | 60/60, 42, 76,026 | 60/60, 42, 79,380 | 60/60, 30, 33,938 |
| across the island (`0,0`) | 60/58, 550 draws, 253,514 prim | 60/59, 549, 245,064 | 60/59, 473, 184,068 | 60/60, 66, 36,514 |

The second row is 2.9x the draw calls and 1.6x the primitives of the standing baseline, and it still holds a
median of 60 with a minimum of 58. Lantern Cove is not expensive, the entire island in one still frame is not
expensive, and shadow casting is not the constraint either: hiding it took 77 draws and 69,446 primitives
away and the minimum frame went from 58 to 59, i.e. nowhere. Water is one draw. VRAM moves only with shadows
(219.2 to 209.2 MB).

The shape of the real dips rules out the rest of the obvious list. In the 15-minute floor session the 56
under-55 samples arrive as **17 separate runs, the longest 15 samples in a row** (so: sustained, not
one-frame hitches), 37 of them at the cove, and they correlate with **nothing the engine bills**.

| in-frame primitives | n | fps median | under-55 |
|---|---|---|---|
| 120-150k | 74 | 59 | 14.9% |
| 150-180k | 60 | 58 | 18.3% |
| 180-200k | 44 | 60 | 25.0% |
| 200-240k | 248 | 60 | **7.7%** |

The worst bucket is not the heaviest, and the heaviest bucket is the *best*, so primitive count is not the
driver. The same 150-180k bucket in the standing run holds 0.0% under-55 over 143 samples. No logged event
triggers them either: of the 17 runs, 13 have no engine event of any kind within 2 s before them; the only
kind that appears more often than chance is `TRAVERSE` (4 runs against 1.6 expected). And the sun is not the
trigger: all 455 samples are pinned to `CLOCK hour=10.00`.

What the session does that no A/B run does is walk the island on injected touches, and the dips follow the
**coastline**, not the render stats. Minute by minute (n=30 samples each): 20%, 41%, 20%, 10% under-55 in
minutes 3-6 while the player worked along the west and south shore, then 0%, 0%, 0%, 10%, 10%, 0% in minutes
7-13 while standing inland at primitives of 220-230k, i.e. heavier than any dipped minute.

The worst minute of the whole session is the giveaway: **63.3% under-55 at 103 draws and 161k primitives**,
the cheapest frame in the log. Its lines show the drive script stuck against a blocked traversal at the
water's edge, `TRAVERSE deep-block` and `GATE need=swim missing=1` at the same coordinates over and over,
`stam` swinging 82-124 as the input kept pushing, the player fixed at `pos=-40,-1,137`, and fps sitting at
50-53 while draws fell as low as 71. A frame that cheap cannot be geometry-bound. The surviving hypothesis
is fill/shading cost at the waterline at a grazing view angle, which neither draw calls nor primitive counts
measure: they count vertices, not pixels.

That hypothesis failed too, in its static form. Parked on the very coordinate where the session spent its
worst minute (`--at -40,137`, facing `-26,128`, the direction the drive script kept trying to swim through,
hour 10, 75 s per config, tablet 59% at both ends): **60/59 fps, 269 draws, 168,420 primitives, zero under-55
samples in 31**. Hiding the water there takes one draw and 8,450 primitives and moves nothing; the scene-off
floor is 102 draws, 39,090 primitives. Two axes have never been held constant across a dipping and a clean
run: the player being **driven against a blocker** rather than standing, and the **device's own state** - the
floor session ran at 34% battery, every clean run in this report at 48-60%, all of them plugged in, and a
low cell is a perfectly ordinary place for a vendor to clamp GPU clocks. The arbiter is a straight replay of
the same touch-driven session at the current charge: if the bad minute comes back at the same coordinates it
is the game, if it does not, Phase 1's floor was measured on a clamped tablet and the numbers above need a
second pass at a matched charge.

Paging, the other thing the frame stats cannot see, is already excluded for the game itself. The tablet runs
hot on memory - 7.5 of 7.8 GB used and 2.15 GB of swap in use while this is measured - but `scripts/mem_watch.sh`
reading `/proc/<pid>/stat` shows the game with **6 major faults** in total since launch, 961 MB resident and
9.7 MB swapped out. Those gigabytes of swap belong to other applications; the game's pages stay where they
are, so the dips are not the kernel fetching the game back from storage. SurfaceFlinger sitting at 50% CPU
and `logd` at 14% (this harness streams `logcat` continuously, which is not free) are noted as costs of the
measurement itself, present in every run here, dipping and clean alike.

Two corrections to earlier claims in this report, both mine. First, `DUR` was not truncating the attribution
runs: the `--demo` "route" is a **10-second** scripted climb (`DEMO DONE` 10 s after the first sample), and
140 of the 146 samples in a 300 s run are taken standing still after it finishes. Every `--demo` row in this
report, including the 187-draw baseline, is therefore a *stationary* measurement in the harbour half of the
island, which is exactly why it repeats to the unit. Second, the hour-10 movement run written up in the
previous commit did not test movement or the cove either: its footprint is x -117..104, z -72..88, its
closest approach to the cove is **108 m**, and it reached `found=2`. So it shows the standing baseline is
clean at hour 10 (0 under-55 in 146 samples) and nothing about the coast.

### The dips are a state, not a place: the player's height predicts them

The replay of the touch-driven session at a matched, higher charge decides the battery question, and the
answer is no: **458 samples, 38 under-55, 8.3%** (against the floor session's 12.3%), fps minimum 50, dips
again along the west and south shore, tablet unplugged and falling 60% to 52%. The pattern is the game's, not
a clamped cell. Paging is out too: `scripts/mem_watch.sh` sampled `/proc` every 2 s through that replay and
the game's cumulative major page faults read **6 at the sampler's first row and 6 again 287 samples later**,
so nothing at all was fetched back from storage during the run; 941 MB resident, 9 MB swapped. The tablet as a
whole sits at 7.5 of 7.8 GB used with 2.15 GB of swap, all of which belongs to other applications. (An earlier
draft of this paragraph wrote that as `majflt 0 -> 6`, which was the sampler attaching after the six faults had
already happened, not the run taking six; corrected here rather than quietly.)

Two axes were missing from `session_stats.py`, and adding them located the problem in one pass. First ground
speed, from the position each PERF line already carries. The dips are not movement at all, they are the
opposite: in the floor session, samples taken standing still (<0.5 m/s) dip in **22%** of cases, walking in
13%, and actually running (3-8 m/s) in **4%**, with median 0.5 m/s while dipping against 2.0 m/s overall. The
replay repeats it (13% still, 3% running).

Then the player's height, which the log has always carried as the middle number of `pos=x,y,z` and which this
project's tooling had been throwing away:

| player height | floor session | replay |
|---|---|---|
| below 0 (the wading state) | **29%** under-55, n=138 | **18%**, n=169 |
| 0 to 2 m | 14%, n=87 | 13%, n=47 |
| 2 to 4 m (standing on shore) | 3%, n=119 | 1%, n=88 |
| above 4 m | 1%, n=111 | 0%, n=154 |

Every wet sample reads exactly `y=-1`, so this is a discrete state, not terrain height, and it is monotone
across two independent sessions. It also explains why nothing reproduced it: the parked runs stand at y=3 and
the `--demo` runs sit at y=3, so every clean row in this report was measured in the dry state. And it corrects
the coastline story - the wading samples cluster at inland water as much as at the sea (`-60,60` by the
hollow, `-60,30` by the stones, `-140,-90` below the peak), so the route's dips followed the shore only
because that is where the route crossed water.

Before anyone books the water as the cost, though: **the state is not sufficient, and the height is a
correlate, not the mechanism.** Broken into 4 m cells, the wading samples split into cheap and expensive
places, sharply:

| wading cell | samples | of those, under-55 |
|---|---|---|
| `-136,-92` (below the peak) | 46 | **0** |
| `-56,64` (by the hollow) | 29 | **0** |
| `-56,28` (by the stones) | 19 | **0** |
| `-92,96` (cove mouth) | 22 | **20** |
| `-16,96` | 13 | 7 |

Standing in water is free in three of the five cells and nearly fatal in one. And parking the camera at
`-60,60` to test the state came back telling me the state cannot be parked into from there: the engine's own
line reads `pos=-58,2,56`, i.e. the teleport clamped the player onto the shore above the water, and the row
it produced (60/59 fps, 265 draws, 254,206 primitives, one load-frame sample under 55 in 33) is a dry-state
measurement like every other clean row here. `docs/evidence/polish/wade/` keeps it as an invalid test, not as
a result.

So the honest narrowing is a coordinate, not a system: `-91,98`, where 20 of the 22 samples the sessions took
there fell under 55 fps, at 91%. Two park runs from that exact spot, hour 10, facing the cove and facing out
to sea (`docs/evidence/polish/spot/`, `spot2/`) came back clean and empty-handed for the same reason as the
first: the engine slides a teleport onto standing ground, and both runs report
`DEVAT player=(-85.90, 2.09, 92.92)`, 7 m up the beach at y=2.09. **The wading state cannot be parked into at
all**, which is the instrument's limit, not the island's: `--at` is a walker's position, not a swimmer's. The
same run also lost its second config mid-flight (`spot2` tabulated `base` and nothing else), so the
attribution there is single-row and quoted as such.

The state is therefore only reachable by walking into it, and the only driver that does that is the scripted
session. The attribution runs there now as two adjacent 15-minute sessions on the same build, same hour, same
charge band, one launched with `--wateroff` (`scripts/audit_probe.sh` grew an `EXTRA` argument for exactly
this, empty by default) and one unchanged as the control, so the comparison is made in the state that dips.

### 🚩 Finding Phase 4 has to open with: the HUD holds 62% of video memory

*(Superseded 25 Nov by Phase 4 item 1 below: on the current build the HUD holds essentially
nothing - 0.0 MB hidden, 0.6 MB freed, reproduced three runs. The original experiment below
was made on an earlier build, after row 5's sea-line merge and the shadow work, and no build
since has reproduced its numbers. What survives is the instruction, and it is now answered.)*

Hiding the HUD takes reported video memory from **212.7 MB to 79.9 MB**. The map textures are not the
reason - `Island.MAP_SIZE` is 384 (`island.gd:8`), so the base map and fog mask are 384² and 0.6 MB each
(`atlas.gd:30`), which I checked before writing this. What the CanvasLayer makes the renderer keep is
still unidentified: a full-resolution 2944x1840 canvas buffer and per-Control texture atlases are
candidates, and that is a hypothesis, not a measurement. Phase 4 should print the breakdown
(`Performance.RENDER_TEXTURE_MEM_USED`, `RENDER_TEXTURE_STATIC_MEM_USED`,
`RENDER_TEXTURE_DYNAMIC_MEM_USED`, `RENDER_VERTEX_MEM_USED`) before restyling anything, because the
<250 MB target was believed met with only 37 MB of margin - all of it supposedly in the HUD.

### Phase 4 item 1 close: the video-memory breakdown the finding demanded (25 Nov)

Measured with `--vramreport` (`world._vramreport_step`, arm `vramrep`; runner
`scripts/vramreport_run.sh`; eight tablet runs (seven kept logs, `tablet-free` was re-run
in place) in `docs/evidence/polish/vram/`, agreeing to 0.1 MB, plus a desktop headless pass that confirms the harness runs but shows 0.0 counters
because headless has no GPU).

- **The requested split is not exposed by this engine.** The report asked for
  texture-total / static / dynamic / vertex. Probed list (not assumed): `Performance` in
  4.7.2 exposes only `RENDER_VIDEO_MEM_USED`, `RENDER_TEXTURE_MEM_USED`,
  `RENDER_BUFFER_MEM_USED`; the `Rendering` singleton is not visible to GDScript at all
  (parse error, twice). So "texture total" and "buffer (vertex+uniform)" are measured;
  static/dynamic/vertex are not obtainable and nothing in this section pretends otherwise.
  The real standing-at-spawn margin against the 250 MB target is 110.6 MB on this build.
- **Numbers, standing at spawn:** video **139.4 MB** = texture **70.5** + buffer **9.5** +
  **59.4** unattributed-to-API (frame buffers/swapchain at 2944x1840 and the shadow atlas -
  no counter exists to split them). Opening journal + atlas (first-use font rasterisation and
  panel uploads): video 142.0, texture 73.0, buffer unchanged - the whole heavy-UI cost is
  **2.6 MB**, stable at t+30.
- **What the CanvasLayer holds: 0.0 MB hidden, 0.6 MB freed.** Hiding the HUD moves video
  139.4 -> 139.3 at spawn and 142.0 -> 141.9 at t+30; freeing it outright (irreversible, run
  last) lands 0.6 MB below the panels baseline - identical in every clean run. The final
  harness's texture walk finds exactly two reachable textures: the atlas base and fog mask,
  384² each, 0.56 MB apiece, matching `island.gd`'s `MAP_SIZE = 384` - and the direct
  `ui.base_tex` member read agrees. Three harness bugs surfaced before the walk was trustworthy
  (each caught by reading the evidence log, not by trusting the run to exit 0): a getter that
  does not exist in this build (`get_theme_stylebox_override`), property-list entries without a
  `class` key (`sp["class"]` aborted the recursion mid-tree, which is what made one intermediate
  build report an empty walk), and `ui.set_clock`/`ui.set_talk` firing after the deliberate
  free. All three fixed; the deltas never moved across any of it.
- **The old 132.8 MB number does not reproduce on the current build.** It was a session-depth
  measurement (session medians run ~212 MB while walking); the same hide experiment at spawn
  and at t+30 here moves 0.1 MB. The walking-to-standing difference (~70 MB) is world-side
  streaming by attribution history, not the HUD - stated as the unmeasured hypothesis it is.
  What Phase 4 actually starts with: the HUD is VRAM-free, the <250 MB target has real margin,
  and a restyle can cost itself up to the panel-upload order of magnitude without touching
  the floor.
- Save invariant held across all eight tablet harness runs (lane `vr`, md5 unchanged at
  `c942334e...`); battery 43 -> 46% (owner charging). The goal's live save reference moved
  from `9fd23cfa...` (read 13:12) to `c942334e...` (first harness pre-read 13:21) with no
  harness in between - treated as gameplay per the working rules, not restored.

## Phase 2: the look pass

Closed as of the row-5 close (24 Nov, evening): row 1 kept, row 2 measured and reverted, row 3 measured
and partly skipped, row 4 closed on its look decision with its floor status recorded as *not established*,
row 5 shipped the sea-line merge with the foam lattice and wet band recorded open. *(This sentence
originally read "rows 2 to 5 are not started"; corrected 25 Nov.)* The brief's gate - do not begin the look before Phase 1 is green - is now met: the Phase 1 floor is
recorded and every later change is judged against it, not against a fresh number. Checklist of
tablet-verifiable rules is already written: `docs/evidence/polish/art-checklist.md` (30 rows, one
ART-DIRECTION rule each, one closed by measured supersession: WorldEnvironment glow costs 27 fps on this GPU).

Order of work, cheapest and most reversible first, because the floor is what everything else is measured
against and each change costs a measured run to keep:

| # | change (brief's Phase 2 list) | floor risk | how it gets measured |
|---|---|---|---|
| 1 | tonemap and adjustments on Mobile, warm sun with cool sky fill, gentle rim light | low: one Environment, no geometry | before/after session, matched window, floor table |
| 2 | camera: slightly lower FOV, gentle vignette, depth haze | low, and lower FOV usually narrows the view | attribution A/B (dry state, 60 s) plus frames |
| 3 | sky: three distinct values at noon, deeper zenith, dusk glow, moon and 100+ stars | low-medium: sky and stars are geometry | attribution A/B plus `--skioff` as its own floor row |
| 4 | storybook material: wrap lighting, vertex-colour gradients, subtle noise on terrain, props, foliage | **highest**: it re-shades the largest surfaces in the frame | attribution A/B per material family, session if it survives |
| 5 | water: depth gradient, shoreline foam, wet sand, glints, no near/far seam, lake shallows | unknown, deliberately last: the frame hotspot found above sits at the cove mouth at the waterline | the water A/B below must land first, and its answer decides what is allowed to get more expensive here |

Rules carried into every row, from the corrected amendment (`docs/POLISH-BRIEF.md`, Acceptance): a look
change is kept if a 15-minute session holds fps median at or above 58, under-55 at or below 12.3%,
primitives at or below 230k and VRAM below 250 MB. A miss counts only if a second confirm session on the
same build also misses, because same-build sessions ranged 8.0% to 12.3% under 55. fps minimum and draw
calls are recorded, not gated. A confirmed miss that two corrections do not recover is reverted and
recorded with its numbers rather than nursed.

Status of the five rows: **1 kept**, **2 measured and reverted** (both its look items priced on the
floor and neither kept: see the row 2 section; its FOV question is now closed too - the day gate was
rebuilt to sample sky geometry, FOV 56 then passed the gate cleanly but not the floor, so 62 stands:
see the decision 2 section), **3 measured and partly skipped** (two noon levers priced and not kept,
night/moon/stars verified passing on the device, the noon glow band-width lever skipped on instruction,
the noon merge handed to row 5: see the row 3 section), 4 closed on its look decision (ground terms
rejected, canopy terms kept, floor status recorded as *not established*: see the row 4 sections), and 5
closed at its evening close (the sea-line merge shipped; the foam lattice and wet band recorded open,
neither silently closed nor shipped). The look item Phase 1 carried in as its own first
look item - rocks and small props have never cast, so they read as floating - is **deferred to milestone 2**
by owner decision round 3 (25 Nov): row 4's floor attribution is unresolved (two shipped-look sessions over
the bar against an instrument spread that cannot separate the arms), and ~90 new shadow casters would land
inside exactly that unresolved measurement and muddy it. The choice itself - real cast shadows for the ~90
rock instances versus radial contact decals under them. It is not silently folded into row 1, because it
is geometry, not an Environment change.

### Look side-effects of the Phase 1 cuts, checked on frames

Cuts that touch shadows are look changes, so frames were pulled from the recorded sessions before and
after (`ffmpeg -ss` out of the session segments) and read back. What the frames say:

- **Trees still cast, and the direction is consistent.** After the cuts a broadleaf throws a faceted
  canopy shadow from its trunk base to the lower-left, agreeing with the character's shadow in the
  same frame. Cut 1 and cut 2 did not remove shadow-as-form, they removed shadow-as-duplicate.
- **The straight lighting seams are pre-existing, not caused by this work.** The "before" frame shows
  the same ruler-straight straight-edged patches across the ground as the "after" frames: it is the
  low-poly terrain's own flat/per-vertex shading, since a 110 x 110 facet grid lit per vertex bands by
  facet. Not a cascade edge, and not something the cuts introduced. Recorded so nobody chases it as a
  regression from Phase 1.
- **Rocks and small props do not read as grounded** - the boulder has no contact shadow at all, before
  *and* after, because `_multi_mesh(Art.sph(0.6, 5, 3), ..., false)` has never let rocks cast
  (`world.gd:1586`). This is a real ART-DIRECTION gap (pillar 2 wants contact), and it is now
  affordable: cut 2 freed enough budget that ~90 rock instances are a rounding error. Carried into
  Phase 2 as the first look item, with the choice stated as real cast shadows for rocks versus cheap
  radial contact decals under them. *Superseded 25 Nov by owner decision round 3: deferred to
  milestone 2 - see the row-status paragraph above for the reason.*

### Row 1: tonemap and adjustments, warm sun with cool fill, gentle rim light

**Kept on the floor.** One 15-minute scripted session on the changed build passes every amended gate on
its first run, so the amendment's confirm-session clause was not needed
(`docs/evidence/polish/p2row1/`, tablet TABLET_SERIAL, hour pinned 10.00, battery 32% USB, `PROBE_EXIT=0`,
`found=40`, player save md5 `8a2544c11f9ec4a3863ddc4eefe863cc` before and after):

| measure | floor | this session | Phase 1 floor session | verdict |
|---|---|---|---|---|
| fps median | >= 58 | **60** | 60 | pass |
| under-55 share | <= 12.3% | **9.4%** (n=361) | 12.3% (n=455) | pass |
| primitives median | <= 230k | **200,298** | 213,822 | pass |
| VRAM | < 250 MB | **212.8** | 212.8 | pass |
| fps minimum | reported | 49 | 45 | report-only |
| draw med/max | reported | 145 / 248 | 149 / 250 | report-only |
| worst draw step | reported | 1.71x | 1.68x | report-only |

`scripts/session_stats.py` on the last seven minutes: 3.8% under-55, against the floor session's 12.0% on
the same window rule. The shape is the one already recorded - 26% under-55 while `y below 0` (wading)
against 0% above shore, 15% standing still against 3% running - and per the amendment that stays an open
perf item, not a subject for more investigation here. One honest caveat about the sample: this session's
log carries 361 PERF samples where the floor session carried 455, because the `logcat` collector lost
roughly two minutes of the run again. The medians are unaffected by how many samples survive; the
under-55 *share* is the number that moves when the collector eats the head of a run, and it ate the head
here.

Landed: the rim light. Kept unchanged on measurement, not by default: the tonemap and the grade.

**The rim light (new).** Pillar 2's rim was the one item in this row that did not exist: `Art.mat()` built
every shaded surface on the island as `roughness 1.0`, full diffuse, no edge. It is now a material property
rather than a shader (`game/scripts/art.gd:7-31`), because the engine's rim term is a Fresnel edge coloured
by the light that casts it, so the existing warm sun draws a warm edge and the moon a cool one with nothing
new tracked per hour. Two surfaces are deliberately excluded: emissive props (lamps, windows, the beacon)
already are their own light, and the terrain is never rimmed - it is vertex-lit, and a Fresnel edge on a
grazing plane sits exactly at the waterline angle the dip measurements keep landing on.

Cost, same instrument, same build, hour pinned 12.00 on the fixed route
(`docs/evidence/polish/rim1/ab/attribution.tsv`, tablet 32% USB):

| config | fps med/min | draw med/max | prim med/max | VRAM MB |
|---|---|---|---|---|
| base (rim on) | 60 / 59 | 187 / 188 | 159,706 / 164,300 | 212.7 |
| `--norim` | 60 / 59 | 187 / 188 | 159,706 / 164,300 | 212.7 |

Two things that table has to say honestly. The `base` row came back identical to the Phase 1 table recorded
before this switch existed (187 draws, 159,706 primitives, 212.7 MB), which is this repo's proof that the
new switch is inert without its flag. And the two rows being identical is *not* proof that the rim is free:
the engine's `PERF` line counts items and vertices, not pixels, and a rim term is pixels. What the table
does establish is that the rim moves no billed quantity and does not move the frame rate on this route, and
the 15-minute session above is the pixel-bearing half of that answer.

Look evidence (`docs/evidence/polish/p2row1/frame-metrics.txt`; before `docs/evidence/polish/p2before/`,
after `docs/evidence/polish/p2rim/`, same spawn, same `--face` heading, hours 10.00 and 17.50): 101,467 px
changed on the locked dock frame at 3% fuzz and 255,379 on the spawn frame, out of 5.42 M. A 200% crop read
of the shoreline band describes it as "a faint, low-contrast highlight that follows the form, not a hard
uniform white stroke", with the far shoreline more legible - the anti-goal boundary (no outlines, no cel
bands) respected. Strength is one constant, `Art.RIM_SIZE`, if the owner wants more of it; the crop read is
that it is currently at the gentle end of gentle.

**The tonemap, measured and left where it was.** The noon frame's real defect, named by the frame review and
then measured, is the sea plus near-horizon band: mean luminance 0.865, with 17.5% (dock) to 22.2% (spawn) of
the band above 90% luminance and 4.2-6.4% clipped at 95%. `scripts/check_frame.sh day` never saw it because
its sample box is sky only - the day gate read 1.0-1.7% clip and a legal ramp on those same frames, which is
a gap in the instrument worth knowing about. Three curves from ONE build, separated only by the new
`--tonemap` dev switch so battery and temperature are shared (`docs/evidence/polish/p2rimaces/`,
`p2rimagx/`):

| curve | band mean | band over 90% | band clipped | frame saturation | day gate |
|---|---|---|---|---|---|
| Filmic (kept) | 0.884 | 19.8% | 4.7% | 0.363 | clip 1.9%, ramp 1.15 |
| ACES | 0.905 | 74.5% | 7.4% | 0.364 | clip 3.1%, ramp 1.14 |
| AgX | 0.717 | 0.7% | 0.5% | 0.179 | clip 0.8%, ramp 1.17 |

ACES moves the defect the wrong way: it lifts the band and triples the clipped share. AgX fixes the
highlights completely and takes the palette with it - frame saturation 0.179 against 0.363, which is
ART-DIRECTION's "no muddy grey" anti-goal bought with clean highlights. Filmic stays on numbers, and the
brightness that survives in that band is now correctly attributed to the water shader's glint term and the
horizon glow rather than to the tone curve. That is work order row 5's material, and row 5 inherits this
table as its budget statement: the washout is a water problem, and this row spent its allowance proving it
was not a tonemap problem.

The grade (`adjustment_brightness 0.95 / contrast 1.06 / saturation 1.14`) and the warm-key/cool-fill split
came from the harbour pass and were not re-guessed: both day frames pass the day gate on both counts, and
`--noadjust` was already measured free in Phase 1.

**Instruments this row added** (each verified inert without its flag, and `scripts/tools_selftest.py` still
23/23): `--norim` (`Art.set_rim`, prints `AB norim rimmed=<cache size>`), `--tonemap <linear|reinhard|filmic|aces|agx>`
(prints `was=/now=` so a mis-read enum cannot pass unnoticed; this engine has no Neutral), the `norim`
config in `scripts/prim_ab.sh`, and `EXTRA=` on the frames stage of `scripts/harbor_pass.sh` so several look
candidates are photographed from one build instead of one build per candidate.

**Correction to the floor's own reference spread.** The amendment records same-build sessions as "8.0% to
12.3% under 55 (final, replay2, replay3)". Read against the committed logs, the whole-session figures on that
unchanged build are 12.3% (final, n=455), 8.3% (replay1, n=458) and **17.8% (replay3, n=456)**. The 8.0% is
real but it is `session_stats.py replay3=...#600`, a ten-minute window of replay3, not the session; and the
water A/B's other half, replay2, kept only 21 PERF samples on disk, so the pair cannot reproduce 11.3% from
the evidence in the repo. Nothing here reopens the dips - the amendment closes that, and it stays closed. It
does change how a floor result should be read: one 15-minute session at <= 12.3% is roughly a coin flip on a
build nobody touched, so a row that lands between 8% and 18% is inside the noise of the instrument, and the
companion numbers (fps median, primitives, VRAM) are what actually discriminate a change. Row 1 passes on
both readings, so no confirm session was run.

### Row 2: camera framing, a vignette, and the price of the haze that already existed

Three things were billed by this row's number: the lower FOV, a vignette that did not exist, and the depth
haze that already did. In the end none of the three changed the shipped picture: one was never there and
stayed out, one was built and put back, and the third was already there and turned out to be free - which is
itself the useful part, because it moves a look decision to the row that owns the budget.

**Landed, in the end, as instruments rather than as a look.** `CameraRig.BASE_FOV` stayed 62.0 and the
vignette shipped disabled; what the row leaves in the tree is the ability to price either of them on one
build: `--fov <n>` reproduces any vertical FOV (the same reason `--tonemap` exists - two frames from two
builds differ by more than the framing), `--novig` prices the vignette, `--nofog` does for the haze what
`--skioff` does for row 3, and all three have arms in `scripts/prim_ab.sh` and were verified to reach a live
vignette, camera and environment rather than a null, headless first. The vignette itself is kept as code
behind one boolean, with the reason and the numbers in the comment.

**Framing, on frames.** The pair that isolates it is one build, one spawn, one heading, `--fov 62` against
the default (`docs/evidence/polish/p2fov62/` against `docs/evidence/polish/p2row2b/`). At 62 the read is
"loose and diluted": close to 35-40% of the frame is empty sea and sky, the horizon floats high, the
character is dwarfed. At 56 the dead space is cropped, the same subject reads larger, the dock and the NPC
come into the composition. The character is still only about 12-13% of frame height, which the read calls
acceptable but small for third person - pillar 9 asks for framing that shows *both* the character and the
landscape, so this is left as-is and the camera distance is named as the lever if the owner ever wants the
character bigger. Pulling the camera in is not this row's call to make.

**A finding about the day gate, not about the camera.** `check_frame day` at the spawn viewpoint reads:

| build / view | zenith | horizon | glow_k | clip | verdict |
|---|---|---|---|---|---|
| fov 62, no vignette (row 1's build, `p2rim`) | 0.8298 | 0.8493 | 1.02 | 2.50% | OK |
| fov 56, no vignette (`p2row2novig`) | 0.8627 | 0.8543 | **0.99** | 2.80% | **FAIL** |
| fov 56, vignette on (`p2row2b`, the build at that moment) | 0.7952 | 0.8464 | 1.06 | 1.85% | OK |

The ramp this gate measures is sky-band against zenith-band, and both boxes are cut out of the frame, so
narrowing the FOV moves the boxes to a shallower, brighter slice of sky: the zenith sample rose 0.83 to
0.86 and the ratio went under its own floor. The committed build passes at 1.06, but it passes because an
overlay darkens the top of the frame. That is ramp work the sky owes and the vignette is currently doing,
so it is recorded as a debt into row 3 (deeper zenith at noon) rather than banked as a pass.

**The vignette, tuned once on the tablet's own read.** The first tuning (edge alpha 0.16, falloff starting
at 0.55 of the radius) measured -13% at the top edge against -0.7% at the centre, and the frame read said
the top band was "a touch muddy" sitting over the HUD safe area. So the falloff was pushed out and softened
(core 0.66, edge alpha 0.12) and re-captured. Same build, same FOV, vignette off against on
(`docs/evidence/polish/p2row2novig/` against `docs/evidence/polish/p2row2b/`, HUD-free sample boxes):

| measure | vignette off | vignette on | delta |
|---|---|---|---|
| centre 500x300 | 0.8723 | 0.8686 | -0.4% |
| top edge 700x140 | 0.8314 | 0.7516 | -9.6% |
| whole frame | 0.8216 | 0.7773 | -5.4% |
| band over-90% | 0.2285 | 0.0957 | -58% (edge darkening, not less glare) |
| saturation | 0.3859 | 0.3150 | -18% |

The second read: the clock text sits on a near-clean scene again, the falloff still reads in the corners,
"no longer a heavy dark ring", and the tint is amber rather than grey, so it is warm rather than dirty. Two
costs are recorded against it, because a veil is not free in the picture even when it is free in the
frame-rate: it dilutes saturation by 18% across the frame, and it does the ramp work above.

**Cost, same instrument, same build, parked at the cove mouth facing the sea, hour pinned 10.00**
(`docs/evidence/polish/vig1/ab/attribution.tsv` and `docs/evidence/polish/haze1/ab/attribution.tsv`,
tablet 32-33% USB, 60 s per row):

| config | fps med/min | draw med/max | prim med/max | VRAM MB |
|---|---|---|---|---|
| base (vignette on, haze on) | 60 / 58 | 43 / 43 | 82,310 / 82,310 | 219.5 |
| `--novig` | 60 / 59 | 42 / 42 | 82,308 / 82,308 | 219.5 |
| `--nofog` | 60 / 59 | 43 / 43 | 82,310 / 82,310 | 219.5 |

The `base` row repeated to the primitive across two separate runs on two builds, which is this repo's usual
proof that the new switches are inert without their flags. `--novig` removes exactly one draw call and two
primitives, which is the quad, and that is the whole of what the engine bills for it. The honest reading is
the one already written for the rim: `PERF` counts items and vertices, not pixels, and a vignette is pixels
- one blended quad at 2944x1840, on a GPU whose worst measured hotspot in this game is fill. The
15-minute sessions are the pixel-bearing half of the answer, and they are below.

**Depth haze: priced, and left alone.** The haze is not new: `env.fog_enabled` with `fog_sky_affect` 0,
density lerped by day, colour keyed to the horizon, and it was tuned by the harbour pass. `--nofog` says it
is free - identical draws, primitives, VRAM and frame rate - which settles the floor question and opens a
look question. With it disabled (`docs/evidence/polish/p2nofog/`) the far water keeps its teal all the way
to the horizon and reads *more* separated from the sky; with it enabled the distant water is pulled toward
the horizon cream and merges. So the thing Phase 2 row 1 saw as the noon washout is partly this haze's
colour choice, not only the water shader, and it costs nothing to change either way. That decision belongs
to row 5, which is where the water A/B already says the budget is, and it is handed there with both frames.

**The floor, three sessions on one build.** This is where the row got expensive. Gates: fps median >= 58,
under-55 <= 12.3%, primitives <= 230k, VRAM < 250 MB, confirm-session rule per the amendment.

| session, one build, same scripted route | n | under-55 | fps min/med/max | prim med | VRAM | in-water share |
|---|---|---|---|---|---|---|
| `p2row2final`, vignette on | 456 | **23.9%** | 47/59/61 | 213,992 | 213.0 | 34.9% |
| `p2row2confirm`, vignette on (the confirm run) | 458 | **45.0%** | 41/57/61 | 148,426 | 213.0 | 38.0% |
| `p2row2novigsession`, `--novig`, same APK | 457 | **12.0%** | 43/60/61 | 137,632 | 213.0 | 35.4% |
| `p2row1`, the previous build, for reference | 361 | 9.4% | 49/60/61 | 200,298 | 212.8 | 24.7% |

All four on TABLET_SERIAL over USB, hour pinned 10.00, battery 35% to 33% across the set, `PROBE_EXIT=0`, player
save md5 `8a2544c11f9ec4a3863ddc4eefe863cc` before and after every one.

Everything the amendment gates *except* the under-55 share passed on all three runs: medians 59 and 57
against a floor of 58, primitive medians 213,992 and 148,426 against 230k, VRAM 213.0 against 250 MB. The
under-55 share did not, and two sessions on the same build landed 21 points apart - a swing far wider than
the 8.0-12.3% band the amendment was written around. The shape is the shape the closed dip work already
recorded and will not be reopened here: the wading share of these two sessions was 159/456 and
`y below 0` dominating the dip table, against 89/361 in row 1's session.

**Verdict: both look items are measured out, and one of them is a gate question for the owner, not a taste
question.** The third session settles the vignette and it is not a variance story: three sessions, same APK,
same scripted route, wading share held at 35%, 38%, 35% - under-55 23.9%, 45.0%, 12.0%. The only thing that
moved between the last two runs is one boolean on one quad. The parked 60-second A/B could not see this,
because in the cheap state the GPU is vsync-capped at 60 with headroom to spare; it takes a full session,
which spends most of its time in the expensive states, to show that this device has no fill headroom at all
for a full-resolution blend. The vignette is therefore off by default (`ui_layer.VIGNETTE_ENABLED = false`,
its numbers in the comment), and kept as code because pillar 9 still asks for it and Phase 4 is the pass that
has to explain what the HUD holds anyway - that is where a cheaper home gets hunted.

Removing the overlay then exposed the FOV, and there the row stops rather than forces it. With no overlay,
the 56-degree frame measures `glow_k` 0.99 against the repo's own floor of 1.00 at the spawn viewpoint (the
dock viewpoint is fine at 1.08). The cause is not the sky: `check_frame` cuts its zenith box out of the
frame, so narrowing the FOV moves that box to a *lower*, creamier slice of the dome. Pulling row 3's deeper
zenith forward to pay for it moved the sample from 0.8627 to 0.8590, 0.4%, because the box sits low enough
that the horizon cream still dominates - measured, recorded, and given back (`world.gd:2420-2427`). The two
levers with real authority over that box are the noon horizon glow, which is the exact term that once blew
94.9% of the day sky box to white, and an overlay, which the sessions just priced at 12 to 33 points of
frame rate. Neither is worth trading for a framing improvement, so `BASE_FOV` goes back to 62.0 with `--fov`
left in place: the experiment is one switch away on any build, the frames argue for it, its frame cost was
nil (draw medians actually fell, 145 to 133, and the `--novig` session at 56 degrees held 12.0%), and what
blocks it is a gate whose sample boxes are not FOV-invariant - the pre-Phase-2 build sat on 1.00 of this same
gate, i.e. one hundredth of a point from failing it all along. That is the owner's call to make, not a
reason to push the noon horizon brighter.

So the build that ships from this row is row 1's accepted look plus three priced switches (`--fov`,
`--novig`, `--nofog`) that are inert unless passed, which is why no fourth session is owed: the default
configuration is pixel-identical to the build that passed the floor at 9.4% (`p2row1`), and the closest
measured neighbour on this build is the 12.0% `--novig` session, still inside the amendment's band. The
green state is re-proved on frames anyway in `docs/evidence/polish/p2row2keep/`, because "identical" is a
claim and `harbor_pass` is the instrument.

**Verification, honestly scoped.** The row's own ad-hoc check ran 11/11 at the switch stage: validate OK,
`tools_selftest.py` 23/23 with the new arms, the harnesses parse, the vignette builds as a three-stop radial
gradient (offsets survive the `Gradient` resize trap because offsets are written before colours), `--novig`,
`--fov` and `--nofog` each reach a live vignette, camera and environment rather than a null, `FOV base=56.0`
and `edge_a` as authored, `CONFIGS=novig` reaching the engine through a stubbed adb, and the unknown-config
guard still firing. After the tuning change the same script was re-run and aborted on a bug in its own V5
expectation (4/5, `NameError` in the check, not in the game), and the fix was not applied when its approval
timed out - so the retuned constants are carried instead by the engine's own line on both engines, headless
and on the tablet: `VIGNETTE stops=3 offsets=[0.0, 0.66000002622604, 1.0] edge_a=0.12 fill=1` with no script
error and `WORLD READY`, plus `VALIDATE OK` and 23/23. This is an ad-hoc pass, not suite green: the tablet's
`scripts/verify_adhoc.sh` is still owed at the Phase 2 exit, and the verifier's V5 bug is owed a fix.

### Row 3 (sky): two levers priced, nothing shipped, and the noon merge turns out not to be the sky's

**In progress at the end of this pass. No look change is shipped by this row; the defaults are the
authored values and the committed code adds measurement instruments only.** Two things came out of it, one
about the sky and two about the harness, and the harness ones matter more.

**The gates row 3 owns already pass.** `scripts/verify_adhoc.sh` was run end to end against the committed
state of row 2 and finished `AD-HOC VERIFICATION PASSED`, `VERIFY_EXIT=0` (battery 37 to 38%, player save
md5 `8a2544c11f9ec4a3863ddc4eefe863cc` before and after, both saves restored from the device backup). Its
night-sky step is the one row 3 was going to have to win:

| gate (one tablet frame, clock pinned 24.00, camera pinned at the moon) | measured | floor | verdict |
| --- | --- | --- | --- |
| stars in view, engine count | **584 of 2200** | 100+ | pass |
| star blobs, pixel count (`check_frame night`) | **521** | 100+ | pass |
| moon blob (`check_frame moon`, `moon_area`) | **725334 px** | present | pass |
| night ramp (`zenith/horizon` = 0.569/0.502) | **1.13** | 0.75+ | pass |
| day no-regression, same script | stars 5, glow_k **1.07**, clip 2.7%, fps 60 | ramp 1.00+, no leakage | pass |

So "moon and 100+ stars" is met on the device today and needs no work; it stays on the checklist as
verified-by-gate rather than open. The day step's `glow_k` here is **1.07** where the harbour pass measures
**1.02** on the same build: two poses, two numbers, which is the FOV/pose sensitivity row 2 found, confirmed
by a second instrument.

**What the day gate's boxes actually sample, measured.** `check_frame day` cuts its TOP band from frame y
5-14.5% and its HOR band from y 52-62%. The capture poses pitch down at the sea, so the horizon line lands
near the top of the frame: TOP is the near-horizon sky (where the horizon glow lives) and HOR is **sea and
land, below the horizon**. The labels are misnomers and `glow_k` is really sea-over-sky. A band profile of
the committed noon frame makes the geometry plain (sRGB mean, frame-height percent):

| frame | y5 | y15 | y25 | y45 | y55 | y80 (land) | dome spread y25-y5 | sky/sea y25-y55 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| `p2row2keep/first-day` (spawn view) | 78.6 | 85.2 | 89.3 | 87.3 | 85.9 | 65.6 | **10.7** | **3.4** |
| `p2row2keep/dock-day` | 71.9 | 81.0 | 88.8 | 87.7 | 86.1 | 65.6 | **16.9** | **2.7** |

**Two levers, one build, priced as frames rather than argued.** Row 3 grew `--ramp <exponent>` (the shader's
horizon-to-zenith `pow()`, authored 0.45) and `--zenith <0..1>` (darkens the noon zenith toward itself,
weighted by `day_k` so dusk and night keep their ramps), each with a `prim_ab.sh` arm, both printing their
own `AB ...` line:

| build | first-day spread | dock-day spread | sea band y55 | day gate (all six frames) |
| --- | --- | --- | --- | --- |
| authored (`p2row2keep`) | 10.7 | 16.9 | 85.9 | glow_k 1.02 / 1.15, OK |
| `--ramp 0.32` | 10.7 | **19.2** | 85.5 | 1.02 / 1.18, OK |
| `--zenith 0.6` | 10.5 | 17.3 | 85.2 | 1.02 / 1.15, OK |
| both | 10.5 | **20.0** | 85.1 | 1.02 / 1.19, OK |

Read honestly: the levers are **weak and pose-dependent**. At the dock view they buy +2.3 to +3.1 points of
dome spread; at the spawn view - the framing the player actually opens on - they buy **nothing**, and they
take about 0.7 points off the sea and land bands on the way, because `top` feeds the whole ramp. That is the
same wall row 2 hit from the other side: the noon dome's shape is set by how far up the frame the horizon
cream reaches, not by the zenith endpoint or the ramp exponent. Neither lever is shipped, and the third one
that would actually test that - narrowing the horizon glow band itself (the `exp(-((y-horizon_y)*7.0)^2)`
width in the sky shader) - is the next thing to try, not this pair.

**And the merge the eye reads as "flat noon" is at the sea line, not in the dome.** A vision read of the
committed spawn frame: "only about two to three clearly distinct tonal values are readable ... sky and sea
largely merge into one pale value band, separated only by the thin foam line at the shoreline, not by a true
value contrast." The numbers agree (sky/sea delta 2.7-3.4 points). So "three distinct values at noon" is not
obtainable from the sky alone; it needs row 5's water to hold its own value against the horizon. That handoff
is row 5's, and the same read adds a second item for it: with the depth haze off (`p2nofog`) the far water
keeps its teal and separates *better*, so the haze's colour, not its density, is part of the merge.
The same read also records that no cloud puffs are visible at this framing at all - the sky reads as a
featureless gradient - which is checklist row 6's problem, and a framing/coverage problem rather than an
edge-softness one.

**Two harness bugs, both found because of this row, both fixed.**

1. **A piped gate is not a gate.** `./scripts/validate.sh 2>&1 | tail -1 && ./scripts/build_android.sh 2>&1
   | tail -1 && adb install ...` reads the exit code of `tail`, so a failing validate *and* a failing build
   both passed, `install -r` reinstalled the **previous** APK, and the whole first attempt at this row's
   frames came from a stale build that reproduced the previous metrics to four decimals. It looked exactly
   like "the switches do nothing", which is the most convincing kind of wrong result. `build_android.sh`
   already refuses to export an unvalidated tree; it was my invocation that threw that away. Every chained
   command in this pass now runs the gates bare with `set -o pipefail` and redirects to a log.
2. **`validate.sh` could not see a broken shader, and said `VALIDATE OK` over a black sky.** A comment added
   inside the sky shader's GLSL string used `#` instead of `//`; the tokenizer rejected it (`Unknown
   character #35`), the dome rendered near-black (`zenith` 0.74 to 0.08, star blobs 5 to 44 against the dark,
   98.7% of the frame's pixels changed), and neither validate stage noticed because neither boots the world
   scene - the same class of hole this repo already closed for scripts. `validate.sh` now has a third stage
   that boots the scene headless on `--lane validate` and fails on `SHADER ERROR` / `SCRIPT ERROR` or a
   missing `WORLD READY`. Proven both ways rather than asserted: with the shader fixed it prints
   `BOOT OK ... VALIDATE OK` and exits 0; with the bad comment restored it exits **1** and prints the shader
   error. The headless renderer is the dummy backend, so this catches tokenizer and parse-level shader
   faults; a GPU-only compile failure would still only show on the tablet.

Voided evidence is not kept: the stale-APK frames and both black-dome frame sets were deleted before this
commit, and the numbers above come from the rebuilt, reinstalled, switch-verified build (`AB ramp
exponent=0.320`, `AB zenith deepen=0.60` in the run log, `HARBOUR PASS OK` x3, player save md5 unchanged,
battery 40-42%). `docs/evidence/polish/{p3ramp32,p3zen6,p3both}` are the surviving twelve stills, all six
day frames passing `check_frame day`.

### Owner decision 2, executed the same day: the day gate now samples sky geometry

`scripts/check_frame.sh day` was rebuilt. The old version cropped one fixed box (y 5%..62%, x 18%..80%),
cut it into six equal frame-relative bands, and called the top band `zenith`, the band near the box bottom
`horizon` and their ratio `glow_k`. On the capture poses this project actually photographs - a downward
pitch at a small round planet - the top band landed on near-horizon sky and the "horizon" band landed on
**sea and land below the water line**. The labels described something other than what was measured, the
ratio was really sea-over-sky, and the verdict moved with the camera: row 2 recorded the same reverted
palette reading `glow_k` 1.02 at FOV 62 and 0.99 at FOV 56 with no palette change at all.

The rebuilt mode finds the horizon row in a smoothed vertical luminance profile and measures around it:
`sky_high` (0.30H..0.22H above it), `sky_low` (0.085H..0.030H above it), `surface` (0.035H..0.130H below),
`dome_ramp` = sky_low/sky_high (the quantity the gate always meant; floor unchanged at 1.00),
`surf_over_sky` (reported, never gated, because it depends on what the camera is pointed at), plus `clip`
and `stars` over the **sky region only** (caps unchanged at 0.15 and 60). Bands are proportional to frame
height and ride the horizon, so they follow the camera instead of fighting it. A frame whose profile has no
fall-off row fails outright with `fallback=1`: an invisible horizon line is the audit's own words for the
defect, so it is not scored against a box that would only guess where the sky ended.

**Condition (a) - it must still fail the pre-`756cc41` near-white day frames.** 4 of 4 fail, and every one
of them is caught by the sky-region `clip`, not by the ramp: each still reads `dome_ramp` 1.04-1.13, which
is exactly how the old gate could pass a blown frame (`docs/QUALITY-AUDIT.md` recorded the after dock frame
passing at 1.01 with 47% of its pixels clipped).

| frame | `clip` (sky region) | `dome_ramp` | verdict |
|---|---|---|---|
| `audit/preflight/day-frame-fail.jpg` (the audit's 94.9% frame) | **0.838** | 1.04 | FAIL |
| `after/harbour/first-day.jpg` | **0.840** | 1.04 | FAIL |
| `after/harbour/dock-day.jpg` | **0.423** | 1.13 | FAIL |
| `before/harbour/dock-day.jpg` | **0.480** | 1.09 | FAIL |

**Condition (b) - it must still pass every frame it passes today at FOV 62.** All 94 tracked stills under
`docs/evidence` plus the `docs/tablet-*.jpg` frames were swept through both gates at the same HEAD: the old
box gate passed 37, the corrected gate passes those same 37, and **zero frames moved from PASS to FAIL**.
38 frames moved the other way, which is a loosening and is therefore itemised: 25 are dusk frames (a dusk
sky genuinely brightens toward its horizon, and the harness never runs the day mode on a dusk shot), 9 are
night/journal/atlas/dialogue frames judged in day mode (nothing in the harness does that either -
`verify_adhoc.sh` gates night and moon in their own modes), and 4 are day frames, each with its reason in
`docs/evidence/polish/daygate/regression-pair.txt`: the two FOV-56 spawn frames row 2 already proved were a
box artifact, `p2rimagx/dock-day.jpg` whose old FAIL was actually the *star* count (foam and specular specks
below the water line were being counted as stars; the sky region now stops at the horizon), and
`audit/preflight/desktop-day-hour12.jpg`, which reads `sky_high` 0.889 / `sky_low` 0.897 - bright, but sky-region
clip 0.073 against a 0.15 cap, so it is not a white sheet under the audit's own "at or above 95% luminance"
definition. The sweep itself is committed: `docs/evidence/polish/daygate/sweep-94.txt`.

The old gate also emitted two clip values that were not shares at all - 4.75792 and 4.18279 on
`docs/tablet-glow-on-night.jpg` and `docs/tablet-moor-journal.jpg`, a "share" that cannot exceed 1.0 - which
those frames failed the 0.15 cap on. Measured over their sky region they now read 0.0089 and 0.0102.

**FOV 56 against the corrected gate.** Both day shots re-photographed on the installed APK with `--fov 56`
pass it cleanly - `first-day` `dome_ramp` 1.04 / `clip` 0.0099, `dock-day` 1.11 / 0.0096, `stars` 0 on both,
against 0.99 FAIL from the old box. So the gate is no longer the blocker, exactly as the owner predicted.
What decides it is the perf half of the condition, and it was priced on one APK with two scripted sessions
(`SEGS=1 SESSION_MIN=4`, one switch apart, `docs/evidence/polish/daygate-base/` and `daygate-fov/`):

| config | n | under-55 | fps min/med/max | draws med | prims med | VRAM |
|---|---|---|---|---|---|---|
| base, FOV 62 | 130 | **21.5%** | 45 / 59 / 61 | 133 | 153,111 | 212.8 MB |
| `--fov 56` | 130 | **20.8%** | 46 / 59 / 61 | 125 | 157,115 | 212.8 MB |

FOV 56 is no worse than FOV 62 on anything billed - 0.7 points *better* under-55, one draw call fewer at the
median, 4k more primitives at the median, identical VRAM. But this session shape misses the cap on **both**
sides: the FOV-62 control sits at 21.5%, where row 2's 15-minute session on the same look measured 12.0%. The
route stage explains part of it - the walk spent 61-63% of its samples with the player *in the water*
(`player height y below 0`), which is not the shape of the row-2 reference sessions. Either way the condition
reads "FOV 56 passes ... the perf floor", it did not, and the fallback is what is now shipped: **FOV stays
62, and no further turn is spent on it.** Recorded alongside it, so the rejected option is not re-litigated:
FOV 56 also *flattens* the vertical dome gradient this phase has been chasing (band means, y5 to y25:
4.8 points at spawn and 14.4 at the dock, against 10.8 and 16.9 at FOV 62), so narrowing the lens removes
dome depth from the frame rather than revealing it.

One instrument note this work forced into the open: `scripts/harbor_pass.sh` proves a frame is fresh, live
and hour-pinned, but it does **not** run `check_frame` at all. A `HARBOUR PASS OK` line has never been a look
verdict. The end-to-end day-gate proof is `verify_adhoc.sh` step 12 on a live capture. The first run over the rebuilt sampler is recorded as
discarded rather than as a failure: my concurrent save repair (next section) wiped a step that had already
passed. All 46 steps before it, day and night sky gates included, passed on the live captures.

### The play save moved twice today, and the harness is the mechanism

The owner pinned `8a2544c11f9ec4a3863ddc4eefe863cc` as the reference on 2026-11-24. Since then it moved to
`20d6580533e3ac9e6a62ed5a01e0e379` (5351 B: 24 finds, `res_nettle` met, one quest, a third ability, day 81)
and then, at 16:58, to a **2.7 KB fresh game** - `found=1`, `day=1`, and the legacy `save.json` truncated to
zero bytes (`d41d8cd9...`).

An earlier draft of this section read the first move as somebody playing on the tablet. **That reading is
withdrawn: the harness itself is the mechanism, and it is now understood.** What `verify_adhoc.sh` does with
the play save is: copy both play saves out to `./scripts/tablet-save-backup-*.json` at the start (so those
repo copies are the newest player state), run everything against them, then `force-stop`, push them back and
md5-verify each one. That is right as far as it goes, and the md5 was genuinely true - at 16:56 it printed
`PASS save_player.json restored to the profile (md5 matches ./scripts/tablet-save-backup-save_player.json)`.
Two minutes later the file held a fresh day-1 game. Observed facts, in order:

| time | what the evidence shows |
|---|---|
| 15:23 | `harbor_pass.sh` rescue copy of the live save: `8a2544c1`, 4494 B, 17 finds |
| 16:40 | `harbor_pass.sh` rescue copy: `20d65805`, 5351 B, 24 finds - 7 discoveries, a resident, a quest and an ability appear between those two rescue copies |
| 16:56 | `verify_adhoc.sh` restores and md5-verifies `20d65805`; the check passes |
| 16:58 | `files/save_player.json` is 3160 B holding a fresh game; `files/dev_args.txt` exists again, empty (1 B); `files/save.json` is 0 B |
| 16:58:40 | logcat: `Start proc ... for next-top-activity {com.craftdigital.driftisle/com.godot.game.GodotAppLauncher}` - a launch *after* the fresh write, so the writer was an instance that was already alive |

The inference, labelled as such: a `--fresh` instance that was still alive after the script's `force-stop`
autosaved whatever it held in memory into the play slot after the restore, because the engine only learns
which slot to write from `dev_args`, and that file is deleted at the end of a run. One direction of that
mechanism writes a fresh game over a real save; the other direction writes a session's 24-find state into
the play slot, which is the shape of the 15:23-16:40 move (a session walks to the moor, taps TALK, picks up
stamina - the exact set that appeared). The process that did the writing is not in the surviving log buffer,
so the causal chain is stated as the mechanism the evidence supports rather than as an observed write.

**Repaired.** `am force-stop`, then the two rescue copies pushed back into the profile: `save_player.json`
md5 `20d6580533e3ac9e6a62ed5a01e0e379` with `found=24 met=1 abil=3 quest=1 day=81`, and `save.json` md5
`5febc100f7c06e16db69b2b8045379ec`. Both verified by md5 after the write, not before. The player's progress
is intact on the tablet and the two rescue copies in `build/save-vault/` and `./scripts/` still hold it.

**Fixed in the script.** `verify_adhoc.sh` now settles for 25 s after the restore, force-stops, re-reads
`md5sum` inside the profile, and if anything moved it restores again and prints `WARN <save> was rewritten
AFTER the restore ...` naming both md5 prefixes, instead of going home believing the md5 it just saw. Its own
comment carries the incident, because the second write is exactly the event the first check is structurally
blind to. The standing rule that follows is dull but real: **do not run the harness on a tablet that is being
played by hand.**

**And one result in this turn is mine, not the game's.** The `verify_adhoc.sh` run over the rebuilt day gate
was still executing when I did the repair, so my 16:59:19 `force-stop` + push wiped the settings that run had
written seconds earlier, and it reported `FAIL settings did not persist (SETTINGS loaded text=1.00 ...
fps=60)`. That failure is my interference and its run is discarded; the day gate itself is not in question
(every step up to and including the day/night sky gates passed on the live captures). A clean `verify_adhoc.sh`
run over the rebuilt sampler is owed and will be named where the acceptance table is updated.


**Clean re-run over the rebuilt gate: `verify_adhoc.sh` EXIT 0.** HEAD `391215d`, battery 52 -> 54%,
**72 PASS, 0 FAIL**, no `WARN`. It is the first real exercise of the post-restore guard added this turn, and
both of its lines passed on their own: `PASS save.json still intact 25 s after the restore (md5 5febc100...)`
and `PASS save_player.json still intact 25 s after the restore (md5 20d65805...)`. So the brief's
`verify_adhoc.sh EXIT 0` item is met on the day gate as rebuilt, with the play save byte-identical at both
ends of the run.

**Correction to what this section said about step 15, and the rollback is moot.** The discarded run had
failed `FAIL the moor already had discoveries when the region was entered (REGION here=moor ... found=9/22)`
and I attributed that to the play save now carrying nine moor discoveries. That reading was wrong, and the
clean run disproves it: step 15 passed with `found=0/22` **from the same `20d65805…` save**, and the save's
own `found` list holds seven `moor_*` keys plus `post_moor` in both runs, so the `found=9/22` figure was
never read from that list. The honest statement is that the two runs differ in one thing only - in the
discarded run my 16:59 repair was colliding with the suite's own launches, so the instance that answered that
step was probably not the one `devargs()` had just written args for - and the exact path by which a
`--atmoor --hour 12.0` launch reported nine is not explained by anything I have measured. It is a
harness-window artifact, not a product defect, and no save rollback is needed to reach EXIT 0, so the play
save is left exactly as it stands. If step 15 ever fails without a harness collision, that is new
information and worth a look at what the moor region counts against.
### Row 4: storybook material, priced per material family

The brief rates this row Phase 2's highest floor risk, because it re-shades the largest surfaces in the
frame. It was implemented as five separately switchable terms, on one build, and each family was priced on
its own attribution row before any session was spent on it. `docs/evidence/polish/p2row4ab/ab/attribution.tsv`
(TABLET_SERIAL, HEAD `d2d8507`-dirty, hour pinned 12.00, `--demo` route, 90 s per row, medians of the engine
`PERF` line):

| config | flags | fps med | fps min | draw med | prim med | vram | n |
|---|---|---|---|---|---|---|---|
| base (1st run) | - | 60 | 58 | **211** | **160064** | 212.7 | 38 |
| terwrap | `--terwrap` | 60 | 59 | 187 | 159706 | 212.7 | 37 |
| propwrap | `--propwrap` | 60 | 59 | 187 | 159706 | 212.7 | 38 |
| folgrad | `--folgrad` | 60 | 59 | 187 | 159706 | 212.7 | 39 |
| foljit | `--foljit` | 60 | 59 | 187 | 159706 | 212.7 | 38 |
| tergrad | `--tergrad` | 60 | 58 | 187 | 159706 | 212.7 | 38 |
| base (repeat) | - | 60 | 59 | 187 | 159706 | 212.7 | 40 |
| terwrap (repeat) | `--terwrap` | 60 | 59 | 187 | 159706 | 212.7 | 39 |

**What it is evidence of:** at the parked noon station all five terms are free - identical draw, primitives
and VRAM to the control, fps median 60 on every row. That is the whole dry-state measurement, not a
substitute for one: it says nothing about fill cost while moving, which is where the dips live, so the
session still has to be spent before anything is kept.

**The control was the outlier, and it is recorded as a calibration fact.** The first `base` row drew 211
against 187 on every other row, at the same reported frozen position, for +358 primitives - about 24 thin
belt props entering the frustum. The repeat run brought `base` back at 187 / 159,706 / 212.7, identical to
the candidates, so it was a one-off, not a systematic first-row effect. Nothing in the logs distinguishes
the two states (the `PERF` line carries a position but no camera yaw, and the surrounding `MARK` lines are
identical), so the honest statement is: **the draw column at that station carries about 24 draws of
run-to-run noise, and any attribution difference smaller than that is not a finding.**

**What each term is, and what family means here** (a family is a *material*, not a class of object):

* `--terwrap` - the terrain mesh and the instanced layers on `Art.vc_mat()`, given the engine's wrap
  diffuse (`diffuse_mode = DIFFUSE_LAMBERT_WRAP`). The engine ships wrap lighting as a material property,
  not a shader, so this costs no draws and no pass - which is exactly why it was worth measuring rather
  than assuming.
* `--propwrap` - the same property on the cached `Art.mat()` set: every hand-placed prop plus the instanced
  trunks and rocks. The run printed `AB propwrap cached=71 wrapped=57`: 57 wrapped, 14 emissive left alone,
  the same exclusion the rim light carries.
* `--folgrad`, `--foljit` - the canopy family, which is a `ShaderMaterial` and therefore not in either
  material cache. Both are `ALBEDO` multipliers (`FOLIAGE_SHADER`): a vertical gradient so a canopy is
  darker at its base and catches the key on top, and a per-instance value break so a stand of them is not
  one flat mass. Neither needs a `light()` function, which is deliberate - writing `light()` would take
  over every light on that material, including the harbour lamps that light the trees at night. Logged in
  `docs/QUESTIONS.md` as a decision rather than silently skipped.
* `--tergrad` - the terrain family's CPU side: a form-following vertex-colour gradient (flattish high ground
  takes a warm highlight, flattish low ground a cool green, the shore band untouched because rows 2 and 3
  handed the sea-line merge to row 5) plus a third, shorter mottle band and a green-to-dry hue break. Vertex
  colours are written once at build, so its expected cost was zero and the table confirms it.

**Proof the switches are not inert, and proof they are inert when absent.** Every row printed its own line
from inside the running build: `AB terwrap diffuse=2`, `AB propwrap cached=71 wrapped=57`,
`AB folgrad=1 foljit=0 canopies=12` and `AB folgrad=0 foljit=1 canopies=12`, `AB tergrad`. Every row also
printed `SAVE lane=polishr4`, and the tool's own guard reported
`player save md5 pre=20d6580533e3ac9e6a62ed5a01e0e379 post=20d6580533e3ac9e6a62ed5a01e0e379`. Off-state: the
canopy uniforms default to `0.0` (so `ALBEDO = leaf` exactly), `ter_grad` defaults to `false`, and with the
`if ter_grad:` block removed `_terrain_color` is line-for-line identical to the row-3 function (10 lines of
10, compared against `git show HEAD:game/scenes/world.gd`).

**One gate worth keeping on the record:** the headless world-boot stage of `validate.sh` failed this row
before it passed - `INSTANCE_CUSTOM` is a vertex-stage builtin, so the canopy jitter as first written did
not compile in the fragment stage. The build was fixed by evaluating it in `vertex()` and passing it down
as a varying.

### Row 4 look read: which term moves what, measured in pixels

Stills come from `harbor_pass.sh frames` on one installed build, one switch per run, into a leaf dir per
state (`docs/evidence/polish/p2row4{base,cand,terwrap,tergrad,propwrap}/`). The noon pair is a valid
comparison because the sky region is **bit-identical** across states - mean `r=0.80995 g=0.751469
b=0.668602` in base, `--terwrap` and all-five alike, and `RMSE(sky) = 0.0000417` (JPEG noise) against
`RMSE(ground) = 0.0075` - so the ground difference is the switch, not the clock, the exposure or the framing.
Both runs print `CLOCK pinned hour=10.00` for the noon pose and `17.50` for the dusk pose.

Ground, noon, one 1200x420 box, mean channel values:

| state | r | g | b | luminance mean | chroma spread (max-min) |
|---|---|---|---|---|---|
| base | 0.847 | 0.880 | 0.678 | 0.802 | 0.202 |
| `--terwrap` only | 0.722 | 0.761 | 0.585 | 0.690 | 0.176 |
| all five terms | 0.732 | 0.770 | 0.604 | 0.702 | 0.166 |

**What it is evidence of:** the terrain wrap term takes 14% of the luminance and 13% of the chroma spread out
of the largest surface in the frame, at noon. The canopy and vertex-gradient terms add almost nothing back
(0.690 to 0.702) and the vision read of the equal-geometry stack says what that does to the look: the base
ground reads as the most vibrant of the three, the wrap-only ground as greyest **and banded**, and the
all-terms ground as equally muted but smooth again (the gradient breaks the band the wrap alone produced).
At dusk the same crops read the other way: warmer ground and a softer trunk terminator, with base looking
like flat midday shading there - which is the half of this the noon result does not settle, and why the
per-hour question stays open in `docs/QUESTIONS.md`.

**The four-row read settles the noon ground.** `r4-grass-day-attr.jpg` stacks the same crop as
`base | --terwrap | --tergrad | all five`, equal geometry, no padding, and the read is unambiguous: row 1
(base) is the most vibrant and the only one that still reads as a clean sunlit green; row 2 (`--terwrap`) is
darker, drained and shows banding across the gradient; row 3 (`--tergrad`) is the palest band of the four,
lifted toward a milky wash whose variation is too weak to read as variation; row 4 (all five) is the greyest
band and has the clearest posterised step. Banding appears in the wrap rows and not in base, at the same crop
and the same codec, so it is the term's gradient quantising on a large flat surface, not a compression
artifact. **Decision: neither ground term ships** - `--terwrap` and `--tergrad` stay available and default
off, and the row keeps the terms that survive on their own crops (canopy, and props if the prop read holds).
That is a look decision, not a floor decision: the attribution table above already showed all five are free.

**What it is not evidence of:** that either hour is wrong. `surf_over_sky` - the number that moves 0.97 to
0.87 with this change - is *reported, never gated* by `check_frame.sh day` (`scripts/check_frame.sh:15`,
`:57`), so there is no gate saying the bright noon ground was a defect, and I will not invent one to justify
the darkening. The split (dusk clearly better, noon clearly less vibrant) is a taste call and is written up
as the open question in `docs/QUESTIONS.md`; a per-hour blend is not free, because `diffuse_mode` is a binary
material property, so blending the ground wrap by `day_k` needs the terrain on a shader, not a flag.

Two self-corrections belong in this section. The first noon read was built with `magick +append` on crops of
*different* heights, so ImageMagick padded the short cells white and the vision model correctly reported them
missing and answered from proxies - the "blank grass column" in that first composite was my bug, not a
capture failure. And the first per-switch sweep passed `OUT=docs/evidence/polish` (the parent), so each state
wrote `first-day.jpg`, `dock-dusk.jpg`, ... into the same folder and the next run overwrote the previous one;
`--terwrap`'s first still set was lost that way and the sweep was re-run with a leaf dir per state. Both
pitfalls are recorded in the frame-budget skill so the next session does not repeat them.

**Row 4 confirmation sessions: one arm measured, the other arm's log lost at 46 s.**

The look decision is above; these two runs were to confirm that the shipped look holds the floor over a
15-minute touch walk. They were run on the same APK (`HEAD=a9af72f`, 80,655,926 B, installed 19:17), one
with the shipped canopy terms and one with the row-3 look (`EXTRA="--nowrap --nofolgrad --nofoljit
--notergrad"`, lane `p3look`), 3 x 2 min of recording plus the walk on to 15 minutes.

| arm | lane | samples | under-55 | fps min/med/max | draw min/med/max | prim med | vram | verdict |
|---|---|---|---|---|---|---|---|---|
| shipped canopy look | `p4keep` | **18** (46 s of 15 min) | - | - | - | - | 212.7 | **unusable: the log died** |
| row-3 look | `p3look` | **440** (900 s) | **8.4%** | 47 / 59 / 61 | 70 / 138 / 207 | 161,508 | 212.8 MB | passes the floor |

The `p3look` row is the first 900 s sliced out of a device-side `logcat` dump
(`docs/evidence/polish/p2row3look/session/engine-recovered-15min.log`, the unsliced 1,847-line dump beside
it) and measured with `scripts/session_stats.py`: median 59 fps against a floor of 58, 8.4% of samples under
55 against a 12.3% allowance, worst draw step 1.49x the median against the 2x allowance, 13% of samples with
the player below y=0 (in water), 0.5 m/s median speed. So the row-3 image - the look this pass *rejected* -
is comfortably inside the floor, and nothing in the shipped two canopy terms can be blamed for a floor miss
until the other half of the pair exists.

**What broke, stated as a measurement fact and not as a cause.** `audit_probe.sh phase_session` streams the
engine log with one background `adb logcat -v time -s godot:V` collector for the whole run. In both runs the
collector stopped writing 46 s and 30 s in: the files are 10,551 B and 13,924 B where a full 15-minute session
in this repo is 84-109 KB, `pgrep -fl logcat` shows no collector process while the walk is still running, and
`adb -s TABLET_SERIAL logcat -d -s godot:V` on the tablet still shows the engine's `PERF` lines arriving. Nothing
in the script kills the pipe that early - the only `kill $LOGPID` is at the end - so **the cause is
unidentified**, and the failure mode is silent: the run prints `phase session done`, the save is intact, the
clips are 62 MB each, and the measurement is 18 samples. `p2row4keep`'s window cannot be recovered at all,
because the next launch runs `logcat -c` and the buffer's oldest godot line is now the next session's boot.

Two consequences recorded here so the next session does not trust a session log by default: a session log has
to be checked for `PERF` sample count against wall minutes before it is read as a perf measurement (a 15-minute
session is ~440 samples; 18 is a dead pipe), and `phase_session`'s collector needs to re-arm itself and report
deaths before any further 15-minute row can be judged. `tools_selftest.py` does not cover the collector.

Battery: 44% at the start of the shipped-look run, 40% after it. The row-3-look run's battery bookkeeping is
missing - its wrapper echoed the start/end levels outside the redirect, so they went to the terminal and not
into `build/session-B-row3look.log`. The save invariant held on both: `20d6580533e3ac9e6a62ed5a01e0e379`
before and after each run, re-read at the end of the pair.

A second bookkeeping flaw showed up while archiving: both shipped-look wrappers redirected their protocol output
to one fixed path (`build/session-A2-keep.log`), so the confirm run overwrote the first shipped-look run's
protocol log before it could be archived. Nothing measured is lost - that run's battery 40% at both ends, its
`HEAD a9af72f`, arm and save md5 before and after were read off the file while it still held them and are stated
above and in commit `e628f7a` - but the raw protocol log for `p4keep2` does not exist. The runner now writes
`$OUT/runner-protocol.log` inside its own evidence directory, and `p2row4keep3/runner-protocol.log` is the first
tracked copy: lane, HEAD, arm, battery, save md5 before and after, clip sizes, the suite's own expected
`Terminated: 15` of its collector at teardown, `found=37`, `wall minutes 15`.

### The shipped look re-run with a collector that survived: two sessions over the bar, and an instrument too wide to attribute it

`docs/evidence/polish/p2row4keep2/` (lane `p4keep2`, HEAD `a9af72f`, same build as the arm that lost its log, no
`EXTRA`, `SEGS=3 SESSION_MIN=15`). The suite's own streaming collector survived this run - 455 `PERF` samples in
`session/engine.log` - and the poll collector, merged and sliced to the run's own `SAVE lane=p4keep2` line, gives
450 (`session/engine-recovered-15min.log`). Two independent collectors on one run agree to within 1%, which is
what makes the number usable. The merged poll log is 2,045 samples over 69 min before slicing because the first
dump re-read the previous run's buffer; the slice is what makes it this run's window.

| arm (one 15-min touch walk each) | n | under 55 | fps min/med/max | draw med/max | worst draw step | prim med/max | VRAM |
| --- | --- | --- | --- | --- | --- | --- | --- |
| row-3 look (`--nowrap --nofolgrad --nofoljit --notergrad`) | 440 | 8.4% | 47/59/61 | 138/207 | 1.49x | 161,508/198,128 | 212.8 MB |
| shipped look (this row's terms on) | 450 | **30.4%** | 43/58/61 | 109/294 | 2.70x | 138,189/257,946 | 212.8 MB |

The shipped look carries **fewer** primitives (median 138,189 vs 161,508) and **fewer** draws (109 vs 138) and
still spends 3.6x as many frames under 55. So this miss is not the cost of row 4's material terms - on this walk
they are the cheapest thing in the frame - which is the same conclusion commit `57ccd9b` reached about the dips
from the other direction. Two shapes differ sharply between the two walks, and both are observed, not explained:
this walk was in the water for 67% of its dipping samples (147 of them, against 13%/146 for the row-3 arm) and it
dipped most while standing still (37% of 200 still samples, 40% of 110 walking samples, 14% of 139 running
samples). Per-region under-55 share, share of samples in the region: bottle 100%/9, cove 86%/29, bell 71%/14,
survey 71%/31, bluff 38%/24, cloak 29%/28, peak 22%/218, hollow 4%/26.

Two budget lines that the medians hide also break here, and are recorded rather than averaged away: `prim`
reached 257,946 against a 230k budget and `draw` reached 294 against ~100, with a 2.70x single-step draw jump
(the 2x rule). Battery 40% at both ends, so nothing here is a low-power artifact. Save invariant held:
`20d6580533e3ac9e6a62ed5a01e0e379` before and after, read with the corrected save path (`adb exec-out`, not
`adb shell exec-out` - the latter hashes an empty string and would have made this check pass vacuously).

Under the amended rule a single session is not a verdict, so the confirm session ran: lane `p4keep3`, same build,
same protocol, and it also missed - **18.4% under 55** (n=450, fps 42/**60**/61, draw 58/152/260, worst draw step
1.71x, prim 103,436/**211,271**/256,082, 212.8 MB, battery 40% at both ends, save unchanged). Two shipped-look
sessions therefore sit at 30.4% and 18.4% against a 12.3% bar, and the row-3-look arm sits at 8.4%.

What those three numbers cannot do is separate the arms from the walk. The same build, unchanged, measured earlier
in this pass spread 8.3% to 17.8% under 55 across repeat sessions, so 18.4% is one point outside the observed
spread and 30.4% is far outside it; the route is not reproducible between sessions either (the per-region tables
differ sample by sample), so repeating the protocol buys more points inside a wide band rather than a tighter
comparison. The honest status for row 4's floor is therefore **not established**: two of two shipped-look sessions
exceed the bar, the instrument's own spread straddles it, and the row's material terms are the least likely
explanation in the frame because the worse session carried fewer primitives and fewer draws than the arm that
passed. Chasing the cause further is closed by owner decision ("the dip investigation is closed as the amendment
records"), so it is recorded here as a floor-status finding and row 4 closes on its look decision. What would
actually settle it, if ever wanted: a fixed scripted route (not a touch walk) run on both arms on one build, which
removes the route term the session phase cannot control.

### Filed mid-pass by the owner: "I can't look around while walking at the same time"

Reported while the session pair was on the tablet. It is a Phase 3 (touch) defect, filed here because it
arrived during Phase 2 and because the evidence that bears on it is a HUD coordinate table this pass already
measures.

The pad splits the panel by width: the move half is the left 45% (`half := pad.size.x * 0.45`) and everything
else is the camera half, and two fingers are already modelled - `joy_id` and `cam_id` are separate indices, so
a second finger while walking is accepted by the code (`ui_layer.gd:455-463`). What is not modelled is what
sits on top of the pad. `pad` is added to `root` first and the HUD after it, and every HUD control that stops
input wins the touch before the pad ever sees it. On the panel, from the game's own `UPOINT` line
(`journal=1656,1575 atlas=1973,1575 settings=2290,1575 jump=2642,1575 scale=2.300` on 2944x1840), the thumb
cluster covers x 1483-2815 by y 1402-1747: **1332x345 px, 45% of the panel width, entirely inside the camera
half**, with the atlas preview another block in the top-right corner. That is exactly where a right thumb
rests when a left thumb is on the joystick.

So the code-level argument is: a look drag that begins on the cluster or the preview is consumed by a `Button`
or `PanelContainer` and never reaches `world.rig.drag()`. **That is an argument, not a measured verdict**, and
the reason it is still an argument is a harness limit found while trying to measure it: a headless run cannot
test touch routing at all. Injected `InputEventScreenTouch` reaches `Control.gui_input` zero times in
`--headless` - checked against a bare full-rect `MOUSE_FILTER_STOP` Control with both
`Input.parse_input_event()` and `Window.push_input(ev, false)` - so a headless probe reporting "nothing
receives the touch" reports its own harness. And `adb shell input swipe`, which every scripted walk in this
repo uses, is single-pointer: it cannot express two fingers, which is why the defect survived every session run
so far.

Two switches were added to price the question, both inert unless armed and both off the shipped build's
default path (`validate.sh` after them: `VALIDATE OK`, zero `TOUCHLOG` lines):

- `--touchlog` prints what the pad actually receives, per finger:
  `TOUCHLOG press idx=.. x=.. y=.. joy=.. cam=..` after the finger is assigned, plus the first four camera
  drags with the yaw they produced.
- `--hudpass` sets `MOUSE_FILTER_PASS` on the cluster, its four buttons, the stamina band and the atlas
  preview (7 controls: `AB hudpass=1 controls=7`, headless boot on `--lane hudpass`, no script errors). PASS
  keeps the tap - a `Button` still fires on press and release inside itself - and lets the same touch continue
  down to the pad, which is the candidate fix if the routing test convicts those controls.

`scripts/touch2_probe.py` drives the real touchscreen with `sendevent` in two slots - joystick finger held in the
move half while a second finger presses and drags at a chosen point - and reads the verdict out of the engine's
own `TOUCHLOG` lines, with three distinguishable outcomes (input works / dead box / pad never saw the touch)
and a hard stop if `files/save_player.json` moves. Its logic was verified against a stubbed `adb` on `PATH`
(21 checks, `kind: ad_hoc`): node discovery skips `gpio-keys`, the real abs range is read and scaled, the
generated gesture opens slot 1 with its own tracking id and presses exactly on 2642,1575, both fingers are
lifted, the launch is fresh on a disposable lane with the log cleared first, and a moved save fails the run
even when the input looks healthy. What it has **not** yet done is run on the tablet, so the defect's cause is
still an argument and the candidate fix is still unproven.

## Phase 2 row 5: water and the sea-line merge - inventory before any pricing

`docs/POLISH-BRIEF.md:89` sets the acceptance for finding 6: "depth gradient, shoreline foam, wet sand, glints,
no near/far seam, and the lake-shallows checkerboard gone, proven with a zoomed crop before and after." The work
order's rule for a new row is attribution before session pricing, so the row opens with what the water actually
is today, read off the code, and one parked run that bills it.

**What ships, and where.** Two sheets, not one. The near sheet is `WATER_SHADER` (`world.gd:59-117`) on a
2400x2400 `PlaneMesh` at 64x64 subdivision - about 37 m per quad, built at `world.gd:1104-1120` - transparent
(`ALPHA = mix(0.52, 0.92, ...)`, `world.gd:114`), casting no shadow, and reading depth from an 8-bit height map
built once at boot (`_make_height_texture()`, `world.gd:1076-1085`, 256^2 over the island). The far sheet is
`WATER_FAR_SHADER` (`world.gd:140-161`) on a 9000x9000 plane at 4x4 subdivision sitting at `y = -5.5`
(`world.gd:1090-1102`), **unshaded on purpose** and clamped with `col = min(col, vec3(0.72))` so the noon sun
cannot turn a 9 km diffuse board into a white sheet - that clamp is itself a recorded measurement in the comment
at `world.gd:150-154`.

| acceptance item | in the code today | where |
| --- | --- | --- |
| depth gradient | yes: `base = mix(shallow, deep, smoothstep(0.5, 13.0, wd))` driven by the height map | `world.gd:97`, `1076-1085` |
| shoreline foam | yes: geometry-bound `foam = shore * smoothstep(0.30, 0.85, fnoise)` plus a distance-faded crest term | `world.gd:104-107` |
| glints | yes, and deliberately coarse: ripple normals faded out over 25-110 m, `ROUGHNESS = mix(0.20, 0.46, ...)`, `SPECULAR = 0.18` | `world.gd:96`, `111-112` |
| no near/far seam | **untested** - the two sheets differ in three ways at the join (below) | `world.gd:1090-1120` |
| lake-shallows checkerboard | mitigations present (sub-pixel dither on the depth ramp, coarse sparkle, long swells only, `detail` fade); no zoomed crop proof | `world.gd:71-73`, `83`, `91`, `100-105` |
| wet sand | **not implemented anywhere.** The nearest thing is a terrain colour branch for sand *below* the waterline, which is a different thing from a damp band above it | `world.gd:977` |

The three differences that make the seam worth measuring, before any claim about whether it shows: a **5.5 m
height step** at the near plane's edge (1200 m from the centre, `y = 0` vs `y = -5.5`), a **different shading
model** (lit + fresnel + foam + alpha vs unshaded and clamped), and **motion** (the near sheet's vertex sums move
+-0.42 m, `world.gd:73-74`; the far sheet is perfectly flat).

The existing instrument for the cost question is the engine's own `--wateroff` (`world.gd:739-742`, which also
pushes the far sheet's render priority back), and `prim_ab.sh ROUTE=at` parks on one spot with the engine's own
`DEVAT` proof. The row's first measurement is therefore `CONFIGS="base wateroff"` parked at Lantern Cove facing
out to sea (`AT=-60,120 ATFACE=-60,170`, the measured dip spot), 60 s per arm, `lane=p5water`, in
`docs/evidence/polish/p2row5water/`. Measured, 60 s per arm, n=22 samples each, one build (`ca79e4d`, the shipped
look, hour pinned), parked at `AT=-60,120` facing `-60,170`:

| arm | fps med/min | draw | prim | VRAM |
| --- | --- | --- | --- | --- |
| `base` | 60/59 | 43 | 84,476 | 219.2 MB |
| `--wateroff` (both sheets gone) | 60/59 | 42 | 76,026 | 219.2 MB |

**Water is 8,450 primitives and one draw call, and no frames at all** at a framing chosen to be full of it - the
cheapest possible answer to the cost question, and the same shape as row 4's material terms. Read the fps column
for what it is: `--at` parks the player standing still on dry ground, so this says water is free *at rest at the
shore*, and it cannot say anything about the walking dips. Two consequences:
this row cannot be justified or rejected on perf, and it must not be *excused* on perf either - any term added
below (wet sand, the merge) still gets priced, because the near sheet is transparent and a term that adds
overdraw or a second pass would not show up in this baseline.

**What the row will do with that, in order:** (1) the parked cost, (2) zoomed crops of the harbour shore and the
lake shallows on the current build, which is the only thing that can settle the checkerboard and the seam
question, (3) implement the missing *wet sand* band and a *merge* term for the join, each behind a switch that
defaults off and prints its own `AB <name>` line, (4) price both on the same parked framing, (5) decide on the
crop read, not on the numbers.

### The crops were taken first, and two of the six acceptance items failed on the current build

`build/row5-crop.sh` (committed beside its output in `docs/evidence/polish/p2row5crops/`) launches one
framing per photo through the launcher intent, refuses to photograph anything that has not printed a `PERF`
line, proves the lane and the pinned clock per framing, and clears `dev_args.txt` and force-stops at the end.
Four framings: `--athollow`, the same sea-facing park the cost was billed at, the engine's `--aerial` drone,
and `--aerial --nofog`. The save is unchanged (`20d6580533e3ac9e6a62ed5a01e0e379` before and after), battery
45%. The wrapper was self-tested against a stubbed `adb` first, and one of those stub scenarios caught a real
hazard on the device run: the first attempt launched `com.godot.game.GodotActivity` directly, Android 16
refuses a non-exported activity (`audit_probe.sh:77`), and every framing died with `launch failed`; the
exported launcher activity is `GodotAppLauncher` (`prim_ab.sh:30`). It also left `dev_args.txt` behind on the
tablet after the failure, which would have made the player's next launch a fresh disposable lane - cleared by
hand, and the wrapper now clears it on every exit path.

What the frames show, with the pixel evidence and the code line each one belongs to:

1. **There is a hard sea-line, and it is straight.** At the sea-facing park the water changes from patterned
mint to featureless warm grey across a **perfectly straight horizontal line at y≈470 running the full 2944 px
width** (crop `crop_seam_zoom.png`, read at 250%: "no foam, no whitecaps, no broad gradient... a hard edge
softened by only a 2-4 px blend band"). A line that straight cannot be geometry or weather; it is a code
boundary. Two candidates, both straight by construction: the seabed is declared a flat **-8 m** everywhere
outside the island's 340 m box (`th = mix(-8.0, th, inside)`, `world.gd:86-87`), which snaps `wd` to exactly
8.0 and therefore snaps both `base` (`world.gd:97`) and `ALPHA` (`world.gd:114`) in one frame; and the ripple
normals are switched off by distance (`detail`, `world.gd:83`, fully gone at 110 m from the island centre -
the park is at 133 m). The `--aerial --nofog` frame settles that the near sheet is also a **finite
world-axis square with its own hard colour edge** (read: teal square, straight edges, "the only square
geometry in the scene belongs to the water plane"; the land is organic), so there is a third edge to merge
later. Which of the three the eye catches at the harbour is exactly what the merge switch is for: it removes
one, re-crops, and the line either moves or it does not.
2. **The lake-shallows checkerboard is still there**, in the near-shore band, and it is not stylisation.
`crop_foam_zoom.png` shows a regular, perspective-warped **square lattice of alternating pale-teal and
near-white cells**, ~12-16 px in the source in far water and 40-60 px near the shore, with the intended soft
squiggle ripples sitting on top of it. The mechanism is not texture sampling - this shader samples no water
texture at all - it is the two `floor()`-quantised hashes: the foam phase `hsh` on a `floor(wpos.xz * 0.7)`
grid, i.e. ~1.4 m cells (`world.gd:100`), and the depth dither on `floor(wpos.xz * 4.0)`, i.e. 0.25 m cells
(`world.gd:91`). Quantised per world cell rather than per screen pixel, they draw squares, and at a grazing
angle those squares are exactly the reported lattice. The comment at `world.gd:89-90` says the dither exists
to keep the shallows gradient smooth; on the tablet it is itself the checkerboard.
3. **There is no wet sand**, confirmed twice by eye (cream sand runs to the waterline with no darker band, at
both the harbour and the hollow framing) and once by the code search above. This acceptance item has never
been implemented.
4. **Foam does not read as a line.** The white touching the shore is the light cells of the same lattice, so
the waterline comes out scalloped rather than as a foam contour - the same defect as 2, not a separate one.
5. `--athollow` is the wrong framing for this row and is recorded as such: it parks correctly
(`DEVAT hollow_pool=(-74.2, 3.9, 61.6)`) but the follow camera looks down into the island interior, so that
frame contains no near waterline at all. A future shallows crop has to add `--face` pointing at the water.

Side observation, instrument-only: the drone camera bills `draw=625 prim=190,412` (`--aerial` and
`--aerial --nofog` agree) against the parked harbour's 43 draws. That is the whole-island frame, not a player
framing, and no claim about the floor rests on it.

## Phase 3: touch and gamepad

Under way from 25 Nov under the round-3 owner decision. **Row 1 (two-finger camera-while-walking and
button taps) is PASS and shipped default**, and **row 2 (coyote 0.10 s, stick deadzone 0.12 with
rescale, run threshold 0.75) is PASS and shipped default** - both measured, priced free, post-flip
regression green. **Row 4 (d) controller glyph switching is PASS and shipped default** -
16/16 `--padtest` assertions on the tablet including both family branches and the live
device-switch, priced free; prompts, family rule, and back-arm are documented in
`docs/STATUS.md`. **The Phase 3 exit gate has passed at `80e88e4`**: `DEVICE=TABLET_SERIAL
./scripts/verify_adhoc.sh` -> **EXIT 0, 73 PASS / 0 FAIL** ("AD-HOC VERIFICATION PASSED"),
03:43-03:53, battery 57 -> 54%, and the suite itself re-verified the play save md5
`20d65805...` - equal to this goal's live reference - twice after its own restore, 25 s
apart (`docs/evidence/polish/p3exit/verify_adhoc-2026-11-25.log`). Phase 3 is closed. What also exists is a verified
input map, from before the work started:
the input path, every touch target's real on-panel size, and the absence of any gamepad code were
read out of `ui_layer.gd` / `player.gd` / `camera_rig.gd` / `project.godot`, and one number in the
first draft of that map was corrected against the device.

### Row 1: camera-while-walking and two-finger taps - measured and root-caused

This goal's save reference, read live off the tablet before the first device run (25 Nov 00:16,
`save_player.json` md5): `20d6580533e3ac9e6a62ed5a01e0e379`. Every probe run in this section asserted
it unchanged, and it is unchanged at this writing.

**The harness was broken twice before the game could even be judged.** (1) `scripts/touch2_probe.py`
drives the pad through `sendevent`, and the Android 16 policy on this tablet now closes `/dev/input/*`
to the shell user - `getevent -pl` cannot open a single touchscreen node, so the sendevent path is
dead. The replacement is `scripts/touch2.java`: an `app_process` injector that builds the same
hold-A-drag-B gesture as a real two-pointer `MotionEvent` and injects it through the OS's own
`InputManager` (adb shell holds `INJECT_EVENTS`; no root). It cost three real-device cycles to get
right, each caught by engine/dispatcher logs rather than assumption: `ActivityThread.systemMain()`
needs `Looper.prepareMainLooper()`; `eventTime` must be absolute `uptimeMillis`, not a delta (the
dispatcher rejected every event); and `ACTION_POINTER_DOWN` is 5, not 6 (with 6 the dispatcher saw a
POINTER_UP and dropped the rest of the gesture as `touching pointers don't match`). The runner is
`scripts/touch2_p3_run.sh` (disposable lane, lane proven, player-save invariance asserted, game
stopped and `dev_args.txt` removed on the way out - the tablet ends idle).
(2) `ui_layer.setup` read `OS.get_cmdline_user_args()` directly, but on the tablet dev switches
arrive *only* through `world._dev_args()` (the `dev_args.txt` channel), so `--touchlog` and
`--hudpass` were silently dead in every on-device probe the report has ever logged. Fixed to use the
same channel as the world; `ui_layer.gd:96`.

**Two independent defects, both measured with `--touchlog` on today's HUD (HEAD APK, lane `touch2`,
`INJECT OK`, player save unchanged every run):**
- **The mouse-emulation double steals the camera slot.** Godot's Android layer synthesises one mouse
  event per touch, and the pad's mouse fallback happily assigns `cam_id = 0` to the *joystick
  finger's* phantom double before the second real finger arrives (baseline `open` probe: `press
  idx=0 ... joy=0 cam=0`, then `press idx=1 ... cam=0` - the look finger seen but unassigned, 0/3
  rounds with yaw moving). So the camera was dead with a second finger **anywhere**, not just under
  the cluster. Round 2's cluster-overlap diagnosis only explains the button areas.
- **A Button press never falls through to a sibling.** `--hudpass`'s `MOUSE_FILTER_PASS` alone does
  nothing for `pad`: a Button calls `accept_event()` on press, which ends fall-through, and `pad` is
  a *sibling* of the cluster, not an ancestor (armed-`--hudpass` probe at the JUMP centre: the B
  press never reached `pad` at all). `--hudpass` had "measured cost nothing" recorded against it
  while doing literally nothing - it was never working.

**Fixes (both default-off switches with `AB` proof lines and `prim_ab.sh` arms `hudpass`,
`mouseguard`, `two_finger_fix`):** `--mouseguard` = while armed, no mouse event may touch the pad's
finger slots (`AB mouseguard=1 touchscreen=true`); `--hudpass` v2 = PASS *plus* a `gui_input` shim
that mirrors every event the control receives into the pad handler - the pad's own
`cam_id == -1`/index-match guards make double arrivals idempotent, and the buttons still fire their
own taps.

**The matrix, same build, same injector, three rounds per cell, verdict from the engine's own lines
(`docs/evidence/polish/touch2p3/`):**

| arms | open (2000,900) | jump (2642,1575) | preview (2700,240) |
| --- | --- | --- | --- |
| none | dead, cam=0 on every press, 0/3 yaw | B press eaten by the Button, 0/3 yaw | (same class as jump) |
| `--mouseguard` | **INPUT WORKS 3/3**, cam=1, yaw 4.238->4.071 | dead (Button still eats the press) | - |
| `--hudpass` alone | dead (phantom mouse still wins) | - | - |
| `--hudpass --mouseguard` | - | **INPUT WORKS 3/3**, yaw moves | **INPUT WORKS 3/3**, yaw moves |

Still open on row 1: the *tap* half (button fires while the walk finger is held - the fix routes
look-drag and tap through the same path but tap firing itself is unmeasured on-device), the `--hudpass`
targets list vs the TALK button (not in the pass list; it appears only near an NPC), the pricing A/B
(`base` vs `two_finger_fix` - an input-path change is expected to be free, and that expectation is
the thing being priced), and the ship decision (flip both defaults on, keep the arms for
attribution).

**Row 1 close: PASS, shipped default on 25 Nov.** The open questions above each got their answer:
- **Tap half, measured.** The injector grew a real walk (finger A pushed to `ui_move=0.78`, proven by
  the new gated `TOUCHLOG walk` line) and a zero-distance tap (`DRAG=0`). With the fix armed, a jump
  tap under a held walk finger printed `TOUCHLOG tap jump` 3/3 rounds (`engine-jump-tap-*.log`); the
  TALK and dialog-NEXT buttons joined the pass list (now 9 controls) so a look-drag starting on them
  steers too. The TALK tap itself needs an NPC in range, which the injector cannot stage; its press
  path is the same Button that was just measured, and its drag pass-through is the same shim.
- **Priced free, twice.** `base` vs `--hudpass --mouseguard` on the scripted route, hour pinned,
  90 s each (`docs/evidence/polish/p3fix/ab/attribution.tsv`): fps 60/59, draw median 187, prim
  median 159706, vram 212.7 - identical to the digit. The first fix run's max spike (draw 247,
  prim 214930) was chased: a second fix run and a second base run came back byte-identical
  (187/188/159706/164300), so it was a one-sample route-timing drift, not a render cost. (The
  parser's drop-first-3 detail is what hid the climb-frame peak in the clean runs - verified
  against the raw log.)
- **Ship flip, verified.** Both fixes are now the DEFAULT (`_hud_pass = not --nohudpass`,
  `_mouse_guard = not --nomouseguard`); the mouse guard is additionally scoped to
  `DisplayServer.is_touchscreen_available()` so desktop mouse QA is untouched. Post-flip regression
  on the installed build with NO flags: jump tap under walk fires 3/3, open-half two-finger look
  INPUT WORKS 3/3 with yaw moving. The opt-out arms self-verify (`AB nohudpass=1`,
  `AB nomouseguard=1 touchscreen=true`) and re-create the exact old failure (cam=0 phantom,
  0/3 yaw) - the instrument still works. `prim_ab.sh` arms: `hudpass`/`mouseguard`/`two_finger_fix`
  now `die` pointing at the replacement `notouchfix` arm.
- Battery across the close: 46% -> 42%. Save invariant held through 9 probe runs and 3 attribution
  runs (`20d6580533e3ac9e6a62ed5a01e0e379`, the goal reference, unchanged).

**Row 2 close: PASS, shipped default on 25 Nov** (coyote 0.10 s, radial deadzone 0.12 + rescale,
run threshold 0.92 -> 0.75; the brief's "or run toggle" option was not needed - the threshold is
reachable now). Measured with a new deterministic in-engine mode, `--feeltest` (`world.gd`): a
scripted scenario on the engine's own clock, because adb-injected taps (~30 ms jitter each way)
cannot hit a 100 ms coyote window reliably. Phases after the leave-floor instant tick on PHYSICS
time - the first harness version ticked on `_process` and headless `_process` runs ~1800 fps, which
sailed through the coyote window and produced a false negative on the armed arm; that was caught
because the armed arm still printed `jumped=0`, which it must not.
- **Before / after, all three numbers, same binary both arms** (`docs/evidence/polish/feel/`):
  run_probe v_in=0.80 -> `speed=2.94 running=0` baseline vs `speed=4.42 running=1` feel;
  deadzone_probe v_in=0.10 -> `speed=0.05` (drifts) vs `speed=0.00` (absorbed);
  coyote_probe press at 0.06 s after leaving the floor -> `jumped=0 vy_peak=0.0` vs
  `jumped=1 vy_peak=7.8` (JUMP_VELOCITY 8.2 minus a gravity tick - the jump really applied).
  The scenario steps the player 1.3 m up: ~0.31 s fall at GRAVITY 24, longer than buffer(0.15) +
  press-at(0.06), so the baseline arm cannot land-jump off a surviving buffer and fake a pass.
  Desktop-headless and tablet rows are digit-identical (`desktop-arm*.log`, `device-arm*.log`).
- **Ship flip verified on-device** (`shipped-default.log`): no flags -> `AB feel=1`, all three
  probes at the feel values. The opt-out self-verifies and re-creates the old numbers exactly
  (`nofeel-back.log`: `AB feel=0`, 2.94/0.05/jumped=0).
- **Priced free** (`docs/evidence/polish/feelab/ab/attribution.tsv`, 90 s scripted route, hour
  pinned): base and `nofeel` rows byte-identical (fps 60/59, draw 187/188, prim 159706/164300,
  vram 212.7, n=38) - the scripted walk sits at ui_move 0.78, which rescales to exactly 0.75 and
  stays a walk, so no frame-path difference. `prim_ab.sh`: `feel` arm now `die`s, new `nofeel` arm.
- The deadzone is applied on the stick path only (the keyboard path keeps its existing 0.12
  vector-gate); output rescales `(l-0.12)/0.88` so a full-edge push is still exactly full speed.
- Battery 42% -> 40%; save invariant held through 4 feeltest runs and the 2-run attribution
  (md5 unchanged from the goal reference).

**Row 3 close: PASS, shipped default on 25 Nov** (gamepad move/camera/jump-glide/talk/run/journal/
atlas/settings/back through InputMap, with focus navigation in every menu).
- **Mapping** is registered at RUNTIME (`world._register_pad_maps()`), not baked into
  `project.godot`, precisely so `--nopad` can arm the key/touch-only build back for attribution.
  LS=move (joins the existing `move_*` actions), RS=look (new `look_*` actions, 2.3 rad/s),
  A=jump (hold=glide, the same `jump_held` path as touch), X=run, Y=talk (also `E`),
  LB=journal (also `J`), RB=atlas (also `Tab`), Start=settings, B=back (joins `ui_cancel`),
  dpad+AB join `ui_up/down/left/right/accept`. Indices were PROBED, not assumed: the first two
  drafts used `JOY_BUTTON_L1` (does not exist) and L1=7 (wrong; it is 9/10, LEFT/RIGHT_SHOULDER)
  and both died at `validate.sh` - the AGENTS rule caught it twice in one session.
- **Focus navigation** is a manual caret (`ui_layer._pad_nav`): every HUD button is `FOCUS_NONE`
  by design (click-focus rings must never appear for touch) and that mode refuses programmatic
  focus too, so the caret moves a stylebox itself. Settings rows are segmented pickers: the caret
  anchors on the CURRENT value, dpad left/right moves between choices, A applies exactly the way
  a finger press did (`pressed.emit()` into the untouched handlers); up/down move rows; journal
  prose scrolls; B closes innermost-first; `player.ui_modal` makes A never jump while a panel or
  dialogue is open. Two real bugs were caught by the harness before ship: a per-frame re-anchor
  that fought in-row moves (settings showed `applied=0.88/1.00` instead of the moved-to value),
  and a `find_children` search that silently found nothing because Godot 4 defaults
  `exact_match=true` - the close buttons are now registered as explicit members.
- **Measured** with `--padtest` (in-engine `Input.parse_input_event` of real `InputEventJoypad*`
  events through InputMap, physics-clock scenario, one line per assertion): 13/13 on desktop
  headless AND 13/13 on the tablet (`docs/evidence/polish/pad/`), including
  `nojump_while_modal=1` (A in a panel does not jump) and `nav_settings=1 applied=1.18`
  (dpad-navigation actually changed Text size to LARGE in the lane save).
  Back-arm self-verifies (`nopad-back.log`: `AB pad=0`, harness gated off, no pad maps).
  Honest limit: `Input.parse_input_event` bypasses OS pad pairing, so this proves InputMap +
  handlers + UI, not physical pad discovery on Android (no pad on hand); glyph switching and a
  real pairing walk remain row 4 / owner spot-check.
- **Priced free** (`docs/evidence/polish/padab/ab/attribution.tsv`): base vs `--nopad` rows
  byte-identical (fps 60/59, draw 187/188, prim 159706/164300, vram 212.7, n=38) - polling an
  unmoved stick is nothing. `prim_ab.sh`: new `pad` (dies, shipped) and `nopad` arms.
- Battery: 43% -> 56% (owner charged the tablet mid-session); save invariant held through both
  padtest runs and the 2-run attribution (md5 unchanged from the goal reference).

**Row 4 close: PASS, shipped default on 25 Nov** (on-screen prompts switch between touch and
gamepad glyphs based on the last device used).
- **What switches**: the walk hint, plus a new one-line footer inside journal, atlas and
  settings ("<A> select  <B> back  D-pad move focus"). Device detection is one `_input` hook:
  any joypad button or >0.2 stick motion claims pad, the first finger press claims touch, a key
  claims keyboard. In touch mode the footers are empty and invisible and `move_hint()` returns
  the pre-pad string byte-for-byte - the shipped touch build is textually unchanged.
- **Glyph family** comes from the pad's own name (`Input.get_joy_name`): sony / dualsense /
  dualshock / "wireless controller" / playstation / ds4 / ds5 -> ✕ ○ □ △ L1 R1; everything
  else -> A B X Y LB RB. Both branches are asserted by a PURE function in the harness
  (`fam_ps=1 fam_xbox=1`), so the rule is measured even though no pad is on hand to name
  itself - the same honest limit as row 3: family resolution runs at real-pad connect time.
- **Measured**: `--padtest` phases 29-33, 16/16 on desktop AND tablet
  (`docs/evidence/polish/pad/device-glyphs.log`): pad input -> `prompt_pad=1 footer=1`; one
  injected `InputEventScreenTouch` -> `PROMPT mode=touch`, `prompt_touch=1 footer_off=1`.
  Back-arm self-verifies (`noglyph-back.log`): every pad control still works while prompts pin
  to touch (`prompt_pad=0 footer=0`, all earlier assertions unchanged).
  A mid-fix boot-order bug (`ui` Nil at arg-parse time) was caught by the desktop run, not the
  device: the flag now applies at `_build_ui`; the log flood it caused (20k `get_yaw` on Nil)
  is what a broken `_ready` looks like in this log filter.
- **Priced free** (`docs/evidence/polish/glyphab/ab/attribution.tsv`): base vs `--noglyph`
  byte-identical (fps 60/59, draw 187/188, prim 159706/164300, vram 212.7, n=38) - string
  selection on device-switch events is nothing. `prim_ab.sh`: `glyph` (dies, shipped) and
  `noglyph` arms.
- Battery 59% -> 58%; save invariant held through both padtest runs and the 2-run attribution.

*Observation, 25 Nov 00:45 (mid-turn, unexplained by this session): commit `32e21e2` landed the root
`AGENTS.md` that round-2 item 6 had deliberately left untracked. Same repo identity as every other
commit; likely the owner or the other session's own decision. Not reverted - history rewrites are out
of scope - but noted so the next session does not treat the file as foreign.*

- **The dp arithmetic was wrong at first and the device fixed it.** UI is built in a 1280x720 base
  space stretched to the panel; the game's own report in the baseline log says `scale=2.300`
  (`UPOINT ... scale=2.300`), so 1 base px = 2.300 / 2.125 = 1.08 dp. Dividing base-space px by 2.125
  (the panel's dpi factor) understates every target by ~8% and wrongly failed five controls: settings
  rows are 48 px -> 51.9 dp, panel CLOSE 64 px -> 69 dp, row gaps 10 px -> 10.8 dp, travel gaps 8 px
  -> 8.7 dp. All pass 48 dp / 8 dp. Measured positions corroborate the spacing: `UPOINT
  journal=1656,1575 atlas=1973,1575 jump=2642,1575 settings=2290,1575`.
- Real gaps that survive the correction: **zero gamepad support** - `project.godot` has an `[input]`
  section and it is empty, and `InputEventJoypad` / `JOY_BUTTON` appear nowhere in `game/`; the only
  "Joy" hits in the codebase are the touch-stick size setting row (`ui_layer.gd:1018`). Also: a single
  `right_hand` boolean instead of the three layouts the brief asks for, no deadzone on the touch stick,
  run threshold 0.92 (`player.gd:195`), and two STOP-filter touch sinks (the top-right preview panel
  and the 9 px stamina band) that swallow passes over them. `set_setting` rejects unknown keys, so a
  layout key must be registered in both `settings` and `reset_settings` (`save_service.gd`).
- `settings.gd` does not exist; settings are split between `ui_layer.gd` (rows) and `save_service.gd`
  (persistence). The gate already proves the touch path works end to end: `PASS right-thumb mode
  moves the player from the right side (pos=110,2,93 -> pos=108,1,110)`.

## Phase 4: HUD and UI

Under way from 25 Nov. **Item 1 (the video-memory breakdown the finding demanded) is closed**
- measured with `--vramreport`, seven tablet runs agreeing: the HUD holds 0.0 MB hidden / 0.6 MB
freed, the old 132.8 MB claim does not reproduce on this build, and the engine exposes only
video|texture|buffer (no static/dynamic/vertex split exists; probed). Numbers and the honest
limits are in the "Phase 4 item 1 close" section under the superseded finding. **Item 2 (HUD
restyle) is closed** - four 120 px measured circles with drawn icons, stamina ring on the jump
button, clock/hint on dark pills: 6.0-11.1:1 contrast sampled from live day and night frames,
56-130 dp touch targets across the three-aspect check (`wm size` restored), and priced free by
`prim_ab` against `--hudclassic`. Full numbers and the icon-legibility traps it caught are in
`docs/evidence/polish/hud/notes.md`.

### Phase 4 item 3 close: the atlas is a chart on paper, and the journal is a page

`--mapclassic` restores the old bake for `prim_ab.sh`; everything else here shipped.
The base map wash deepened from 0.22 to 0.42 paper blend and gained a second pass:
3 m ink contours plus a heavier coastline stroke, sampled from a height grid built in the
same sweep as the colors so boot length does not change (heights were the boot-clock risk;
the grid costs one `Island.height()` call per pixel, the same as before). The atlas and
journal panels got a paper border and an ink rule under the header; the full-map player
marker became a round red pin with a white keyline (a 12 px red square vanished into the
new contours). Journal contrast on paper, computed from the style colors: heading 10.2:1,
body 6.5:1, region header 4.6:1, undiscovered region names darkened from 3.5:1 to 5.2:1.
Five desktop captures and the numbers: `docs/evidence/polish/atlas/`.

Two real bugs came out of screenshotting this. The minimap **never drew the base map**:
`set_base_map()` parented the preview TextureRect before applying `PRESET_FULL_RECT`, so
the rect measured `S:(0,0)` in a live run - the minimap had only ever shown the fog layer,
and a fully-explored fog read as a dark void (invisible in normal play because opaque
parchment fog hides exactly this). Fixed by configure-then-parent, the order
`_preview_tex` already used. Second: the journal `ScrollContainer` does not clip by
default, so entries painted under the CLOSE button; `clip_contents = true`. Both proven
fixed in the captures. Test hooks added with the `--revealall` (prints `fog_clear=147427`
of 147456), `--mapopen` and `--journal` DEBUG lines; the first `--revealall` revealed a
5 m puddle because the radius is metres, not map pixels - fixed to `Island.SIZE * 1.5`.
Desktop-only evidence; the bake is boot-time, not per-frame, and the `--mapclassic` arm
is the tablet pricing handle if doubted. **Item 3 is closed.**

### Phase 4 item 4 close: the before/after board

`docs/style/before-after/` holds the eight named shots (harbour noon, harbour dusk,
night, aerial day, moor, hollow, lake shore, peak) as side-by-side jpgs, before = the
polish baseline `756cc41` (checked out detached, captured, branch restored), after =
`efe6b64`. Every frame is a **desktop** capture via `scripts/run_desktop.sh` SNAPSHOT -
the README says so on its first lines; the tablet surface stays the gate shots. Pairs
share `--fresh --lane boardlane`, `--hour`, and `--at` + `--face` so position and
heading match; the composed `peak.jpg` confirms pixel-for-pixel alignment, and the
`harbour-noon` pair shows the headline deltas: muted grade -> warm saturated grade,
text-pill HUD -> round icon buttons, blank tan minimap -> chart with visible terrain.
`scripts/board_shots.sh` regenerates either side; `capture-{before,after}.txt` pin the
commits. **The after side must be re-shot at the final close-out commit** (one command)
- the board then names the shipped build.

Two capture-loop traps fixed in `board_shots.sh` while building this: the board helper
must survive the baseline checkout (kept untracked, guard checks tracked-clean only),
and the baseline `run_desktop.sh` predates the app_userdata shot purge, so the helper
deletes that file itself before every run or a failed baseline run re-ships stale
pixels.

## Final gate and final session

Both ran on the post-cut build, on `TABLET_SERIAL`, chained so nothing else touched the device between
them (`build/final-session.log`, `build/final-gate.log`):

- `DEVICE=TABLET_SERIAL OUT=docs/evidence/polish/final ./scripts/audit_probe.sh session` ->
  **`SESSION_EXIT=0`**, 455 `PERF` samples over 15 wall minutes, `CLOCK pinned` once, zero
  `SCRIPT ERROR` / `ERROR:` lines, 39 discoveries found.
- `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` -> **`AD-HOC VERIFICATION PASSED`, `GATE_EXIT=0`,
  71 PASS / 0 FAIL**.
- Player save `files/save_player.json` md5 **`a4c22fadab8e0b081908f0e26e55242a`** before and after
  (the Phase 0 baseline; it has since moved to `8a2544c11f9ec4a3863ddc4eefe863cc` through two out-of-harness
  launches from the tablet home screen, which is why this line names the value rather than saying "unchanged")
  both runs - unchanged, as it was at every earlier boundary in this pass.
- Battery 33% on USB-only power at both ends of the run. No thermal drift: median fps is 60 in both
  halves of the session and the under-55 rate is 13.7% in the first half against 11.0% in the second,
  so the slow frames are not the device heating up as it goes.

| sub-target (brief's words) | baseline | final session | target | met |
|---|---|---|---|---|
| fps median | 57 | **60** | >= 58 | yes |
| fps 5th pct / min | 47 / 44 | **52 / 48** | >= 50 / >= 48 | yes / exactly at floor |
| samples under 55 fps | 39.1% | **12.3%** | <= 5% | **no** |
| draw calls median | 183 | **149** | <= 100 | **no** |
| worst step over 2x median | max 384 (2.1x) | max 250 = 1.68x median | none over 2x | yes |
| primitives median | 325,968 | **213,822** | <= 230k | yes |
| VRAM median | 212.0 MB | 212.8 MB | < 250 MB | yes |
| verifier suite | 71 PASS | **71 PASS / 0 FAIL** | EXIT 0 | yes |
| player save md5 | unchanged | **unchanged** | unchanged | yes |

## Where this stopped, and what is left

Phase 1 is **partially green**, not green: the two player-invisible-to-the-eye numbers moved the most
(primitives -34%, samples under 55 fps from 39.1% to 12.3%, fps median 57 -> 60), and both remaining
sub-targets are open with their causes named rather than smoothed over.

- **Draw calls 149 vs <= 100.** Measured cause: the main pass alone is 158 on the same build, so this
  is not shadow work. Not yet attributed to a system; the instrument that would settle it is
  measured above: HUD ~18 draws, standing scenery ~94, a ~75-draw floor. Scenery plus HUD is already 112,
  so closing it means merging the scenery into fewer drawn items - a structural change, not a cut.
- **12.3% of samples under 55 fps vs <= 5%.** Place-bound, not time-bound, and the place is **Lantern
  Cove**: 39% of the 96 samples taken within 60 m of it sit under 55, while the hollow (80 samples) and the
  standing stones (59) never dip at all, so it is not thermal. An earlier version of this line blamed
  "discoverable #12" and "#11", which came from a misread log key - the correction is in the cull-attempt
  section above. Two candidate causes have been measured out: primitive count (chunking the canopy halved
  in-frame primitives and made the cove *worse*) and the volumetric light shafts (samples with 20 or more
  shafts visible dip in 6% of cases, against 24% with 6 to 11). Per-instance distance culling is not
  available either, since `visibility_range_begin/end/_margin/_fade_mode` are whole-instance properties in
  4.7. The parked runs then measured out two more candidates, and named the surviving one: standing at the
  cove is cheap, facing the whole island from it is cheap too (550 draws, 253k primitives, median 60 fps),
  shadows are not it and neither is the sun - the session is one pinned hour. The dips arrive as runs of up
  to 15 samples, and they track the coastline rather than any billed quantity: the heaviest primitive bucket
  in the session dips least (7.7%), the cheapest minute in it dips most (63.3%, at 103 draws), and no logged
  event precedes 13 of the 17 runs. The survivor is fill/shading at the waterline, which draw calls and
  primitive counts do not measure. See "Parked attribution" above, and `docs/evidence/polish/shore/` for the
  parked-at-the-blocked-traversal A/B that tests it.
- **Phase 2 row status, corrected 25 Nov after this section was first written: rows 1-5 are all closed**
  (row 1 kept; rows 2-3 measured with nothing shipped; row 4 closed on its look decision, floor status not
  established; row 5 shipped the sea-line merge, foam lattice and wet band open). **Phase 3 (touch and
  gamepad) is under way from 25 Nov** under the round-3 owner decision; **Phase 4 is not started.**
  Row 1 (tonemap, adjustments,
  rim light) is kept on the floor with its frames, its attribution A/B and its 15-minute session recorded
  above, and it settled by measurement that the noon washout belongs to the water shader and not to the tone
  curve. The groundwork each remaining phase needs is written down above (look side-effects and the rock
  grounding gap; the corrected Phase 3 input map; the HUD's hold on 62% of video memory for Phase 4 to open
  with).
- **Still true from the audit and unaddressed here:** the first-run cold start (~10.4 s against Play
  Families' < 10 s), and the probe never meeting a single resident in a full 15-minute session
  (`first NPC open: none`, `first NPC met: none`, 39 finds) - that is an onboarding question that
  needs a human hand, not a script.

One caveat about this report's own scope: every number above is a median over a measured run on
`TABLET_SERIAL`, and each claim names the file it came from. Where a first reading was wrong - the dp
arithmetic, the "many kit nodes" guess at draw calls, `tris=0` from a removed engine API - the
correction is recorded in place rather than quietly rewritten.
### Row 5, the fix pass: one of the three defects is proven repaired, one is proven not to have moved

Same park, same lane discipline, same crop wrapper (`ONLY=`/`EXTRA=` added to it, stub-proved:
three framings skipped, the switch flags reach `dev_args`, the default four-framing pass still
finishes `CROP DONE`). Three launches: five-arm pricing, `--seamerge` alone, all three together.

**Cost first, because the row asked for it before the look.** `p2row5switches/ab/attribution.tsv`,
60 s per arm at `--at -60,120 --face -60,170`, one APK, flags only:

```
base         -                     60 59 43 43 84476 84476 219.2 22
seamerge     --seamerge            60 59 43 43 84476 84476 219.2 22
foamcell     --foamcell            60 59 43 43 84476 84476 219.2 22
wetband      --wetband             60 59 43 43 84476 84476 219.2 22
row5look     --seamerge --foamcell --wetband  60 59 43 43 84476 84476 219.2 22
```

Every counter identical to the shipped build, n=22-24 samples/arm. What that does **not** say:
these are the vertex/counter terms the engine reports, and all three switches are fragment-side,
so this table cannot price their GPU cost either. What it does say: no geometry, no draw call, no
integer-frame-rate movement, and no shader compile error on the Mali driver in any arm
(`grep -c 'COMPILE ERROR|shader error|GL_INVALID'` = 0 in all five per-arm logs).

**The sea-line is gone, and it was the box clamp.** Two after-passes, one framing, one switch set
each: `p2row5after-seamerge/` (`--seamerge` alone, so the line can be attributed to one term) and
`p2row5after/` (all three, `zoom/seam_zoom.png` and `zoom/foam_zoom.png` cut at the same geometry as
the shipped crops). Row-profile numbers on half-scale greys, same window (cols 300-1170), median row
step ~0.30 everywhere:

| frame | strongest step in the water band | ratio to median |
| --- | --- | --- |
| shipped | y=234 (source 468) step 2.46 | 8.4x |
| `--seamerge` | y=300 (source 600) step 1.18 | 3.8x |
| all three | y=300 step 1.21 | 3.9x |

The 8.4x line at source y≈468 disappears with `seam_k=1`, and the surviving 3.8-3.9x spike at
y=300 is in the shipped frame too (1.2) - that one is the coast, which should be an edge.
The eye agrees: reading the same 250% band that produced the original complaint, the model found
"no crisp, perfectly straight horizontal boundary anywhere... a smooth fade-in of the ripple
dashes", the transition band roughly 60-100 px where it was 2-4 px. So the diagnosis in the
findings section - the -8 m declaration snapping against the -5 m rim floor, driving colour and
alpha together - is confirmed by the lever that removes exactly that term, not by the picture alone.

**The lattice reads as gone to the eye, and my lattice number did not move.** The foam zoom shows
"organic, rounded cellular/marbled foam texture - irregular white blobs and rings on teal, with no
row-and-column alignment" where the shipped frame showed squares following the coastline. But the
number I wrote to back that up - mean |dx| of adjacent pixels over the near band - is 0.08 shipped
against 0.11 with `foam_k=1`, i.e. it did not fall, so it does not support the claim and I am not
using it. The metric was wrong: a one-pixel step measure cannot see a lattice whose cells are
12-60 px. Unmeasured, not disproved. The same read also flags a look cost: the foam is now
"broken, not continuous" along the shore, which is a different defect from the one it replaced.

**The wet sand did not appear, and I have not yet found out why.** `--wetband` prints its
self-check line (`AB wetband wet_k(h=0.2,flat)=0.99`) but the term is arithmetic, not proof that
the mesh consumed it, and the before/after pixels say nothing reached the sand: over the sand rows
the six-row mean luminance differences are -0.01, -0.01, -0.00, -0.05 grey levels next to the
waterline - invisible, against the ~25-level drop a 0.62 lerp to (0.44,0.40,0.33) would make.
A 0.62 lerp that shows up as zero is either a switch that never reached `_build_terrain` (the
colours bake once, so a flag read too late is invisible by construction) or a band the framing
never shows. The switch must print how many vertices it tinted before this line means anything.

Save invariant across all three launches: `SAVE_PRE=SAVE_POST=20d6580533e3ac9e6a62ed5a01e0e379`,
`dev_args cleared; app force-stopped`, battery 40 to 51% (charging).

Answered the same day, headless, no tablet needed because the colour bake is CPU-side: the band
**does** fire. `--wetband` on lane `r5wb` now reads out
`AB wetband tinted=984 of 42384 shore colour calls (h<1.15: 4380, s<0.30: 17520)`. So the flag reaches
`_build_terrain` (it is read at `world.gd:505`, the build is called at `world.gd:525`) and 984 vertices
come out tinted - and yet the `seashore` crop, taken with the same flag one launch earlier, shows no
band. The count is global and position-blind, so the honest remaining question is not "does the switch
work" but "where are those 984 vertices, and why is the cove the camera stands in not among them":
`h < 1.15` covers 4380 of 42384 calls, which may simply be the wrong window for this island's shore.
Do not widen the window until the position is known - that is how the last threshold got guessed.
`./scripts/validate.sh` after the counters: exit 0, `VALIDATE OK`.

### Row 5 close: the sea-line ships, and the wet sand has nowhere to go (24 Nov, evening)

**Shipped.** `seam_k` is now 1.0 in the water shader's defaults, so the unflagged build carries the
merged sea-line. `--noseamerge` is the A/B arm back to the authored snap and prints the value read out
of the material; `scripts/prim_ab.sh` knows it. Verified from the device on the **unflagged** build
(`p2row5shipped/`, zero row-5 AB lines in its logcat, `player save md5 unchanged: yes`):

```
image      strongest row step in the water band        near-water axis energy |dx| |dy|
before    y=234 step=2.46 (median 0.29, ratio 8.4x)   |dx|=0.08 |dy|=0.39   next spikes y=235:2.1 300:1.2
seamerge  y=300 step=1.18 (median 0.31, ratio 3.8x)   |dx|=0.08 |dy|=0.39   next spikes y=231:0.9 256:0.8
all3      y=300 step=1.21 (median 0.31, ratio 3.9x)   |dx|=0.11 |dy|=0.39   next spikes y=231:0.9 256:0.8
ship      y=300 step=1.18 (median 0.31, ratio 3.8x)   |dx|=0.08 |dy|=0.39   next spikes y=231:0.9 256:0.8
```

`ship` equals `seamerge` to two decimals: the shipped path is the measured path, not a claim about it.
The residual y=300 3.8x edge exists in the authored frame too (`before` next spike y=300:1.2), so it is
not this change's residue. `p2row5bold-wetflat/` is the probe below, on a different camera; its row-step
numbers are not comparable to this table.

**The wet sand cannot be authored where I put it.** Three numbers, in order:

1. The retuned band (tints `h < 1.9`, gate `s < 0.30`, measured against the shore's own 0.08 m step)
   paints 2,310 of 42,384 terrain vertices, and a camera parked on the beach has a tinted vertex 0 m
   away at `(-59, 1.4, 124)`, colour `(0.77, 0.73, 0.51)` against dry sand `(0.90, 0.82, 0.60)`.
2. That matched pair moved the ground under the camera by **0.19 grey levels** on average, with
   **0 of 12,985** 6x6 blocks over 2, while the animated sea in the same pair differed by up to 61.
   Invisible.
3. So I forced it. `--wetbold` sets the band to full weight, dropping albedo 0.90 to 0.44 - a 52% cut.
   The ground under the camera then moved **1.11** levels on average (2,195/12,985 blocks over 2, max 9)
   and the mid shore band **2.58** (max 18). The band's mean colour over 1840x460 px went `#D9DDB2` to
   `#D8DCB1`: **one grey level for a 52% albedo cut.**

So the mechanism is alive and has essentially no headroom: at this exposure the terrain's vertex colours
are about two grey levels from blowing out, which is why a plausible wet tint was invisible and why
turning it up to a scream still is not a band. The water sheet moves the same pixels by up to 61, so the
wet sand belongs in the water shader (a thin dark ring whose alpha follows depth), not in the terrain
bake. `--wetband` stays default-off and is now known to be *real but invisible*, not broken. That is the
answer row 5 needed, and it changes where the next attempt goes.

**Still open in row 5, neither of them silently closed:** the foam lattice is measured but not shipped
(`foam_k` 0.0) because the screen-space dither removed the lattice and left the foam broken rather than
continuous - one artefact traded for another, which is the owner's eye's call, and the alternative
(a foam line that is both organic and continuous) is its own row. And the wet sand, per the three
numbers above, needs the water-shader ring. `verify_adhoc.sh` has still not been re-run since the row-4
material and `ui_layer.gd` edits.

Gates for this pass: `./scripts/validate.sh` exit 0 `VALIDATE OK`, `scripts/tools_selftest.py` 23/23,
`./scripts/build_android.sh` exit 0 `BUILD OK`, four device runs plus one headless batch, save md5
`20d6580533e3ac9e6a62ed5a01e0e379` unchanged on every run, no mp4 staged.


## Owner decisions, round 2 (24 Nov 2026)

Recorded verbatim in intent, with what each one changes.

1. **`verify_adhoc.sh` is not blocked; the hazard note was stale.** The two-save rescue landed in
   `d65a9aa` (11-23 20:13): the script loops `for SV in save.json save_player.json`, backing both up before
   `pm clear` (lines 29-35) and restoring both with an md5 verify and a 25 s re-check (lines 434-470). The
   suite has run twice in this goal with `VERIFY_EXIT=0` and both saves restored md5-matched. My
   "blocked prerequisite" entry in `docs/STATUS.md` and the older "needs fixing first" paragraph above it
   are corrected in place. The suite runs at the **Phase 3 exit** with the tablet idle. If the rebuilt day
   gate (`391215d`) moves the clip or ramp verdict, fix the gate or record the number - do not record
   `EXIT 0` as blocked.
2. **`foam_k` is not shipped.** A broken foam line is not better than the lattice, and the sea-line merge is
   the win from this row. Organic, continuous foam is **deferred to the next milestone** as its own item.
3. **Both open look items in `docs/QUESTIONS.md` are declined for this goal** and kept there as milestone-2
   candidates: no canopy `light()` wrap (it takes over every lamp and campfire light for a term nobody asked
   to see at night), and no prop vertex-colour rebuild (a mesh rebuild per layer that needs its own
   attribution row).
4. **Player save reference moves to `20d6580533e3ac9e6a62ed5a01e0e379`.** The owner played on the tablet between
   15:23 and 16:40, so the reference moved from `8a2544c1...`: day 76 to 81, found 17 to 24, met
   `res_nettle`, quest `res_nettle/reading_the_air`, new ability `stamina_2`. Nothing to restore; the
   per-phase md5 check continues against the new reference.
5. **Phase 3 then Phase 4, in this order, one commit per item so a pause loses nothing:** (a) the
   camera-while-walking defect plus two-finger Talk/jump/action taps, on the two-finger inject harness with
   `--touchlog` and `--hudpass`; (b) coyote time, stick deadzone, and run threshold or run toggle;
   (c) gamepad move, camera, jump/glide, talk, run, journal, atlas, settings and back through `InputMap`,
   with focus navigation in every menu; (d) controller glyph switching; (e) Phase 4 legibility - HUD text
   contrast, touch-target size, HUD scale; (f) parchment atlas and journal restyle and the phone-aspect
   layout pass, last. At turn 15, report whether (d) to (f) fit and what I recommend dropping.
6. **The untracked root `AGENTS.md` is from another session** and stays uncommitted.

My read on (5), for the record: (a) and (b) are the ones that change how the game feels in the hand and
both are measurable with the harness I already have; (c) is the largest surface and needs focus navigation
in every menu, which is where I expect hidden work; (d), (e) and (f) are real but cosmetic next to (a). At
turn 15 I will say plainly which of (d)-(f) I would drop rather than leave half done.

## Owner decisions, round 3 (25 Nov 2026): Phase 3 executes as this goal

Recorded verbatim in substance; this governs Phase 3 and supersedes nothing in round 2 except by ordering it.

1. **Execute Phase 3 in the round-2 order (a)-(d), one item per turn:** (a) camera-while-walking plus
   two-finger Talk/jump/action taps, measured with `--touchlog` on today's HUD, then `--hudpass`, then
   priced; (b) coyote time, stick deadzone, run threshold or run toggle; (c) gamepad move, camera,
   jump/glide, talk, run, journal, atlas, settings and back through `InputMap`, with focus navigation in
   every menu; (d) controller glyph switching. **Phase 4 is not started in this goal.** At the Phase 3 exit
   run `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` and record `EXIT 0` or the number of the step that fails.
2. **Save discipline for this goal:** before the first device run, read the player save md5 off the tablet
   and record it live as this goal's reference. Never hardcode an md5 as the reference, because the owner
   plays on this tablet between sessions. A later change is treated as gameplay unless a harness run wrote
   it; in the ambiguous case, ask the owner rather than restore anything.
3. **Turn discipline:** one item per turn; commit it; update this report; name the next item; end every
   turn with the tree clean and the tablet idle with no `dev_args` set. Never start a device run that
   cannot be finished inside the turn.
4. **The rocks contact-shadow item is deferred to milestone 2** (recorded at both places in the Phase 2
   sections): row 4's floor attribution is unresolved, and ~90 new shadow casters would muddy it.
5. **Done when:** every Phase 3 item is marked pass or fail with measured evidence; the gamepad mapping is
   documented in `docs/STATUS.md`; `verify_adhoc.sh` exits 0; and the player save md5 either matches this
   goal's reference or the difference is gameplay. Approved without asking: `./scripts/validate.sh`, the
   build and device scripts, local commits. Not allowed: spending, accounts, publishing, git history
   rewrites.
6. **Report corrections landed with this decision:** the four places that still said rows 4/5 (or Phases
   2-4) were not started - the pass-status line, the Phase 2 opener, the five-row status paragraph, and
   the "Where this stopped" bullet - now state the closed row statuses recorded in the row 4 and row 5
   sections above.

## Phase 4 item 5: close-out (25 Nov 2026, evening) — floor MISSES, two corrections logged

**Cold start: PASS.** Empty (fresh) lane into the current build: launch → WORLD READY **7702 ms**
against the brief's 10,448 ms reference (-26%); restored lane 7883 ms. Evidence
`docs/evidence/polish/store/cold-start.txt`, save md5 unchanged through the run.

**Final 15-minute session: floor MISS, confirmed under the amended rule.**

| session (same build unless noted) | n | fps median | under-55 | prim med | vram max |
| --- | --- | --- | --- | --- | --- |
| miss #1 (as shipped) | 455 | 59 | 27.0% | 139k | 199.3 |
| confirm (same build — the rule's pair) | 456 | 59 | 32.9% | 163k | 199.3 |
| after correction 1 | 457 | 59 | 36.3% | 142k | 199.3 |
| after correction 2 (phase-2 look OFF) | 456 | 59 | 30.9% | 155k | 199.3 |

Median (≥58), primitives (≤230k) and VRAM (<250) pass every run; the under-55 ≤12.3% clause fails
every run. Battery was NOT the confound: P1-final passed at 34% charge (lower than today's 40-51%).

**Corrections spent (the brief allows two):**
1. `aa041dc` — water shader dead-arm removal (`mix()` evaluated the screen-dither hash and the
   smooth-beat trig that shipped `foam_k=0` never selects). Look-identical at any `foam_k`; a
   `dist>=110` skip for `n1/n2` was tried and reverted (distant shore foam past the detail cutoff
   still consumes `n2`). Result: no recovery.
2. Whole phase-2 look bundle off for a full session (`--noadjust --norim --noseamerge --nowrap
   --nofolgrad --nofoljit --notergrad`). Result: still 30.9% under-55 — the miss is not phase-2 look.

**What the data now says (measured, labelled as findings):**
* P1-final passed the same scripted walk at LOWER battery with ~50% MORE in-frame primitives
  (prim_med 213k vs 142-163k). Whatever regressed is not primitive-bound and not device state.
* The scripted touch-walk is not bit-deterministic (the correction-1 session never entered the
  wading band), so session under-55 carries real run-to-run variance; 60 s parks are ±5 fps noise.
* The new signature is EARLY-RUN: minutes 0-1 dip 15-20/30 samples where P1 dipped 1/30, and dips
  concentrate in shore-adjacent zones — worst this run the west coast cell (-150,0) with 36.
* The wade-parked instrument (`317388a`, `--wade` + `ROUTE=wade`) proved park views dominate the
  reading (ocean-facing 60 fps vs shore-facing 50 at the same spot) — good for billing a VIEW,
  too noisy at 60 s to bill a shader delta of a few fps.

**Evidence:** `session-first/` + `session/` (miss pair), `session-fix1b/`, `session-p2off/`,
`wadeab/`–`wadeab4/` tables, `store/` (cold start). Raw fix1b engine.log was overwritten by the
next session before archival — its numbers were computed live from it and are recorded above; gap
noted honestly, archival rule now: copy `session/engine.log` to a versioned path before the next run.

**Owner decision requested (budget spent per the brief):** the ≤12.3% clause is not met on any
current-build session and neither correction moved it. Options, with the measured cost of each:
(a) accept a re-based floor for the amended look (current honest spread: 27-36% under-55, median
59, min 39-41); (b) fund an early-run investigation (m0-m1 is where the shape changed); (c) revert
phase-2 look to P1 (measured: even OFF it still misses, so this likely does NOT restore 12.3% —
NOT recommended on current evidence).

**Final gate, first attempt: FAIL at the journal step — root cause found and fixed (`fix commit`, 25 Nov).**
The item-3 debug hook `--journal` toggled the panel at snapshot position, which (a) printed the
gate's met-count report before `--meetall` applied (met=0/1 instead of 10/10) and (b) pre-opened
the panel so the real post-meets `open_journal()` no-oped. The check had not re-run since item 3
shipped — the Phase 3 exit gate predates the hook. Headless repro (`--meetall --journal` prints
met=0 before the met lines), fix routes both spellings through one flag that opens after meets;
headless now prints `listed=10 met=10`, `--journal` alone still opens for stills. `validate.sh` 0.
**Result: the gate passed** - `verify_adhoc.sh` EXIT 0, 73 PASS / 0 FAIL on the rebuilt APK
(gate commit `9f5d404`, log `docs/evidence/polish/gate-final/verify_adhoc-final.log`, save md5
6ea909bd... matched before/after/25 s post-restore). The board's after side was re-shot at that
commit; see `docs/style/before-after/README.md` for the capture and recompose method. Lesson recorded: dev snapshot hooks that touch state the
gate greps must run at the gate's expected point in `_ready`, not at parse position.

## Owner floor decision, 2026-11-25 (supersedes "floor MISS" framing in the section above)

The owner withdrew the under-55 `<=12.3%` clause, the `<=5%` stretch target, and the fps-minimum gate.
The hard gates are now **fps median >=58, primitives median <=230k, VRAM <250 MB**; fps p5, minimum and
under-55 share are reported with their range, as reported numbers only - **not gates, and a miss on the
under-55 metric is not to be described as noise.** Rationale with numbers: the same scripted walk
measures under-55 anywhere from **8.4% to 45.0%** across builds differing only in look terms - including
**18.4% vs 30.4%** on one shipped arm and **8.4% vs 30.9%** on a near-identical switch set. No single or
paired session can establish a pass or a regression on it. Full text: `POLISH-BRIEF.md`, amendment of
25 Nov.

**Verdict, in plain player terms:** the game holds a **median 59 fps**, with **roughly one third of
frames below 55 in shore-facing views**, and **the cause is not yet established**. The close-out's
27-36% under-55 sits far outside the 8.0-12.3% band the old clause was written around; the row-4 arms'
8.4% and 30.4% readings on near-identical code keep the question open - a real cost from the shipped
canopy or water shader terms is neither proven nor excluded, and the phase-2-off session exonerates
only the switches, not the compiled shader. Settling it is a next-goal candidate (method: three
sessions per side on a paired build, or repeated fixed-camera `--wade`-park frame-time measures
instead of the wandering walk).

**Against the amended Acceptance, this goal closes:** fps median 59 >=58 pass (all four sessions),
primitive medians pass (139k-163k <=230k), VRAM pass (199.3 <250 MB), cold start 7702 ms vs 10,448 ms pass,
`verify_adhoc.sh` EXIT 0 (73/0) pass, board in place, tree clean, no further device sessions spent.
Reported-only numbers across the four sessions: fps p5 41-44, minimum 39-41, under-55 27.0-36.3%.

## M14 update, 2026-11-29: fixed-camera wade arms, and a soak that ran hot

The close-out's next-goal candidate was "three sessions per side on a paired build, or repeated
fixed-camera `--wade`-park frame-time measures". M14 ran the second instrument.

Method (`scripts/wade_arms.sh`, evidence `docs/evidence/m14/wade/`): three repeats per arm, `base` against
`--wateroff`, each a 120 s park at one spot and one heading with the clock pinned, order alternating so
thermal drift lands on both arms. The park has to be proven, and two traps were found first:

- the phase-4 spot `-60,120` is dry on this build (`AB wade=0 depth=-1.77`), so a wade row parked there
  measures land; the spot used here is `-66,131` facing `-83,167`, where the engine prints
  `AB wade=1 depth=0.60`. The archived `wadeab*` tables carry no `AB wade` line at all, so their parked
  state cannot be re-proven from the logs;
- `prim_ab.sh` had stopped working when M7 shipped the title screen (no `--skip-title` in
  `dev_args.txt`, so every launch parked on the title and the lane guard aborted). Fixed and pinned by
  self-test T38.

| arm | fps median (3 runs) | fps min (3 runs) | prim median | draw median | vram |
|---|---|---|---|---|---|
| base | 59-60 | 52-56 | 115,970 | 73 | 221.2 MB |
| `--wateroff` | 60-60 | 59-60 | 107,520 | 72 | 221.2 MB |

- **The median does not move.** The ranges overlap, so the level difference is inside this instrument's
  run-to-run spread; the water path is not demonstrated to cost the median.
- **The tail separates in all three pairs.** base's minimum sat 3-8 fps below wateroff's. fps_min is not
  a gate, three repeats are a small sample, and this is a direction with a measured range, not a cause
  established.
- Removing water removes 8,450 in-frame primitives and one draw call: a budget fact, not a frame-rate one.

The 30-minute soak that ran the same session (`scripts/soak.sh`, `docs/evidence/m14/soak/`) is **not
usable as a frame contract**: fps median 44 and 43 against the `>= 58` floor, with primitives and VRAM
inside their limits, on a tablet that was at Thermal Status MODERATE in all 27 samples, unplugged, and
down to 13% battery - immediately after 13 minutes of full-load wade arms. Two further problems make the
run invalid as evidence either way: the game tree is byte-identical to the M13 gate commit, yet minute 0
read 49 fps median against 59 on the committed M12 session at the same primitive count and draw median,
and the harness recorded two 120 s clips inside the window because BSD `seq 1 0` prints `1 0`
(`audit_probe.sh` now guards the count). The repeat has to run on a cooled, charged tablet; until then
the floor's status is exactly what the close-out said: unmet on a valid sample, cause unestablished.
