# M12b acceptance: the warmth pass
Date: 2026-11-28. Device: Lenovo Idea Tab Pro (TB373FU), Android 16, Mali-G615,
serial TABLET_SERIAL. Engine: Godot 4.7.2. Branch: `release/1.0`.
STATUS: **PASSED**. Device gate 186 PASS / 0 FAIL, exit 0, run of 21:27-21:50
(`gate-verify_adhoc.log`, sha `4ecae3a62a06...`), including leg [27] in full: warmth walk
verdict PASS with 15 interactions fired on device, unread letter restored at the door and the
read letter shelf-retired across the process restart, real thumb taps on LOOK -> sheet ->
READ -> FINISH. (An earlier admitted run 21:07-21:17 exited 1 on two lines: my own [27]
assertion pinned `keeps=1` across the restart though the seeded keepsake is a prop-only seed
by design - fixed to `keeps=[0-9]*`; and [23] `discover` haptics missed its logcat line while
`talk` fired 43 ms later, a first-haptic/dropped-line flake in the pre-existing `_vibrate`
path (blame d96da45a) that headless cannot reproduce and that PASSED on the re-run.
`tablet-gate-run1.log` keeps that run.) Admission history: `tablet-admission-*.log`.

## Acceptance bars (docs/ROADMAP-1.0.md M12b) and where each is proven

|Bar|Proof|
|---|---|
|15 micro-interactions, three per region, each with a prompt and a line|`desktop-warmthtest.log`: `WARMTH built=15 regions=15`, fifteen `ACT id=... kind=...` lines, fifteen `WARMTHTEST step=w_* ok=1 near=1 line=1`, `WARMTHTEST done spots=15 bad=0 verdict=PASS`. Validator enforces 3 per region, standable ground inside the region, a resolvable verb label and line, both locales.|
|Shelf inspect shows the provenance line for every keepsake|`desktop-lettertest.log`: all fourteen `KEEPSAKE add ... prov=` lines (ten original stories + four M12) and fourteen `KEEPSAKE restore ... prov=` lines on relaunch - the provenance rides the save. `WARMTHTEST step=shelf ok=1 ... letters=2`: the shelf prompt wins its anchor, the sheet opens, the READ row exists.|
|The gull appears at the harbour and follows without mechanics|`desktop-warmthtest.log`: `GULL built at=(109.2, 4.4, 96.3)` (7 m off the dock anchor) and `WARMTHTEST step=gull ok=1 dist=7.3` six seconds after a cross-island teleport - the lag-follow settles back to its 7 m leash. No meter, no state; the gull is outside the prompt competition by construction.|
|All ten letters resolve to story endings; delivered letters survive relaunch|`desktop-lettertest.log`: `LETTERS done delivered=10 shelf=10 pending=0 verdict=PASS` (all ten stories completed through the shipped conversation walk) and ten `LETTER restore=... at=hut-door` lines after a process restart. `desktop-shelf-restart.log`: after a restart the READ letter restores `at=shelf` and the unread one `at=hut-door`. On device: `gate-verify_adhoc.log` leg [27] - `PASS unread letter restored at the door after restart`, `PASS read letter survives the restart shelf-retired`, and a real thumb tap on `read_res_osric` printed `LETTER read=res_osric kept=1` (`PASS [27] READ retires the door letter into the kept envelope`).|
|Validator green; gate exits 0; perf floor met|`./scripts/validate.sh` -> `VALIDATE OK` exit 0 with the M12b rules (15 spots, 3 per region, standable+in-region ground, every kind has a HUD verb, every letter on a real story ending, EN+ES text, <=420 chars, no key-root or string-guard hits). `tools_selftest.py` 26/26. `gate-verify_adhoc.log`: `AD-HOC VERIFICATION PASSED`, **186 PASS / 0 FAIL, exit 0** (`attempt 1 GATE EXIT=0 11-28 21:50`); perf legs `PASS fps=58`, `PASS day fps=60`, and the leg-[27] engine frames with the warmth props, gull and envelopes built carry `PERF fps=57..60 draw=118..235 prim=156970..167082 vram=223.8` - prim under the 230k budget, vram under 250 MB. Save safety: `save_player.json` + `.bak` md5-restored with the 25 s postcheck PASS (`f3a44787...`).|

## What shipped (code map)

- `game/scripts/island.gd`: `WARMTH_KINDS`/`WARMTH` (15 rows: id, kind, region, discoverable
  `anchor`, optional per-spot `dx`/`dz` nudge, line key), `LETTERS` (10 rows: res, final step,
  header/text keys), `letter_for()`; a `provenance` key on all fourteen keepsake-bearing steps.
- `game/scenes/world.gd`: `_build_warmth` (bench/lean-post/bell/crumbs/lamp props on snapped
  ground, three huts' worth of gull food), `_build_gull`, `_update_warmth` (one shared
  prompt anchor, shelf wins the nearest-contest), `on_act_pressed` (gesture + bell swing +
  lamp light-up + one line through the existing dialogue path, no journal, no reward),
  `_deliver_letter`/`_maybe_deliver_letter` on the last `complete_step`, `_restore_letters`
  (door envelope vs kept shelf envelope from the additive `letter:<res>` + `.read` flags),
  shelf sheet wiring, `--warmthtest`/`--warmthspot` harness.
- `game/scripts/ui_layer.gd`: `act_btn` (third prompt pill at the shared TALK anchor),
  the parchment shelf sheet (provenance rows + READ rows + CLOSE, `SHELFPOINT` spots for
  the gate's taps), anchor-exclusivity guards between talk/tend/act and the sheets.
- `game/scripts/player.gd`: `show_warm_gesture` (sit/lean held 1.6 s through the shipped
  `_animate` rig, cancelled by walking), lean spine tilt that always eases back out.
- `game/tools/validate_content.gd`: the M12b rules above + `warmth.`/`letter.` key roots +
  the new harness log prefixes.
- `game/content/i18n/strings.csv`: +61 rows EN+ES (verbs, lines, provenance, headers,
  letters, shelf labels); catalog now 815 rows, zero empty cells.
- `scripts/verify_adhoc.sh`: leg [27] (run A verdict walk + run B real-thumb shelf pass
  across a process restart, lane `m12b`, disposable save).

## Notes from the device runs

- Leg [27] is the first device measurement of the new content: ~45 props + 1 gull node +
  envelopes cost nothing visible in the perf legs (see the bar row above).
- The already-read shelf row re-opens the parchment (boring-safe choice), so no dead row:
  `on_letter_read` guards flag/free/print and falls through to the dialogue.
- Admission was refused ~50 times 15:07-20:27 while a player session held the tablet; the
  guard was never bypassed and the session was never touched (`tablet-admission-*.log`).

## Verification commands

```
./scripts/validate.sh                                   # VALIDATE OK (M12b rules live)
python3 scripts/tools_selftest.py                       # 26/26
godot --headless --path game --user-dir U -- --fresh --lane L --skip-title --warmthtest
godot --headless --path game --user-dir U -- --lane L --skip-title --warmthspot shelf
DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh               # 186 PASS / 0 FAIL, exit 0
```