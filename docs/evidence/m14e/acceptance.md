# M14e acceptance: three visible defects (launch media pass)

Date: 2026-11-30. Executor: omp, local Flash-Next only. Tree before work: `1a009ad`
(M14d closed, gate exit 0). Branch `release/1.0`.

**Status: CLOSED. `Current milestone` moves to M15.**

## What the three defects actually were

Each roadmap premise was A/B'd first, as the milestone demands. Two of the three premises were
wrong, and the frames say so.

1. **"Grey contact slabs (the contact layer drawn as opaque plates)"** - `--nocontact` removes
   nothing visible (plate region 146.2 -> 146.4, 4,168 px frame-wide at threshold 12): the batched
   disc layer was already a soft darkening. The plates are the **gull's hard directional shadow**
   of its own boxy 40 cm body - they lift with a temporary `--shadowoff` arm (146 -> 215).
   Full attribution: `slab-attribution.md`. Fix: the gull's six parts stop casting
   (`shadows = false`); it joins the secondary canopy blobs already out of the shadow pass since
   the M8 frame-budget A/B. No new shadow caster anywhere; none removed except the bird's own.
2. **"A vertical white streak in the sky over the lake at dusk"** - not the sky shader, not the
   moon, not a discovery shaft (the earlier `streak-is-a-pillar.md` note is falsified by ray-march,
   a screen-space picker and the light test; `streak-is-peak-snowline.md`). It is the Old Peak's
   near-vertical flank carrying the full snowline colour, lit edge-on by the low sun. Fix: the
   snow weight gates by the same cliff-slope ramp the rock lerp uses - one vertex-colour rule in
   `_terrain_color`, no heightmap change, no post. Measured on the matched rig: sky-band column
   excess **+12.6 -> +4.3 grey**, the streak pixel itself 169 -> 131 against a 153 sky beside it;
   the noon plateau cap is unchanged (`peak.png`). Moon already reads as a disc
   (`moon-disc.png`; gate [11] unchanged).
3. **"The gull lying flat on the sand"** - the bird never landed at all: it orbited a fixed height
   and its box wings dipped through the sand at the bottom of each bob. Fix per
   `gull-rig-note.md`: stand-still for 2.5 s folds the wings (each panel's own transform lerps to
   lie along the back, primaries past the tail), sets the bird on `ground + 0.22`, and clamps the
   flight path to a floor so no pose can clip the ground again. The body was redrafted to the rig
   note's numbers (1.35/0.85/0.95, 0.10 rad nose-up, tail wedge). `GULL built at=` still prints;
   no new nodes outside the gull; the beat and follow logic are the M14d code with `(1 - rest)`
   scaling.

## What changed

- `game/scenes/world.gd` only (89 insertions, 17 deletions):
  - `_terrain_color`: slope gate on the snowline (defect 2).
  - `_build_gull`: per-part `shadows = false` (defect 1), rig-note body + tail wedge + nose-up
    frame, panel/tip node refs kept for the fold.
  - `_update_gull`: rest machine (`_gull_rest`/`_gull_still`/`_gull_last_pp`), ground clamp,
    panel fold lerp. Flight at `_gull_rest = 0` reproduces the M14d build transforms exactly.
- `scripts/m14e_batch.sh` (new): the device contract in one admitted batch - vault, build+install,
  30-min soak, gate, the three defect frames on the tablet in disposable lanes, vault re-check.
- No new dev switch ships: the temporary probe arms (`--shadowoff` on the noon rig, the
  screen-space picker, the sky-term locks, `--sunoff`) were removed after attribution; the
  shipped-tree diff above is the whole change.

## Acceptance, line by line

- [x] **Matched frames: harbour noon (ground and contact layer), lake dusk (sky), gull
      close-up** - `docs/evidence/m14e/before|after/` with `.args` sidecars. The before set was
      re-captured from the stashed pre-fix tree at the FINAL rig (shotdelay 13) after the first
      captures were caught mid camera-settle; the dusk pair now has identical HUD banners (4,487
      bright banner px both sides) and the diff bbox is the world, not the camera.
