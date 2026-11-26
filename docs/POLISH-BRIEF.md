# Polish brief: look, controls and UI (milestone 1)

Status: ready to execute as one goal. This document is the brief; the goal text points here.

## Objective

Make Drift Isle look like the storybook island in `docs/ART-DIRECTION.md`, feel good under a thumb
and a gamepad, and present a calmer, clearer UI, without breaking the tablet's frame contract or the
player's save. The bar is "award-worthy, still cozy and inviting": no agent can certify an award, so
this brief turns it into measurable art-direction checks plus a before/after board the owner judges.

Order matters. The frame budget is already spent before the player moves (audit findings 3, 14, 15),
so this goal wins headroom back first, then spends it on the look.

## Baseline (from `docs/QUALITY-AUDIT.md`, build `756cc41`+)

| measure | baseline | budget (`docs/AGENT-RULES.md`) |
|---|---|---|
| spawn | `fps=60 draw=96 prim=295212` | 60 fps, ~100 draw, ~230k prim |
| 15-min free roam fps min / median | 41 / 55 | 60 target, 55 floor |
| samples under 55 fps | 44.2% (18.5% under 50) | ~0 |
| primitives median / max | 309,752 / 418,334 | ~230k |
| draw calls median / max | 146 / 659 (one step at `pos=97,-0,118`) | ~100 |
| VRAM | 212.8 MB | < 250 MB |
| cold start, empty / restored lane | 10,448 ms / 8,990 ms | < 10 s (Play Families) |

Controls measured or read from code: no coyote time; no stick deadzone; run needs ~92% stick
deflection (`player.gd:195`); jump buffer 0.15 s; Talk taps produced no `TALK press` while the
player was walking (finding 16); no gamepad support at all (zero joypad references in `game/`).

## Non-goals

- Milestone 2, the next goal, not this one: world shapes (layered trees, beveled rocks, hero props
  off naked primitives) and the character model (face, outfit, poses). ART-DIRECTION phases 2 and 3
  character half.
- No new gameplay, regions, residents, discoverables, abilities or content gating. Do not change
  stamina costs or ability ranges: 36 of 125 finds are gated by abilities (finding 10).
- No save-format changes beyond additive settings keys. No publishing, keystore, signing, store
  submission, spending, accounts or purchases. No paid assets or external packs.
- No git history rewrite (owner decision: leave the 62 MB of committed probe clips as they are).
- Leave the seven pre-existing modified `docs/tablet-*.jpg` files uncommitted and untouched.
- Never edit `game/.godot/`, `game/android/build/`, `build/` contents by hand, or keystores.

## Read first

- `docs/ART-DIRECTION.md`: the visual spec, pillars, anti-goals and acceptance checklist.
- `docs/QUALITY-AUDIT.md`: findings 3, 5, 6, 7, 14, 15, 16 and the device phase results.
- `docs/AGENT-RULES.md`: commands, budgets, string and addon rules, the `PERF` line contract.
- `docs/STATUS.md`: systems and dev switches.
- `scripts/audit_probe.sh`, `scripts/verify_adhoc.sh`, `scripts/check_frame.sh`: the save-safe
  device harness to reuse. Do not write a second harness. `audit_probe.sh` hardcodes
  `OUT=docs/evidence/audit` (line 20); make it overridable (`OUT=${OUT:-docs/evidence/audit}`) and
  run it with `OUT=docs/evidence/polish` so this goal never overwrites the audit's committed evidence.

## Safety, before anything else

1. Record device state (`low_power`, battery, charging, `wm size`, `wm density`). Pull
   `files/save_player.json` to `build/save-vault/polish-pre.json` and record its md5 (last known
   `a4c22fadab8e0b081908f0e26e55242a`; the owner may have played since, so the pulled value is the
   reference). The same md5 must read back at every phase boundary and at the end.
2. Fix finding 7: gate check [12] in `verify_adhoc.sh` launches `--fresh --lane gate` instead of
   rendering from the player's lane. One-file change; verify the gate still passes.
3. All probes use disposable lanes (`--fresh --lane audit` via the harness, or `--lane gate`). The
   player's save is never a test lane.
4. Known pitfall (finding 8): `WORLD READY` prints the pre-pin hour under `--hour`. Verify pinned
   hours from the frame, not that line.

Commit this brief together with the safety change.

## Phase 1: headroom

- Draw-call spike: the lead is the proximity-marker pass (`MARK near=4 of=109 r=46` beside the
  659-draw step). Confirm by measurement, then batch or pool it.
- Primitives: bring the free-roam median under ~230k (visibility ranges or LOD on MultiMesh foliage,
  cheaper far terrain, culling of off-screen props). Keep MultiMesh for foliage.
- Exit gate: `scripts/audit_probe.sh session` (15 min, disposable lane) meets the perf targets in
  Acceptance, and `verify_adhoc.sh` exits 0. Do not start Phase 2 until this holds.

