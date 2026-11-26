# M2 acceptance evidence — COMPLETE (gate green 2026-11-26 07:57 CST)

Status: all acceptance items verified. `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` exited 0
with 84 PASS / 0 FAIL (`docs/evidence/m2/verify_adhoc.log`, 07:39-07:57 CST, battery 54->59%).

## Acceptance items

| Item | Result | Evidence |
| --- | --- | --- |
| `./scripts/validate.sh` passes with the guard active | PASS (EXIT 0, `VALIDATE OK`, 0 errors) | `docs/evidence/m2/validate.log`, `docs/evidence/m2/validate-content.log` |
| CSV covers 125 discoverables (name+text), 10 residents (name, role where present, note, every greeting line, every step ask/reply, keepsake), 5 region names+blurbs, and UI labels/toasts/hints | PASS: 521 unique keys = 451 content + 70 UI/hint; guard re-derives every required key from the content arrays at each validate | `game/content/i18n/strings.csv`, `docs/evidence/m2/english-parity.txt` |
| Removing a key or reintroducing raw player text fails validation; mutations restored | PASS: 6/6 mutations rejected (missing key, raw prose in ui_layer/world/content, duplicate key, blank en), restored guard EXIT 0 | `docs/evidence/m2/guard-mutations.log` |
| English output unchanged | PASS at string level: 451 content values byte-identical to pre-M2 `island.gd`, 70 UI values verbatim from M0 sources; headless run resolves `ATLAS footer="Greydown Moor  -  0 of 22 found.  Heather upland..."` | `docs/evidence/m2/english-parity.txt`, `docs/evidence/m2/headless-english-probe.log` |
| Day, night and journal frames match M0 | PASS: `magick compare -metric AE -fuzz 2%` vs `docs/evidence/m0/reference/` — day 19,388 px (0.36%), night 6,750 (0.12%), journal 14,500 (0.27%) of 2944x1840; sky-shimmer scale, no text or layout drift | frames below, `docs/evidence/m2/verify_adhoc.log` |
| Device gate exits 0 | PASS: `GATE_EXIT=0`, 84 PASS / 0 FAIL | `docs/evidence/m2/verify_adhoc.log` |

`python3 scripts/tools_selftest.py`: 23/23 PASS (after the verify_adhoc.sh edit).
Ad-hoc verification (temp `hermes-verify-*.py`, removed after the run): 16/16 PASS,
covering guard green, catalog shape, verbatim English samples, `tr()` resolution,
mutation rejection and byte-identical restore. A dev log that printed
`name=region.moor.name` was changed to `tr(nm)` so the M0 line
`REGION here=moor name=Greydown Moor` is preserved.

## Device gate details

- All saves restored and re-checked 25 s later with MD5s identical to the pre-gate vault
  (`save 5febc100…`, `save_m0base fbad447e…`, `save_player 2078bdda…`,
  `save_player.bak 5f32b253…`). The vault
  `build/save-vault/m2-pregate-20261126T071921/` (local MD5 == device MD5, see its
  `MANIFEST`) holds the same bytes including the hand-play player save (day 121).
- New gate check `PASS translation catalog packaged on device (I18N en rows=521)` was
  added after the first M2 gate run exposed a real packaging bug: `strings.csv` is not an
  imported resource, so the old `include_filter=""` shipped an APK where `tr()` returned
  raw keys and boot aborted the player-lane load (`ERROR: I18N: cannot open
  res://content/i18n/strings.csv`, `WORLD READY … loaded=false`). Fix:
  `include_filter="res://content/i18n/strings.csv"` in `game/export_presets.cfg` plus a
  `importer="keep"` sidecar so the CSV stays a raw file; the built APK now carries the raw
  CSV in `assets.sparsepck` with 0 compiled `.translation` files (checked by unzip+grep).
- Frame comparisons (`magick compare -metric AE -fuzz 2%`, 2944x1840):

| Frame | M2 capture | M0 reference | AE | % px |
| --- | --- | --- | --- | --- |
| day | build/tab_day_check.png | `m0/reference/day.png` | 19,388 | 0.36% |
| night | build/tab_night_check.png | `m0/reference/night.png` | 6,750 | 0.12% |
| journal | build/tab_npc_journal.png | `m0/reference/journal.png` | 14,500 | 0.27% |

- Gate-generated tracked JPEGs (moor, moor-journal, hollow, hollow-journal,
  npc-dialogue, npc-journal, settings) archived under `docs/evidence/m2/gate-frames/`;
  the seven `docs/tablet-*.jpg` paths returned to pre-gate bytes (byte-diff against
  `docs/evidence/m2/tablet-jpgs-pregate.md5` is empty).

## Timeline of the device phase

- 07:06-07:16 CST: tablet found in live hand play (save mtime advanced twice during
  observation windows, 25 finds/day 121 vs the M1 backup's 24/day 93). All device work
  held; no device command beyond read-only inspection was issued.
- 07:16-07:18 CST: no save write in a 75 s window, app idle; owner re-sent the M2 goal.
- 07:19 CST: app force-stopped, all four `save*` files vaulted (MD5-verified, above),
  pre-gate MD5s of the tracked JPEGs recorded, battery 54%.
- 07:20-07:36 CST: first gate run reached [18] but hit the packaging bug above (one FAIL,
  boot aborted on the player-lane step). Run killed (exit 143), saves restored from the
  vault with verified MD5s, packaging fixed, APK rebuilt and inspected.
- 07:39-07:57 CST: full re-run green (84 PASS / 0 FAIL, GATE_EXIT=0), app left STOPPED,
  all protected MD5s intact including the 25 s post-restore re-check, battery 59%.