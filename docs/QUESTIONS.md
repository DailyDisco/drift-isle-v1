# Non-blocking questions

Things the polish work raised that are decisions for the owner but do **not** stop the work order. Each one
names what I did instead, so the work keeps moving and nothing here is a request for permission to
continue. Answering any of them just changes a later row, not this one.

## Row 4 - canopy wrap lighting needs a custom light function, so it is not free

`docs/POLISH-BRIEF.md` Phase 2 asks for wrap lighting on "terrain, props and foliage". The engine ships
wrap lighting as a material property (`diffuse_mode = DIFFUSE_LAMBERT_WRAP`), which I applied to the two
`StandardMaterial3D` families (terrain, props) behind `--terwrap` and `--propwrap`. The canopy family is a
`ShaderMaterial` (`FOLIAGE_SHADER` in `game/scenes/world.gd`), and in Godot 4 the only way to change a
diffuse terminator in a shader is to write the `light()` function - which takes over **every** light on
that material, including the harbour lamps and the campfire that light the trees at night. That is a night
regression risk on a look term nobody has asked to see at night.

**Done instead:** the canopy family got the two storybook terms that live in `ALBEDO` and touch no lighting
path at all (vertical gradient `--folgrad`, per-canopy value break `--foljit`), and the wrap question is
left open for the canopies.

**Your call, whenever:** approve or decline a canopy `light()` that handles the sun plus every omni light by
hand, priced on the attribution table like anything else, and re-checked against the night frames before it
is kept. Declining it is fine - it just means pillar 4's wrap term covers ground and props, not trees.

**Owner verdict, round 2 (24 Nov): declined for this goal; milestone-2 candidate.** A custom `light()`
takes over every lamp and campfire light for a term nobody asked to see at night. The wrap question for
canopies stays open on this list rather than being answered by a hand-written light model.

## Row 4 - per-instance colour variation on props needs vertex-coloured prop meshes

The cheap channel for "these five crates are not all exactly the same colour" is `MultiMesh` instance
colours, which the engine feeds in as a vertex colour. It only reaches the screen when the material has
`vertex_color_use_as_albedo` on, and the prop family's cached `Art.mat()` materials do not (they use
`albedo_color`, which is what keeps every hand-placed prop on one shared material). So a `--propjit` switch
would have been inert - the worst kind of measurement.

**Done instead:** the per-instance variation went where it is already live, in the canopy shader
(`--foljit`), and the prop family keeps its single flat colour per prop type.

**Your call, whenever:** whether it is worth rebuilding the instanced prop meshes (trunks, rocks) with a
colour array and switching those layers onto the vertex-colour material to get per-instance variation on
props. No draw calls change, but it is a mesh-build change per layer, so it deserves its own attribution
row rather than being folded into this one.

**Owner verdict, round 2 (24 Nov): declined for this goal; milestone-2 candidate.** It is a mesh rebuild
per layer and needs its own attribution row, which is exactly what the paragraph above asked for - the
answer is that the row is not in this milestone's budget.

## Row 4 - roughness variation is the last item of checklist row 5 I have not priced

`docs/evidence/polish/art-checklist.md` row 5 lists "roughness variation" alongside the wrap and gradient
terms. Every shaded surface here ships `roughness = 1.0`, which is why nothing has a specular sheen; a
variation would be a material property, so it is cheap to switch and cheap to price, but it is a different
look question from the wrap (it changes how the sun reads on wet rock and roofs, not how shadow ends on a
form), so it is not folded into row 4's table.

**Done instead:** logged here, and row 4's table prices wrap and gradient only.

**Your call, whenever:** name which surfaces should stop being perfectly matte, or say the matte look is the
look and I will mark that half of row 5 met-by-decision with your word for it.

## Row 4 - if the ground terms help at dusk and hurt at noon, is that a per-hour blend or a no

⏳ Open while the per-switch stills are being re-read (the first read of the noon comparison was compromised
by padded cells in my own composite, so nothing is concluded - see `docs/POLISH-REPORT.md` row 4).

The dusk read of the same crops is unambiguous: the wrapped, gradient ground reads as low warm light instead
of a flat grey wash. If the noon read says the same terms grey the open ground out, the honest options are
(a) keep them all day, (b) keep them and weight the terrain gradient by `day_k` so it fades at high sun -
which is what row 3's `--zenith` already does for the sky, so the mechanism exists and is cheap, or (c) keep
the prop and canopy terms and drop the terrain one.

