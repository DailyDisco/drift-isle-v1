# Onboarding: the first five minutes

Status: executed by M13 (2026-11-29, `docs/evidence/m13/acceptance.md`). Written ahead of it
(2026-11-28) while M12 ran. The M13 lane executed this and amended two build-detail rows
(the first-frame measurement is the `TITLE frame` line; `WORLD READY` moved to world.gd:1324);
no number was softened.

## The bar

All times are measured from process launch, not from `WORLD READY`.

| event | target | counted when |
|---|---|---|
| first rendered title frame | < 3 s | the `TITLE frame t=` line the title prints once its button layout settles (title.gd `_report_points`; same settle rule TPOINT reports under, so "the title is on screen" is provable, not assumed) |
| `WORLD READY` on an empty lane | < 10 s | the world's own ready line (world.gd:1324) |
| first discovery | <= 60 s in all three runs | the find is recorded and its toast shown |
| first resident met | median <= 3 min | the conversation with that resident closes on its last line |
| first ritual completed | median <= 5 min | the ritual's done state is set, not when its prompt opens |

No ANR in logcat during any run.

## What the player sees, in order

1. **Arrival.** The spawn heading is already the bearing to the dock head
   (`HARBOUR_LOOK_YAW`, world.gd:386), so the shot after the title shows the dock, the boat and
   Maren at once. Keep it. Do not add a camera move; the existing heading is the design.
2. **One goal on screen.** The unlit lighthouse above the harbour is the visible "not yet". It
   needs no text. Anything that adds a second, competing goal in the first minute is out.
3. **First discovery on the walked line.** The nearest discovery must be visible from the spawn
   heading and reachable without turning around. A player who walks straight at the dock should
   trip it inside a minute; if the nearest one sits behind the spawn, move the arrival
   experience, not the discovery.
4. **First resident at the dock head.** Maren is the natural first conversation, so nothing may
   stand between the spawn and the dock head: no gated prompt, no collider, no fog line.
5. **First ritual in sight of her.** The soup pot (M11) has to be visible from where the Maren
   conversation ends. If the player has to search the harbour for it, the funnel loses the
   five-minute target and no amount of hint text fixes that.

## Hints

Diegetic, one at a time, faded on the action they ask for, never blocking movement, and never
two at once. Reuse the shipped `hint.*` keys (world.gd:375) and their toast path
(world.gd:3493) rather than a second hint system. A hint that repeats is a bug: the player has
already read it.

The onboarding hints are not the `hint.swim` / `hint.climb` unlock hints. Those fire on a blocked
affordance; onboarding fires on the absence of progress, and the difference must be visible in
the code, not inferred.

## Instrumentation contract

Three lines, printed once each, on the existing print channel:

```
ONBOARD first_find=<id> t=<seconds since process launch>
ONBOARD first_resident=<id> t=<seconds since process launch>
ONBOARD first_ritual=<id> t=<seconds since process launch>
```

Rules:

- `t` is measured from process launch, from the same clock on every line, so the three compare.
  (Built: `t` is Godot's tick clock, `Time.get_ticks_msec()`/1000. It starts when the process
  starts and the engine's own init is <1 s behind the ActivityManager `Start proc` stamp, so the
  ONBOARD clock and the boot CSV's proc-anchored deltas agree to under a second. The tick clock
  is what makes all three lines comparable.)
- Printed exactly once per lane. A relaunch on a used lane prints nothing, because the events
  are already in the save; the run that matters is a fresh lane.
- A conversation counts when its last line is dismissed, not when it opens. A ritual counts
  when its done state is set, not when its prompt appears.
- The existing `WORLD READY` line keeps carrying `found`, `met` and `loaded`; do not duplicate
  those in the `ONBOARD` lines.

## The three runs

- Fresh lane per run, real touch input, normal movement, Talk and ritual inputs.
- No coordinates, no teleports, no injected progress, no routing notes, no scripted camera.
- A missing event is a miss. Two misses on the same event is a failed acceptance, not a retry
  until it passes; fix the arrival instead.
- Record the lane name and the save md5 before and after each run, and the three `ONBOARD`
  lines verbatim in `docs/evidence/m13/`.

## Out of scope

A tutorial menu, a checklist panel, a spawn vignette cutscene, difficulty or guidance settings,
and any new content. M13 changes how the existing island is met, not what is on it.
