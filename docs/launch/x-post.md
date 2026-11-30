# X post: a frontier plan, executed locally

All numbers below are from the repo, not estimates. Replace nothing without checking the evidence file.

- 203 commits on `release/1.0`, milestones M0 to M14d.
- 15 device-gated milestones, one per session, each with a verify line in the plan.
- Final gate: 181 PASS / 0 FAIL, exit 0.
- Soak, 30 minutes: both halves median 60 fps, 0.0 percent of samples under 55, VRAM 201 MB.
- Onboarding funnel: first find 34 s, first resident 49 s, first ritual 116 s.
- Local inference for the whole run: 7.87M output tokens over 5,449 assistant turns.
- Content: 125 discoveries, 14 residents, 5 rituals, 10 letters, English and Spanish.

## Main post

> A frontier model wrote the plan. A local model executed it, one gated milestone per session.
>
> 203 commits on a cozy Godot game: HUD rebuild, audio, 14 residents, onboarding, a full graphics
> pass. Every milestone closes on numbers from a real tablet.
>
> Under 8M tokens of local inference. Thread. 

## 1: the setup

> The plan is one file. Each milestone has a verify line, constraints, boundaries and a stop rule.
> The supervisor reads a single state line: `Current milestone: M14d`.
> The lane executes exactly one milestone, then stops. No orchestration framework.

## 2: what the local model shipped

> Water: a square lattice replaced with tileable foam and a wet sand band.
> Ground: grass tufts, layered heather, 3 to 5 lobe canopies, batched contact shadows.
> Buildings: gabled mill, tapered lighthouse, planked dock, curved hull boat.
> HUD: parchment, no overlapping buttons, a journal that wraps instead of clipping.

## 3: it caught its own bugs

> The first mill roof crossed the ridge in an X. The lane found it in its own before/after board,
> rewrote the panel maths, re-shot the frame.

## 4: evidence, not vibes

> 181 PASS / 0 FAIL device gate. 30 minute soak: both halves median 60 fps, 0.0 percent under 55,
> VRAM 201 MB. Onboarding: first find 34 s, first resident 49 s, first ritual 116 s.

## 5: where it struggled

> One gate leg scrolls a settings list with injected swipes. It failed five runs on flaky wireless
> adb. The real cause was a layout bug: the last row sat under the thumb cluster.
> The fix was to make the sheet fit, not to weaken the assertion.

## 6: cost

> 20 seconds per step at medium effort, 2 to 3k tokens per minute.
> Wall time is the device, not the model: a 30 minute soak plus a 20 minute gate per milestone.

## 7: next

> Same pipeline with more workers, a frontier model keeping the plan honest.
> Playable build, closed test next.

## Media

- Boards (strongest): `docs/evidence/m14c/board-hollow-mill.png`, `board-moor-lighthouse.png`,
  `board-harbour-dock.png`.
- Clips: `build/media/*-web.mp4` (10 s, 1920 wide).
- Avoid for now: the harbour daylight hero frame (the gull lies flat) and the lake dusk frame
  (a sky artifact under investigation in M14e).

## Alt text

"Side by side game frames labelled BEFORE and AFTER: a flat green island with a plain box mill, then
the same view with a gabled roof, layered canopy and a wet sand shoreline."