**Done instead of waiting:** all five terms stay switchable and default off, so whichever way this goes costs
a flag flip, not a rebuild, and the session pair that prices the kept look already has an off arm
(`prim_ab.sh`'s `row3look`).

**Your call, whenever, if the read splits by hour:** blend, keep as-is, or drop the terrain term. I will not
pick a taste for you on evidence from one hour of the day.

## Phase 3 - "can't look around while walking": measure the routing first, or ship the pass-through and check after

Your bug report is an instruction, and it is the only phase-3 item I can act on without waiting, so it moved up.
What is settled and what is not:

- Settled from the code and your own `UPOINT` log: the look half starts at 45% of canvas width, and the thumb
  cluster (JOURNAL / ATLAS / SETTINGS / JUMP) covers 1332x345 px of it on the panel, plus the stamina band and
  the atlas preview. Every one of those controls is `MOUSE_FILTER_STOP`, and one finger cannot both hold JUMP and
  turn the camera. The joystick is in the other half, so the walking side is not the suspect.
- Not settled: which control actually eats your second finger. Headless cannot answer this - an injected
  `InputEventScreenTouch` reaches no `Control.gui_input` at all (0 hits even on a bare full-rect control I
  planted as a test of the harness itself), and `adb shell input swipe` is single-pointer, so it cannot express
  two fingers. That is why the probe drives `sendevent` slots on the real tablet instead.
- Ready and idle by default: `--touchlog` (prints which finger the pad took and the first four camera drags) and
  `--hudpass` (sets `MOUSE_FILTER_PASS` on exactly those 7 controls; `AB hudpass=1 controls=7`, and `validate.sh`
  boots with 0 `TOUCHLOG` lines, so an unarmed build is today's HUD).

**Done instead of waiting:** both switches ship off, the two-finger probe is written and its verdict logic is
verified against a stubbed `adb` (21/21 ad-hoc checks, three distinguishable outcomes, hard stop if the save
moves), and the tablet queue is single-tracked so the two never overlap.

**Your call, whenever:** measure first (build with `--touchlog`, run the probe on today's HUD, then patch what it
convicts - my recommendation, because a wrong `mouse_filter` change can eat a tap and the geometry argument is
not a verdict) or fix first (build with `--hudpass`, then verify both states). Either way it is one build and one
~4-minute probe, so the answer is at most one device slot away.

## The session log collector dies on its own - cause unidentified, worked around, not fixed

Two 15-minute sessions in a row produced a log that stopped 46 s and 30 s in while the engine kept running, and
`phase session done` still printed, so the run reported success on 18 of ~440 samples. Nothing in
`scripts/audit_probe.sh` kills the pipe that early (only the `kill $LOGPID` at the end), so the cause is
unidentified and I am not naming one.

**Done instead of waiting:** a second, poll-based collector for the re-run - read-only `logcat -d` dumps every
45 s, plus a merger that refuses to call a log a measurement when the span is shorter than the protocol or when
it contains a hole (self-tested: a complete 15-min window passes, a 162 s hole fails, a log that died at 44 s
fails). The suite script itself is untouched.

The collector tooling carries its own ad-hoc verification (14/14 checks, labelled ad-hoc, not suite green): a
complete window is accepted, a 162 s hole and a 44 s log are both refused, the poll collector never issues
`logcat -c` (so it cannot clear the buffer it is reading), a save read that returns nothing aborts a run before
any device traffic rather than comparing two empty hashes, `OUT`/`LANE` come from the environment so lanes cannot
collide, and the copies committed in `tools/` are byte-identical to the versions that produced these logs.
Canonical gates on the committed tree: `./scripts/validate.sh` → `VALIDATE OK` (exit 0), `scripts/tools_selftest.py`
→ `23/23 PASS`.

**Your call, whenever, if you want the root cause:** say so and I will spend one short run bisecting it
(`logcat -d` poll vs streaming pipe, and whether `screenrecord`'s teardown is what takes the pipe down). It is
not blocking: both shipped-look sessions (lanes `p4keep2`, `p4keep3`) were collected with the poll method and
their logs pass the span and hole checks.
## Row 5 (water): which straight edge the eye catches, and the framing that cannot show a shoreline

Neither of these blocks the work; both are recorded so the next session does not re-derive them.

1. **Three straight edges exist in the water, and the crop cannot say which one the harbour line at y≈470
   is.** The near sheet is a finite world-axis square with its own hard colour edge (proved by
   `--aerial --nofog`); the seabed is declared a flat -8 m outside the island's 340 m box, which snaps `wd`,
   `base` and `ALPHA` in a single frame (`world.gd:86-87`, `97`, `114`); and the ripple normals are switched
   off by distance, fully gone at 110 m from the centre (`world.gd:83`), while the park sits at 133 m. The
   planned `--seamerge` switch removes the second one only, and the re-crop answers the question: if the line
   moves or softens it was the box clamp, if it is untouched it is the square edge or the `detail` fade. No
   opinion is recorded before that run.
2. **`--athollow` cannot frame the waterline it is named for.** It parks correctly
   (`DEVAT hollow_pool=(-74.2, 3.9, 61.6)`) but the follow camera looks down into the island interior, and the
   captured frame contains no near waterline at all. Anything that needs a shallows crop must pass `--face`
   toward open water as well. Recorded because the switch's own comment ("the frame has to show the water")
   reads as a guarantee the frame does not keep.

## Row 5 open, non-blocking (2026-11-25 fix pass)

1. `--wetband` printed `AB wetband wet_k(h=0.2,flat)=0.99`, which was the arithmetic of the band, not
   proof the mesh used it. Before/after sand pixels moved 0.01-0.05 grey levels where a 0.62 lerp to
   (0.44,0.40,0.33) moves ~25. The counters now say which half was wrong: the flag **does** reach the
   bake (`AB wetband tinted=984 of 42384 shore colour calls, h<1.15: 4380, s<0.30: 17520`), so the
   band fires on 984 vertices and none of them were in the `seashore` crop. Open question: where are
   those 984 vertices, and why is the cove the crop stands in not one of them - the crop is at
   `--at -60,120`, and `wet_tinted` is a global count that says nothing about position. Next worker:
   print the tinted vertices' bounding box (or count them within 40 m of the player) before touching
   the thresholds, because h<1.15 covers only 4380 of 42384 calls and may simply be the wrong window
   for this island's shore heights.
2. The lattice claim rests on the eye, not a number: my axis-energy metric measures one-pixel steps
   and the cells are 12-60 px, so 0.08 -> 0.11 neither proves nor disproves `--foamcell`. A periodic
   metric (block-mean bimodality or an autocorrelation at 12-60 px lag) is owed before the checkerboard
   item can be called closed - and the lake shallows, which the brief names, have still never been
   cropped, because `--athollow` faces the mill.