- [x] **No grey plate visible on open ground at noon; contact reads as soft darkening only** -
      plate region (160..250, 545..575) luminance 153.4 -> 227.8 (open sand); the contact layer
      itself measured soft before and after (`--nocontact` delta 0.2 grey).
- [x] **No vertical streak in the dusk sky; the moon reads as a disc** - column excess +12.6 ->
      +4.3 grey (moving-average sky metric, rows 10-60, x=768); streak pixel now darker than the
      sky next to it (131 vs 153). `moon-disc.png` (23:00, `--lookmoon`): round disc,
      no column; night lake frame `night-lake.png`.
- [x] **The gull reads as a bird at gameplay distance and does not clip the ground** -
      `gull-rest.png` (13 s after the rig pose: head, body, folded wings, primaries,
      tail; perched at the ground line, bright-body rows 503..557 sit on the sand with no
      sub-ground pixels). `after/gull-harbour.png` at 7 s already shows the bird folded and
      perched at the player's left (the walk-in settles before the cap), against the before
      frame's gliding board-bird at the same pose - `board-gull-harbour.png`. The flight
      pose itself: `gull-flight.png` (`--runwalk` holds the stillness timer at zero; spread
      wings and beat are the M14d build transforms). Clamp proven: rest y =
      `Island.height + 0.22` at the harbour sand, every part above it.
- [x] **`validate.sh` and `verify_adhoc.sh` exit 0; both soak halves median >= 58** -
      `VALIDATE OK` after the last edit; `tools_selftest.py` 47/47 PASS. Soak:
      `soak/soak-report.txt` - half 1 median 60 fps (447 samples, 0.0% under 55) and half 2
      median 60.0 fps (444 samples, 0.7% under 55), prims median 161,362 / 122,878, VRAM peak
      201.2 MB. Gate:
      `gate-final.log` - **187 PASS, 0 FAIL, 0 WARN, exit 0** on the tablet over USB
      (`TABLET_SERIAL`), 2026-11-30 14:55-15:17, run standalone against the installed build.
- [x] **Player save md5 unchanged** - `save_player.json` md5
      `487b6576e92235153253d29f4b56177d` vaulted pre-gate (device md5 matched) and re-checked 25 s
      after the restore by the gate: intact, with `.bak` and both soak lanes matching too
      (`gate-final.log`, "still intact 25 s after the restore"). `dev_args.txt` cleared at gate end,
      so the owner's next launch is the player's own game.

## Scope kept

No geometry, landmark, water or content change. No post effect, no `WorldEnvironment`. No new
shadow casters; the only shadow removed is the gull's own (a 40 cm prop, joining the secondary
canopy blobs M8 already excluded). The contact layer, its 1,692 discs and `CONTACT discs=` line
are untouched. No save or gameplay change; every probe ran on disposable lanes (`m14elane`); the
player lane was never opened by a test run. No new switches, no work on accepted milestones. The
`atan` seam in the milky-way/aurora noise stays the recorded separate item (its own detector
reports no narrow seam in any shipped frame).

## How to re-check

```
./scripts/validate.sh                                   # VALIDATE OK
python3 scripts/tools_selftest.py                       # 47/47 PASS
# the three matched pairs, same rigs as the .args sidecars:
SNAPSHOT=1 WAIT=42 DRIFT_SAVE=x EXTRA="--skip-title --shot --shotdelay 13 --fresh --lane x --hour 12.0 --at 104,98 --face 118,105" ./scripts/run_desktop.sh
SNAPSHOT=1 WAIT=42 DRIFT_SAVE=x EXTRA="--skip-title --shot --shotdelay 13 --fresh --lane x --hour 19.3 --at 12,110 --face -2,96" ./scripts/run_desktop.sh
# device contract in one admitted batch (~75 min, tablet idle):
~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14e_batch.sh
```