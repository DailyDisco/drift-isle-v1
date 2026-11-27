# M5 acceptance: touch verification and remaining input gaps

Date: 2026-11-26 (gate device clock 21:29-21:39, injection runs 21:40-21:44, America/Chicago).
Tablet: Lenovo TB373FU `TABLET_SERIAL`, battery 46% -> 42% across the session. Local model route only;
no push, no spending, no publishing.

## Acceptance line by line

### 1. Held stick plus second-finger Talk opens dialogue on desktop and tablet - PASS

The Phase-3 gap (POLISH-REPORT row-1 close: "The TALK tap itself needs an NPC in range, which
the injector cannot stage") is closed twice: deterministically in-engine (`--twotalk`, the
`--feeltest` pattern, staged with `--npc 0`), and with REAL OS injection (touch2.java through
InputManager) once staging existed. Both verdicts are the conversation itself - opened, then a
line advanced past the 300 ms double-arrival guard - never just an input event.

Desktop (headless, same binary as the tablet's source, `--lane m5tt4`):
`docs/evidence/m5/desktop-twotalk.log`

    AB twotalk=1 stage=npc0 pointers=0=stick 1=talk verdict=dialogue_state
    TOUCHLOG walk ui_move=0.78
    TALK press dlg=false target=res_maren
    NPC open res_maren lines=5 step=res_maren/harbor_light ready=1
    TALK press dlg=true target=res_maren
    NPC line res_maren 2/5
    TWOTALK done pass=1 pointers=2 walk=0.78 lines=5 (stick on 0, TALK taps on 1)

Tablet, real two-pointer MotionEvent injection (`LANE=m5talk ./scripts/touch2_p3_run.sh talk
"--npc 0"`, target aimed at the engine's own live `TALKPOINT 1668,1200` line):
`docs/evidence/m5/touch2/engine-talk-npc0.log` (pre-inject capture: `engine-talk-pre.log`)

    TOUCHLOG press idx=0 x=150 y=630 joy=0 cam=-1      (finger A owns the stick)
    TOUCHLOG press idx=1 x=65  y=51  joy=0 cam=1       (finger B presses the TALK pill)
    TOUCHLOG walk ui_move=0.78                         (stick held: scripted walk)
    TALK press dlg=false target=res_maren -> NPC open res_maren lines=5
    rounds 2+3: NPC line res_maren 2/5, then 3/5       (conversation advances under the held stick)
    RUN VERDICT: TWO-FINGER TALK WORKS - conversation opened and advanced under a held stick
    RUN save md5 b8383871084d9ac97aeb4b9b58fab26f unchanged

In the device gate (new check [13b], `--twotalk --fresh --lane twtt` on the installed build):
`docs/evidence/m5/verify_adhoc-2026-11-26.log` - all 6 [13b] lines PASS, including
`TWOTALK open=1 target=res_maren` and `TWOTALK advance=1 line=2/5` with `ui_move=0.78`.

### 2. Walk/look and second-finger jump still work; touch targets >= 48 dp - PASS

- Walk + camera drag simultaneously (finger A held at ui_move 0.78, finger B dragging the
  camera half): `docs/evidence/m5/touch2/engine-walk-look.log` - `TOUCHLOG camdrag` 4 rows,
  yaw 4.2383 -> 4.0714, `RUN VERDICT: INPUT WORKS at open`, save md5 unchanged. The owner's
  original "can't look while walking" complaint stays fixed on the shipped defaults
  (`AB hudpass=1 controls=9` is in the same log; no new blocked area reproduced on the
  shipped HUD - the two-finger runs above land presses and drags through the live cluster).
- Second-finger jump under a held walk finger: `docs/evidence/m5/touch2/engine-jump-tap.log`
  - `TOUCHLOG tap jump` 3/3 rounds with `TOUCHLOG walk ui_move=0.78`, save md5 unchanged.
  (The runner's final VERDICT line for tap-style runs reads the drag-oriented branch and
  prints "no yaw change" - that is the harness's legacy verdict text, not a game defect; the
  tap lines above are the same measure POLISH-REPORT row 1 cites.)
- 48 dp floor: gate [13b] asserts it on the one contextual button, the TALK/NEXT pill -
  `TALK pill clears 48 dp (308x239 px = 144.9 x 112.5 dp)` at panel 340 dpi (2.125 px/dp).
  The thumb cluster and panels were measured in the polish hud pass
  (`docs/evidence/polish/hud/notes.md`, STATUS "48 dp" entry); nothing in M5 resized them.
- Touch tuning and gamepad support untouched: the shipped routing (hudpass shim, mouse guard,
  deadzone 0.12/rescale, 0.75 run threshold, 0.10 s coyote, gamepad InputMap) is byte-identical;
  `--twotalk` is additive dev mode. No remapping, no input-stack change.

### 3. Device gate exits 0; perf floor - PASS

`docs/evidence/m5/verify_adhoc-2026-11-26.log`: full gate stdout, 94 PASS lines, 0 FAIL lines,
`GATE EXIT=0`. Gate-generated frames archived under `docs/evidence/m5/gate-frames/`; the seven
tracked `docs/tablet-*.jpg` paths were returned to their pre-gate bytes (`git checkout`, tree
verified). Check [17] (no script errors in any captured device log) covers the `--twotalk`
launch too. Battery recorded 46% -> 42%.

The 15-minute perf floor clause is NOT triggered: no shipped input code changed (see item 2),
so there is no input-path cost to price. The gate's own fps sample (`PASS fps=60`) and check
[12] day-frame check ran as part of the exit-0 run.

## Save safety (roadmap 2.1)

- Pre-flight: app stopped, no other probe running, battery 46%; all six `save*` files rescued
  to `build/save-vault/m5-20261126-212817/` with device/local md5 match per file and JSON
  parse checks (6/6 VERIFIED; index in that dir).
- Live player save `save_player.json` md5 `b8383871084d9ac97aeb4b9b58fab26f` unchanged at every
  checkpoint: pre-gate, gate restore list, each injection run (`RUN save md5 ... unchanged`),
  and post-milestone re-read after the gate.
- Probe lanes disposable and proven in-log: `m5tt1..m5tt4` (desktop), `twtt` (gate [13b]),
  `m5talk`/`m5jump`/`m5look` (injection), each with `SAVE lane=` proof.

## What was built (all additive; verdicts from the engine, never the injector)

- `game/scenes/world.gd`: `--twotalk` - deterministic two-pointer Talk (staged beside resident 0;
  stick DOWN+drag on pointer 0 to the scripted ui_move 0.78; press+release over the live TALK
  Button on pointer 1, twice; verdict `TWOTALK done pass=1` only from dialogue state). Space
  handling is measured, not guessed: Controls receive `ev.position / _ui_scale` (verified
  headless and against the tablet's `TOUCHLOG press x=150` for panel-px 345).
- `game/scripts/ui_layer.gd`: `stick_rest()`/`stick_rest_ev()` (one definition of the joystick
  rest point, shared with the draw); `TALKPOINT` line gained `size=WxH` in panel px for the
  48 dp assertion.
- `scripts/verify_adhoc.sh`: new check [13b] (two-pointer Talk + 48 dp pill), the "existing
  verification flow" the roadmap asks the case to join.
- `scripts/touch2_p3_run.sh`: new `talk` target - resolves the press point from the engine's own
  `TALKPOINT` line, taps with DRAG=0 while ASHIFT=140 pushes finger A into the scripted walk,
  and its verdict requires the conversation to open AND advance. EXTRA also falls back to env.
- `game/tools/validate_content.gd`: `TWOTALK ` added to STRUCTURAL_PREFIX (dev log line, same
  family as `FT `/`FEELTEST `).

`./scripts/validate.sh` exit 0; `python3 scripts/tools_selftest.py` 23/23 PASS; `bash -n` clean
on both edited scripts.

## Not done / honesty

- The gate was re-run end-to-end once, not repeatedly, so no repeated-run range is reported for
  its fps sample (the 2.2 amendment ranges live in the polish evidence; M14 owns the soak).
- Physical Bluetooth controller walkthrough is M6 (out of scope here, by the roadmap's own split).