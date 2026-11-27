# M6 acceptance — controller and input polish (release checks)

Date: 2026-11-26 (America/Chicago). Device: Lenovo TB373FU `TABLET_SERIAL`, battery 43% at first probe and 46% at the end of the run block (charging between probes), Android 16. Engine: Godot 4.7.2 (homebrew desktop, bundled Android template). Branch `release/1.0`.

## Scope

Roadmap M6: padtest harness covers movement, camera, abilities, dialogue, journal, atlas and settings; focus caret and prompt glyph changes are captured in screenshots; a physical Bluetooth controller walkthrough is recorded or explicitly deferred to M15. Plus the owner-added camera preferences: look speed and invert Y, additive, defaults byte-identical to the shipped feel.

## Acceptance matrix

| # | Criterion | Result | Evidence |
| --- | --- | --- | --- |
| 1 | Padtest covers movement, camera, abilities (jump/run), dialogue, journal, atlas, settings | PASS desktop + tablet, final build | `tablet/tablet-final-base.log`, `tablet/tablet-final-npc0.log`, `desktop-padtest-npc0.log` — 42 `=1` check tokens per full run, `PADTEST done`, zero `=0`/bail lines |
| 2 | Focus caret visible (screenshot) | PASS | `tablet-settings-caret.png` — bright-green fill + yellow border on Look speed NORMAL; the caret position is proven by `PADTEST cam_row=1 fi=6 hi=NORMAL` printed in the same frame the padtest takes the shot itself |
| 3 | Prompt glyph/footer change visible | PASS | `desktop-journal-glyph-focus.png` (journal pad footer "A select B back D-pad move focus"), `tablet-settings-caret.png` (same footer under the settings CLOSE button) |
| 4 | Dialogue reachable by pad (Y opens, A advances) | PASS with `--npc 0` staging | `tablet/tablet-final-npc0.log`: `dialogue_stage=1 dialogue_open=1 dialogue_adv=1` + `NPC open res_maren lines=5` / `NPC line res_maren 2/5`; base run prints `dialogue=skip` (honest: no NPC in range when not staged) |
| 5 | Look speed + invert Y apply live, persist, reset | PASS | device and desktop: `cam_applied=1 v=1.50`, `inv_applied=1`, `look_sens=1 scaled=1` (stick yaw 1.34 base -> 1.98/2.01 scaled), `look_invert=1 dpitch=2.000`; relaunch proof `desktop-persistence-line.txt`; device proof = gate check [14]: `tap applied set cam_sens`, `tap applied set invert_y`, `all seven probed settings persist across relaunch (cam_sens=1.50 invert_y=true)`, `settings reset to defaults (cam_sens=1.00 invert_y=false)` |
| 6 | Defaults keep shipped feel byte-identical | PASS (by construction) | 1.0 multipliers and invert=false wrap the existing drag arithmetic (IEEE-754 no-op); the SETTINGS line only appends new keys so every pre-M6 grep still matches; padtest rows 0-33 unchanged (`desktop-padtest-base.log`) |
| 7 | Touch and keyboard unaffected | PASS | gate re-ran the full touch suite including [14]'s touch taps (settings rows, right-thumb walk, left-half silence); the diff touches no keyboard path |
| 8 | Physical Bluetooth controller walkthrough | DEFERRED to M15 (not passed) | No controller paired and none on hand during the milestone window; injection proves the OS-facing half only. Recorded in docs/STATUS.md and ROADMAP M6 acceptance as pending M15 work item 4. |
| 9 | Device gate exits 0 | PASS | `verify_adhoc-2026-11-26.log` — `AD-HOC VERIFICATION PASSED`, 103 PASS lines, 0 FAIL, `GATE EXIT=0`. The gate APK predates only the walker serialization fix below (dev-harness code behind `--padtest`, no shipped-behavior delta); the fixed build was re-proven on device immediately after: `tablet/tablet-final-*.log`. |

## Harness notes (what this milestone learned)

- Press-walker drop rate: injected `DPAD_DOWN` presses land ~5 of 6 times on macOS and `DPAD_UP` never registers (measured with a temporary PTKEY probe, removed after). The walker therefore treats the caret as the only authority: one press in flight, injected only after the previous press visibly moved the caret, retry after 3 dead ticks, bail at 60 ticks with the real caret row printed.
- Framerate independence: under a concurrent gate run the desktop padtest hit 8-9 fps and the original fixed-tick walker pressed twice per consumed event and overshot row 6 -> 7 (`cam_row=0 fi=7`). After strict serialization the same sub-10-fps conditions pass 42/42 (`desktop-padtest-npc0.log`, lane `m6hook4`).
- Evidence frames are taken by the padtest itself at the caret-confirmed tick (`PADTEST cam_row=1` then `_take_shot()` in the same frame); timed `--shotdelay` captures raced the walker and missed the panel twice before this change.
- Settings panel tail trim (separation 10->4, CLOSE min 50->44, note font 18->16): with eight rows at LARGE text the footer+note tail ran past the bottom of the 800-logical-high tablet viewport (visible in the first caret frame). Row pitch stays ~52 px, above the 48 dp floor. `desktop-settings-fit-normaltext.png` shows the same panel at default text; the final tablet frame shows the full panel including the rounded bottom border.
- `scripts/padtest_run.sh` logcat filter now also captures `PROMPT |NPC |TALK press|SETTINGS |SHOTSAVED` lines.
- Gate check [14] was expanded to tap all eight rows; `cam_sens`/`invert_y` are appended to the end of the SETTINGS log line so every pre-M6 parser still matches.

## Save safety

Vault `build/save-vault/m6-2026-11-26/` (gitignored): `save_player.json` md5 `b8383871084d9ac97aeb4b9b58fab26f` and `save.json` md5 `5febc100f7c06e16db69b2b8045379ec`, both md5-verified device-vs-local before any device write. Every padtest run printed `SAVE INVARIANT (b8383871...)`; the gate's post-restore 25 s re-check passed (`save_m6t.json.bak` md5 `b88924b8...` intact too). The seven tracked `docs/tablet-*.jpg` gate frames are archived in `gate-frames/` and the tracked paths were returned to pre-gate bytes (clean diff).