## Phase 2: the look (ART-DIRECTION phases 0 and 1, plus sky, water and camera)

- Style board in `docs/style/`: three targets (aerial day, dusk harbour, character close-up),
  generated with image generation if available, palette swatches, and a current-versus-target gap list.
- Global look: palette, warm sun with cool sky fill, gentle rim light, soft shadows, atmospheric
  perspective, tonemap and adjustments on the Mobile renderer.
- A storybook material: wrap lighting, rim light, vertex-colour gradients and subtle noise on
  terrain, props and foliage. No outlines and no hard cel bands (anti-goals).
- Sky (finding 5): land, water and sky hold three distinct values at noon; deeper overhead blue;
  soft cloud puffs with alpha falloff; dusk horizon glow; night moon and 100+ stars.
- Water (finding 6): depth gradient, shoreline foam, wet sand, glints, no near/far seam, and the
  lake-shallows checkerboard gone, proven with a zoomed crop before and after.
- Camera: slightly lower FOV, gentle vignette and depth haze, framing that shows character and land.
- Every look change is measured: if one breaks the perf targets and two corrections do not recover
  it, revert it and record it.

## Phase 3: controls

Touch:
- Coyote time about 0.10 s; radial stick deadzone about 0.12 with the output rescaled; run reachable
  without a full-edge push (threshold about 0.75, or a run toggle in settings).
- Second-finger taps must work while the stick finger is held: Talk, jump and every action button.
  Lead, not yet proven: Godot Controls receive emulated mouse events from the first touch only, so
  `talk_btn.pressed` (`ui_layer.gd:220`) likely never fires for a second finger. Fix the input path,
  not the probe.
- Thumb comfort: button reach and size from the bottom corners at tablet and phone aspect; consider
  a floating stick that anchors where the left thumb lands.

Gamepad (new, Bluetooth controllers on Android and desktop):
- Left stick moves, right stick turns the camera, both with radial deadzones; jump/glide, talk or
  interact, run, journal, atlas, settings and back all mapped through the InputMap.
- Every menu (journal, atlas, settings, dialogue) is fully navigable with D-pad or stick plus
  confirm and back, with a visible focus state.
- On-screen prompts switch between touch and gamepad glyphs based on the last device used.
- Settings gain additive keys only where needed (for example camera sensitivity, invert Y).
- Document the mapping in `docs/STATUS.md`.

## Phase 4: UI

- ART-DIRECTION pillar 8: smaller, soft round buttons with icons instead of text labels, stamina
  integrated into the HUD, parchment atlas with ink lines, terrain, discovery icons and a clear player
  marker, and the journal on paper.
- Legibility: HUD text contrast of at least 4.5:1 against its local background, sampled from day and
  night frames; every touch target at least 48 dp at the device density.
- Layout: no clipping or overlap at the tablet's native size, at 1280x720, and at 2400x1080 phone
  aspect (restore `wm size` and verify, as the audit did).
- No new hardcoded player-facing strings in UI code (`docs/AGENT-RULES.md`).

## Acceptance (the goal is done only when every line holds, with evidence)

### Amendment - owner decision, 2026-11-24, corrected the same day (this governs where it disagrees with the list below)

1. **Draw calls are report-only.** 187 draw calls held 60/59 fps on the attribution route, so the
   `<= 100` line is withdrawn with no replacement ceiling: no median cap, no step gate, and no structural
   rebuild to chase a draw number. Record draw median and max for every measured change.
2. **Perf floor for every later change**, judged on a 15-minute session against the Phase 1 final
   session: fps median `>= 58`, under-55 share `<= 12.3%`, primitives median `<= 230k`, VRAM `< 250 MB`.
   Same-build sessions ranged 8.0% to 12.3% under 55 (final, replay2, replay3), so **a floor miss counts
   only if a second confirm session on the same build also misses**. fps minimum is a single-sample
   statistic: reported, not gated. The `<= 5%` under-55 line stays the stretch target, not the floor.
   This replaces the fps-minimum and draw-call clauses of the first Acceptance item below.
3. **Culling try: done.** Spatially chunked canopy layers were measured and reverted in `32b3ff0` (fewer
   primitives, worse dips). The dip investigation is closed: hiding water did not significantly change the
   dips (11.3% vs 8.0% under 55, p about 0.1). The dips stay an open perf item in the report; no further
   investigation in this goal.
4. **Then, in this order:** Phase 2 look, Phase 3 touch plus gamepad, Phase 4 UI - Phase 4 opening with
   the HUD video-memory breakdown (the HUD holds 132.8 MB of the 212.7 MB in use). Every look change is
   measured against the floor in (2); a confirmed miss that two corrections do not recover is reverted
   and recorded with its numbers.

### Amendment - owner decision, 2026-11-25 (supersedes clause 2 above; this governs the floor)

