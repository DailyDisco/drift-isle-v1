# M3 acceptance: Spanish and locale switching

Status: **code complete; device checks pending.** The tablet was not usable under the
standing save-safety rule: at 10:06 the game was running in the foreground with no dev
args (launched 09:04), the player position and fog had advanced relative to the M2 vault,
and the live save md5 continued to change between sample windows (106094e2... at 10:06,
12fa857f... at 11:10, stable within each 12 s window). That is hand-play state drift; per
ROADMAP 2.1 and the goal constraint ("do not use the tablet if played by hand"), no
device writes were made. The owner confirm sent during the run was not answered.
No milestone state advanced on partial evidence.

## Acceptance items (roadmap M3)

| Item | State | Evidence |
|---|---|---|
| Every string row has ES | done | `game/content/i18n/strings.csv` 525 rows, `keys,en,es`, zero blank ES; placeholder parity asserted per row by `validate_content.gd` |
| EN column untouched | done | merge asserted byte-identical EN against M2 rows (`EN drift rows (aligned): NONE`); M2 string guard passes in `validate.log` |
| validate.sh passes with both columns | done | `validate.log` (`VALIDATE OK`, 125 entries, 10 residents, 0 errors) |
| Save integrity suite still green | done | `test-save.log` (`SAVE TEST OK (15 cases...)`) after the M3 changes |
| Tools self-test | done | `python3 scripts/tools_selftest.py` -> 23/23 PASS (run after the M3 scripts edits; script files themselves unchanged by M3) |
| Font covers Spanish glyphs | done (headless) | `font-proof.log`: `FONT face=Open Sans SemiBold size=16`, `FONT missing=[] all_covered=true` for `á é í ó ú ü ñ ¿ ¡ Á É Í Ó Ú Ü Ñ` |
| ES actually renders | done (headless) | `es-boot.log`: save with `language=es` boots `I18N es rows=525 language=es active=es`; ATLAS footer printed in Spanish (`0 de 21 hallados...`); fresh lane boots `language=system active=en` |
| Language persists across relaunch | headless yes, device pending | same `es-boot.log`: `SETTINGS loaded ... language=es` on a second boot of the same lane. Device `SETTINGS language=es` after relaunch: pending tablet |
| Settings row `language: system/en/es`, live refresh | code done | `save_service.gd` additive `settings.language`, `apply_engine_settings()` -> `Strings.apply_language()`; `EventBus.locale_changed` repaints HUD/journal/atlas/settings/legend; visible choices ENGLISH/ESPAÑOL/SISTEMA render in both locales |
| Device frames ES at 1.0 and 1.3, 1280x720 + 2944x1840, no clipping | **pending (tablet)** | procedure below; `--textscale <f>` dev arg added (prints `TEXTSCALE applied ...` for self-verification) |
| `docs/LOCALIZATION.md` | done | key scheme, add-a-language procedure, non-translated list, font facts |
| Owner review list | handed over | below |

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

## Device procedure for the next session (unchanged ROADMAP 2.1 discipline)

1. `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` must first get past its own save rules:
   copy the CURRENT live save into a fresh timestamped `build/save-vault/m3-pregate-<ts>/`,
   verify md5 before/after at every step, never delete the copy.
2. English regression: `-- --fresh --lane m3gate-en`, capture
   `docs/evidence/m3/gate-frames/tablet-english.png`.
3. Switch to Spanish via the settings row (tap `SPOT lang_es=` coordinate), confirm
   `SETTINGS set language`, relaunch same lane, require `SETTINGS loaded ... language=es`.
4. ES frames at text 1.0: journal, atlas, settings, dialogue, toast.
5. Same lane `-- --textscale 1.3`: same five surfaces; then 1280x720 capture (scale 0.435).
6. `-- --fresh --lane m3gate-en` frame proves defaults; final md5 check + restore the
   live save exactly, then `adb shell input keyevent 122` and re-check md5 after 25 s.
7. Update this file, set STATUS `Current milestone` to M4, one commit.

## Notes for the implementer of step 3-5

- The settings panel now has six rows; the gate script `verify_adhoc.sh` still taps only
  its five original named rows and passes; `SPOT lang_en=`, `SPOT lang_es=`,
  `SPOT lang_system=` are reported for M3's own taps.
- Toasts in the previous locale are retired (faded out) on locale switch instead of being
  re-localized mid-life; the device pass takes its toast screenshot after the switch.
- `--textscale <f>` dev arg (world.gd): calls `set_setting("text", f)` + `apply_settings()`
  and prints `DEBUG textscale=%.2f setting=%.2f` (applied AND stored — self-verifying).
  Shipped UI tops at 1.18; 1.3 is a capture-only instrument, same class of harness arg
  as `--at`/`--demo`, so it is deliberately not a `prim_ab.sh` arm.
- Headless runs on the Mac need `--font-support=disabled` to avoid the macOS font path;
  that flag is what validate.sh uses. Never run two headless boots against the same
  user-dir; orphaned instances from timed-out shells must be killed first.

## Translation audit (run 14:57, required by the goal constraint)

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

## Device-availability log (why the device item stayed open)

- 10:06 game hand-launched 09:04 in foreground; live save advanced (106094e2...).
- 11:10 save drifted again (12fa857f...); owner confirm (10 min) unanswered.
- 11:14 save drifted again (ebdff7b6...); second owner confirm (10 min) unanswered.
- 14:57 game backgrounded behind the launcher, no competing probe, save stable 20 s —
  but last real touch ~15 min prior and live save now b8383871...; the M3 gate would
  force-kill the backgrounded session to install its APK. Constraint "do not use the
  tablet if played by hand" + AGENTS one-process rule = no device writes without an
  explicit owner release. Procedure above is ready to run on release.
