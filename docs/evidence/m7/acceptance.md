# M7 acceptance — UI shell: title, pause, credits, haptics

Date: 2026-11-27 (America/Chicago). Branch `release/1.0`. Device: Lenovo TB373FU
(`TABLET_SERIAL`), Android 16. Battery 50 % at final-gate start. All desktop runs use
disposable lanes under `build/m7-user`; the player's own lanes were untouched.
Full save backup (every existing `save*`/`.bak`, md5-compared before and after,
9 files): `build/save-vault/` (`pre-gate-*` + `m7pre-20261127-001004/`).

## Desktop (Godot 4.7.2, `/opt/homebrew/bin/godot`), logs in gitignored `build/`

| Check | Result | Proof line |
| --- | --- | --- |
| `./scripts/validate.sh` (content + boot through title) | PASS | `VALIDATE OK`, `build/v-m7h.log` |
| `python3 scripts/tools_selftest.py` after script edits | PASS 23/23 | `build/tools-m7.log` |
| Title keyboard walk | PASS | `TITLETEST kbd_credits=1 kbd_close=1` (`build/m7-final.log`) |
| Title touch taps (engine-reported points) | PASS | `touch_credits=1 touch_close=1` |
| Title pad D-pad + A/B | PASS | `pad_settings=1 confirm=1 decline=1 done` |
| Locale round-trip on title (touch) | PASS | `touch_locale_es=1 locale=es`, `touch_locale_en=1` |
| `--fresh` hides Continue | PASS | `TITLE fresh=1`, `boot focus=new` |
| New-over-save asks first | PASS | `TITLETEST confirm=1` |
| Decline writes nothing (md5 around whole noloc run) | PASS | `9764d06e…` equal before/after (`build/m7-noloc.log`) |
| ES sheet repaints fully (headers + closes) | PASS | device frame `tablet-title-es.jpg` + desktop `--tt-essave` shot: `AJUSTES`/`CERRAR` |
| Pause saves on open | PASS | `PAUSE open=1 saved=1` |
| World clock frozen across pause (4 s real gap) | PASS | `hour=9.30` on open and on quit (`build/m7-pq2.log`) |
| Quit-to-title → Continue resumes same position | PASS | `PAUSE quit … player=X` → `WORLD READY loaded=true player=X` |
| In-world pad opens pause, walks, journal, closes | PASS | `PAUSETEST … =1`, `PADTEST done` (`build/m7-padtest.log`) |
| Haptics on discover / talk / pause (20–40 ms) | PASS | `VIBRATE ms=30 reason=discover`, `ms=25 reason=talk`, `ms=25 reason=pause` |
| Haptics setting OFF suppresses | PASS | 0 `VIBRATE` lines with `settings.haptics=false` |
| Desktop frames | captured | `m7_title/m7_credits/m7_title_es/m7_confirm/shot.png` (app_userdata) |

Product fixes found by the walk (not harness-only): Godot's built-in
`ui_accept`/`ui_cancel` contain no gamepad buttons, so `title.gd` now maps pad
A→press focused button and pad B→safe-exit chain (a real controller was dead on
the title before this); `InputEventScreenTouch` has no `global_position` in 4.7;
`_repaint()` now sweeps every `i18n`-meta Control in the confirm/credits/settings
sheets, so no static English label (CLOSE, SETTINGS header) survives a language
switch; panel point reports wait for the panel to settle before publishing
coordinates.

## Device — final gate `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` (EXIT=0)

Log: `build/gate-m7e.log` (this repo's gitignored build dir; the PASS/FAIL table
below is copied verbatim from it). 123 PASS, 0 FAIL, battery 50 %→~45 %.
Earlier attempts this milestone and their root causes: run 1 `[2]` desktop-side
wall-clock overshoot, run 2 cold-launch booting into the title stole the world
probes (fixed: the harness seeds `--skip-title` for world-bound probes), run 3
adb taps fired at base-space coordinates (fixed: TPOINT/SETPOINT now print
physical pixels, `scale=2.300`).

```
PASS [19] normal boot lands on the title
PASS [19] world stayed behind the title
PASS [19] title reported its button spots (TPOINT continue=1472,759 new=1472,915 settings=1472,1071 credits=1472,1228 quit=1472,1384 scale=2.300)
PASS [20] seed save written on lane m7gate
PASS [20] New over an existing save asked first and BACK declined it
PASS [20] keyboard and pad navigate the title (every assert 1)
PASS [20] declining New left the save byte-identical (md5 0507c93a...)
PASS [21] credits point inside the screen (1472,1228 of 2944 x 1840)
PASS [21] a real tap opened the credits and tapped its reported close
PASS [22] pause saves the moment it opens
PASS [22] the world clock froze across the whole pause (hour 8.30 both sides)
PASS [22] quit-to-title reached the title
PASS [22] CONTINUE resumed the exact quit position (-115.1083,10.69639,-66.77526)
PASS [23] pause haptics inside the band
PASS [23] haptics fire on discovery and talk, not only pause
PASS [24] real taps drove the settings sheet and both locales round-tripped
PASS [24] the haptics row persisted through the atomic title write
PASS [24] in-engine frame archived: docs/evidence/m7/tablet-m7_title.jpg
PASS [24] in-engine frame archived: docs/evidence/m7/tablet-m7_credits.jpg
PASS [24] in-engine frame archived: docs/evidence/m7/tablet-m7_confirm.jpg
```

Frames (self-taken, tracked here): `tablet-title.jpg` (EN title, Continue
visible), `tablet-title-es.jpg` (Spanish settings sheet: `AJUSTES`,
`Tamaño de letra`, `ESPAÑOL` selected, `CERRAR` — the repaint proof),
`tablet-m7_title/credits/confirm.jpg` (in-engine captures), `tablet-pause.jpg`
(`PAUSED` panel over the island: Resume/Journal/Atlas/Settings/Quit-to-title).

## Save safety

Gate run 2's `pm clear` wiped the profile; all 9 vault files were restored and
md5-verified before run 3. At close, every `save*` file on the device was
md5-compared against `build/save-vault/pre-gate-*`: 8 files checked, 0 mismatches
(the 9th is the swept `m7gate` test lane). Live save `save_player.json` matches
its vault byte-for-byte. No save contents are committed here.

## Milestone verdict

M7 acceptance items are each backed by a PASS above: title/pause/credits/confirm
frames archived, New-over-save asks first and the decline path leaves the save
byte-identical on both desktop and device, pause saves immediately, keyboard,
touch and pad all navigate, locale and haptics settings apply and persist,
haptics fire on pause/discovery/talk within the 20–40 ms band and respect the
OFF setting, and the full device gate exits 0.