1. **Withdrawn:** the under-55 `<= 12.3%` clause, the `<= 5%` stretch target, and the fps-minimum gate.
   Rationale, with the numbers: the observed spread of under-55 share on the same scripted walk runs
   **8.4% to 45.0%** across builds that differ only in look terms - including **18.4% against 30.4%** on
   one shipped arm and **8.4% against 30.9%** on a near-identical switch set. No single or paired session
   can establish a pass or a regression on this metric. **Hard gates are now:** fps median `>= 58`,
   primitives median `<= 230k`, VRAM `< 250 MB`. The fps 5th percentile, minimum and under-55 share are
   reported with their range - **reported numbers only, never gates.** A miss on the under-55 metric is
   not to be described as noise.
2. **Open question, recorded honestly with evidence on both sides:** the 25 Nov close-out sessions sit at
   27-36% under-55, far outside the 8.0-12.3% band the old clause was written around - but the row-4 arms
   read 8.4% and 30.4% on near-identical code, so a real cost from the shipped canopy or water shader
   terms is **neither proven nor excluded**. The phase-2-off session exonerates only the switches, not
   the compiled shader. Candidate for the next goal ("settle the under-55 metric", see `STATUS.md`):
   three sessions per side on a paired build, or a fixed-camera frame-time metric such as the `--wade`
   park instrument with repeats, instead of the wandering walk.
3. **Close-out of this goal stands as delivered:** no further device sessions; tree clean, board in
   place, `verify_adhoc.sh` EXIT 0 (73 PASS / 0 FAIL), cold start 7702 ms, and every amended Acceptance
   item marked pass or reported with evidence in `POLISH-REPORT.md`.

Done when this file's amended Acceptance items are each met with evidence in `docs/POLISH-REPORT.md`,
`DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` exits 0, and the player save md5 is unchanged. Approved
without asking again: `./scripts/validate.sh`, the brief's device scripts on `TABLET_SERIAL`, local commits.
Still not allowed: spending, accounts, publishing, git history rewrites.

- [ ] Perf, final 15-minute session after all phases: at most 5% of samples under 55 fps, minimum at
      least 48, median at least 58; primitives median at most 230k; draw calls median at most 100 and
      no single step above twice the median; VRAM under 250 MB.
- [ ] Cold start into an empty lane no slower than the 10,448 ms baseline (report the value).
- [ ] `./scripts/validate.sh` passes; `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` exits 0, with the
      day check's clip at most 15% and ramp at least 1.00, and the night check passing.
- [ ] ART-DIRECTION acceptance items for palette and lighting, clouds and dusk and night, water, map
      and HUD each marked pass or fail with a frame path. Items owned by milestone 2 marked deferred.
- [ ] Before/after board in `docs/style/before-after/`: the same eight shots (harbour noon, harbour
      dusk, night, aerial day, moor, hollow, lake shore, peak) from the baseline commit and the final
      commit, side by side.
- [ ] Controls measured before and after: coyote time, deadzone, run threshold, and a deterministic
      two-pointer test (stick held on pointer 0, tap on pointer 1) that logs `TALK press` on desktop
      and on the tablet.
- [ ] Gamepad: an injected-event test (joypad motion and buttons) proves movement, camera, jump,
      talk and full menu navigation on desktop and on the tablet.
- [ ] UI contrast, touch-target size and three-aspect layout checks recorded with frames.
- [ ] Player save md5 identical at start, every phase boundary and the end.
- [ ] `docs/POLISH-REPORT.md` and `docs/STATUS.md` current; one commit per phase; tree clean apart
      from the pre-existing `docs/tablet-*.jpg` changes.

## Evidence

Write under `docs/evidence/polish/{baseline,perf,look,controls,ui,session}/` and `docs/style/`.
Frames (jpg) and text (txt/csv/log) only; `.gitignore` already keeps every mp4 out of history.

## Deliverable

`docs/POLISH-REPORT.md`:

1. Verdict in one paragraph: does it now look and feel like the target, and what is the biggest gap.
2. Metrics table, baseline versus final, for every Acceptance line.
3. Before/after board index and the ART-DIRECTION checklist with frame paths.
4. Controls and gamepad mapping table with measured values.
5. Owner checks the agent cannot do: one real Bluetooth controller session, one Talk tap with a thumb
   on the stick, and a "does this feel cozy" look at the board.
6. Next goal: milestone 2 (world shapes and character), with what this pass learned about budget.

## Stop rules

- Stop if the tablet is unavailable.
- Stop if the player save md5 changes or any restore fails: put `build/save-vault/polish-pre.json`
  back, verify the md5, and report.
- Stop before Phase 2 if Phase 1 cannot meet the perf targets; do not build the look on a failing
  budget.
- After two failed corrections to the same issue, revert that change, record it in the report, and
  continue with the next item; stop if a phase exit gate cannot go green.
- Budget: 20 continuation turns (Hermes `goals.max_turns`, native auto-pause). Report at turn 10 on
  whether Acceptance is still reachable inside the budget.
