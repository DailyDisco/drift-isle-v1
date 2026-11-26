# M3 acceptance: Spanish and locale switching

Status: **PASSED on device 2026-11-26.** Owner released the tablet for M3 ("use the
tablet for m3") after the morning hand-play drift made the device unavailable. The gate
ran 15:44-16:39 CST on TABLET_SERIAL (battery 42% -> 41%) with disposable lanes
(`m3es1`, `m3enctl`, `m3enctl2`); the live player save was not modified by any capture
(see "Device run" below). Two real ES text-fit defects were found by the device pass,
fixed, and re-proven; the final APK build (post-fix) carries every captured frame.

## Acceptance items (roadmap M3)

| Item | State | Evidence |
|---|---|---|
| Every string row has ES | done | `game/content/i18n/strings.csv` 525 rows, `keys,en,es`, zero blank ES; placeholder parity asserted per row by `validate_content.gd` |
| EN column untouched | done | merge asserted byte-identical EN against M2 rows (`EN drift rows (aligned): NONE`); M2 string guard passes in `validate.log` |
| validate.sh passes with both columns | done | `validate.log` (final build; `VALIDATE OK`) |
| Save integrity suite still green | done | `test-save.log` (`SAVE TEST OK (15 cases...)`) re-run after the two UI fixes |
| Tools self-test | done | `scripts/tools_selftest.py` 23/23 PASS; no file under `scripts/` changed after that run |
| Font covers Spanish glyphs | done | `font-proof.log`: `FONT face=Open Sans SemiBold size=16`, `FONT missing=[] all_covered=true` for `á é í ó ú ü ñ ¿ ¡ Á É Í Ó Ú Ü Ñ` |
| ES renders in every panel on the tablet | done | `frames/` JPEGs (final build): settings, atlas, journal, dialogue (talk), toast at 1.3; toast at 1.0; journal at 1280x720. All read Spanish verbatim (vision-verified), HUD `AJUSTES/DIARIO/ATLAS/HABLAR`, footer `Drift Isle - 0 de 21 hallados. Faro, puerto y el pico que los vigila a los dos.` |
| No clipped or overflowing text at 1.3 | done | pixel edge scan (non-background pixels within 10 px of any frame edge) on all 13 ES frames at 2944x1840 and 1280x720: all clean; the only residual edge ink is the atlas panel's dark side rails (frame, not text), vision-confirmed glyph-complete at both resolutions. EN control frame on the final build: also edge-clean (`en-final.log`) |
| Language survives relaunch (device) | done | `dev-final-relaunch.log`, final build, lane `m3es1`: `SAVE lane=m3es1`, `SETTINGS loaded text=1.30 joy=1.00 right_hand=false motion=false fps=60 language=es`, `I18N es rows=525 language=es active=es` |
| Settings row `language: system/en/es`, live refresh | done | on-device tap printed `SETTINGS set language ... language=es` and repainted every open surface without restart (ATLAS footer switched to Spanish in-frame) |
| Device frames 1.0 + 1.3, 1280x720 + 2944x1840 | done | 13 frames captured; 7 kept as evidence JPEGs; `--textscale` self-verifies (`DEBUG textscale=1.30 setting=1.30`) |
| `docs/LOCALIZATION.md` | done | key scheme, add-a-language procedure, non-translated list, font facts |
| Owner review list | handed over | below (not a blocker) |

## Defects found by the device pass (fixed, re-proven)

1. **HUD thumb-cluster clipped at the right edge in ES.** The four circle buttons carried
   localized text labels; `AJUSTES` widened the cluster past its bottom-right anchor
   (`Vector2(-500,-190)`, ui_layer.gd) at the 2.300 device scale and the pill was cut
   mid-glyph. EN never reproduced it (shorter word). Fix: the cluster circles keep their
   104x104 icon-only form and expose the localized word through button `meta` for
   accessibility; the standalone talk pill keeps its visible text (anchored alone, it
   cannot push anything). Verified: `UPOINT jump=2755,1522` restored, dark pixels in the
   rightmost 60 columns dropped to 0.
2. **Move-hint banner overflowed the right edge at text 1.3.** The banner PanelContainer
   is bottom-left anchored and auto-sizes to its label; the ES sentence
   (`Arrastra el lado IZQUIERDO para caminar. Arrastra el DERECHO para mirar alrededor.`)
   exceeds the 1280 design width once scaled, and ran off-screen (`...para mirar alrededo`).
   Fix (`_fit_hint()` in ui_layer.gd): above a 1232 px safe width the label wraps on
   words, and the panel grows upward from a fixed bottom margin; below it nothing changes,
   so the common look is untouched. EN fits at every shipped scale, so the wrap never
   triggers for English. Verified on the final build across all 13 ES frames + EN control.

Both classes are exactly what the roadmap M3 device check exists to catch: static review
and headless boots passed for weeks.

## Device run (2026-11-26, owner-released for M3)

- Precheck 15:44: focus = launcher, last user input ~61 min old, no probe running, battery 42%.
- Every launch used `--lane` (never touched `files/dev_args.txt`-free boots); saves written:
  `save_m3es1.json`, `save_m3enctl*.json` only (disposable lanes).
- Live save: md5 `b8383871084d9ac97aeb4b9b58fab26f` identical before and after the gate;
  file mtime 14:43 predates the gate start (15:44); `save_player.json.bak` matches; the
  player `settings` block contains no `language` key (per-save settings keep the
  experiment in the lane file). The morning drift 106094e2 -> 12fa857f -> ebdff7b6 -> b8383871
  all predates this run (the 14:57 availability probe already read b8383871) and is the
  documented Android foreground-autosave behavior, not a gate write.
- 1280x720 leg used temporary `wm size 1280x720` / `wm density 240`, restored and
  re-verified (`Physical size: 1840x2944 / Physical density: 340`).
- Cleanup: game force-stopped, `files/dev_args.txt` emptied, display restored.

## Log and frame inventory (this directory)

- `validate.log`, `test-save.log` — final-build validate + save suite.
- `es-boot.log`, `font-proof.log` — headless ES boot and glyph coverage.
- `dev-final-relaunch.log` — persistence proof on the final build.
- `en-final.log` — EN regression control on the final build (`active=en`).
- `es-atlas-13.log`, `es-journal-13.log` — panel boots with `active=es` + `SHOTSAVED err=0`.
- `frames/*.jpg` — the seven representative device frames (5 surfaces at 1.3, toast at
  1.0, journal at 1280x720).

## Owner review list ([REVIEW])

Wordplay, idiom, dialect and name-translation judgement calls. EN is authoritative; the ES
cell is a draft. Each row can be replaced with one CSV edit; nothing else moves.

| Key | Why flagged | EN | ES draft |
|---|---|---|---|
| `disc.hollow_hanger.name` | Scots `frae` in a place name | View frae the Hanger | Mirada desde la Ladera |
| `disc.hollow_otter.name` | Scots `raak` (stream) in a place name | The Otter Raak | La Deslizada de la Nutria |
| `disc.moor_peakestane.name` | Scots `stane`; ES draft translates it | Peat Stane Top | Alto de la Turba |
| `disc.stamina_5.name` | pun `Second Wind`, item name | Second Wind, Bottled | Segundo Aire, Embotellado |
| `disc.rabbit_ash.text` | punchline: `which for a rabbit is a hug` | Grey as the path. Let you get all the way to one hop away, which for a rabbit is a hug. | Gris como el sendero. Te deja llegar hasta un saltito de distancia, que para una coneja equivale a un abrazo. |
| `res.res_nettle.step.cloak_found.ask.1` | comic understatement `the usual first result` | Well. It fits, and it has not turned you into a kite, which is the usual first result. | Vaya. Te queda, y no te ha convertido en un cometa, que es el resultado habitual de la primera vez. |
| `res.res_tamsin.step.dockside.reply.2` | `the usual` + peg-leg census joke | There is the usual: herons, starlings, one of them with a peg leg. Do not start a census. | Está lo de siempre: garzas, estorninos, uno con pata de palo. No empieces un censo. |
| `res.res_maren.line.3` | idiom: the light `keeps honest` | If you find your way up the cliff, look back before dark. The light is the only clock out here that keeps honest time. | Si subes al acantilado, mira hacia atrás antes de que anochezca. Esa luz es el único reloj de por aquí que da la hora honesta. |
| `res.res_pell.step.the_keepers_eel.ask.2` | dialect coinage `keepered` in EN | If there is one still keepered in it, tied with bass rope and marked with a slate, then the schedule holds, and the pot is welcome to it. | Si todavía hay una guardada como manda, atada con cuerda de rafia y marcada con una pizarra, entonces el horario se sostiene, y la olla la acepta gustosa. |
| `res.res_moira.step.wherry.reply.1` | personification: a boat `keeps its old parts` | Do not hurry it. A wherry keeps its old parts where its new parts cannot find them. | No lo apures. Un wherry guarda sus piezas viejas donde sus piezas nuevas no las encuentran. |
| `res.res_ned.role` | witty antithesis `the lamp, its glass, and the argument between them` | keeps the observatory's lamp, its glass, and the argument between them. | cuida la lámpara del observatorio, su vidrio, y la discusión entre ellas. |
| `res.res_elspeth.role` | dry joke: the new chart `is mostly blank` | keeps the old chart table, and the new chart, which is mostly blank. | cuida la vieja mesa de cartas, y la carta nueva, que está casi en blanco. |
| `region.moor.name` | ES draft partially translates a place name (Páramo de Greydown) | Greydown Moor | Páramo de Greydown |
| `region.hollow.name` | ES draft translates a place name (Hondonada del Rascón) | Wren Hollow | Hondonada del Rascón |
| `region.lake.name` | ES draft translates a place name (Lago de la Linterna) | Lantern Lake | Lago de la Linterna |
| `region.peak.name` | ES draft translates a place name (Viejo Pico) | Old Peak | Viejo Pico |
| `atlas.title` | title with embedded island name; ES keeps `Drift Isle` | Atlas of Drift Isle | Atlas de Drift Isle |

Open owner question (same shape as every row above, but policy-level): should place,
region and item names stay English in ES the way `Drift Isle` does? The draft translates
them; the EN column and the key spine make either answer a pure data change.

## Translation audit (required by the goal constraint)

Against `c8b20e4` (M2 committed catalog), programmatically, not by sampling:

- EN column byte-identical on all 521 shared rows — `EN drift (rewritten English): NONE`.
  M3 added exactly four keys: `settings.language`, `settings.opt.lang_en`,
  `settings.opt.lang_es`, `settings.opt.lang_system`. English was not rewritten.
- Header is exactly `keys,en,es`; 525 rows; blank ES: **NONE**; placeholder-set
  mismatch per row: **NONE**; raw key tokens leaked into ES cells: **NONE**.
- ES identical to EN on 6 rows, all deliberate: `region.isle.name` (product title),
  `ui.hud.atlas` (`ATLAS` is the Spanish word too), `atlas.inspect` (pure `%s  -  %s`
  format, no words), `settings.opt.normal` (`NORMAL` identical), and the two language
  choices `ENGLISH`/`ESPAÑOL` — named in both locales on purpose so the row that
  changes language is always findable.

## Method notes (for the next device pass)

- Toast frames use the engine-side `--shot --shotdelay <s>` capture (pulls
  `files/shot.png` via run-as); `screencap` races the 2.2 s toast fade.
- The settings panel now has six rows; `verify_adhoc.sh` still taps only its five
  original named rows and passes; `SPOT lang_en=`, `SPOT lang_es=`, `SPOT lang_system=`
  are reported for locale taps. Tap coordinates move with text scale; re-read `SPOT`
  after every scale change, and verify state after every tap.
- Toasts in the previous locale are retired (faded) on locale switch instead of being
  re-localized mid-life.
- `--textscale <f>` (world.gd) is a capture-only instrument that prints
  `DEBUG textscale=%.2f setting=%.2f` (applied AND stored, self-verifying). Shipped UI
  tops at 1.18; 1.3 exceeds it deliberately, so the hint wrap and cluster fixes above
  also buy margin over the shipped range.
- Headless runs on the Mac need `--font-support=disabled` (what validate.sh uses); never
  two headless boots against the same user-dir; kill orphaned godot processes first.
- Edge-ink scan (10 px band, sum-RGB < 270 = ink) reproduces the visual check
  mechanically; run it on every future locale frame set before reading frames by eye.

## Device-availability log (morning, before the owner release)

- 10:06 game hand-launched 09:04 in foreground; live save advanced (106094e2...).
- 11:10 save drifted again (12fa857f...); owner confirm (10 min) unanswered.
- 11:14 save drifted again (ebdff7b6...); second owner confirm (10 min) unanswered.
- 14:57 backgrounded, save stable, now b8383871...; still no release, run held.
- 15:44 owner release received; precheck showed launcher focus, last input ~61 min old;
  gate proceeded above.