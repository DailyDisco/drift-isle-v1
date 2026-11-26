# Drift Isle — Localization

Status: M3. English is the authored language; Spanish is the second locale, shipped with
1.0. No third language, no right-to-left, no voiced lines (non-goals in
docs/ROADMAP-1.0.md §1) — but adding a language is a data change by design.

## The catalog

`game/content/i18n/strings.csv`, header exactly `keys,en,es`.

- Row order is frozen. Adding strings appends; removing a retired string must remove **all**
  its language cells and nothing else.
- Plain CSV (`text.csv`-quoted cells). The file ships verbatim:
  `game/content/i18n/strings.csv.import` carries `importer="keep"`, so Godot never compiles
  it to `.translation`. The engine's CSV importer cannot express three columns under this
  header and would silently overwrite the `es` column with an "es" key if it ever ran —
  the keep rule is load-bearing.
- `game/scripts/strings.gd` loads the file at boot, builds one `Translation` per language
  and registers each with `TranslationServer`. `tr("keys,en")` at every display site does
  the lookup; **no display site builds player-visible text from concatenation** — the only
  formatting is `tr()`-the-whole-sentence plus `%s`/`%d` placeholders.
- `project.godot` pins `internationalization/fallback_locale="en"`. The device locale must
  never change what a player sees unless they chose it: language is an **explicit game
  setting** saved as `settings.language` = `en` | `es` | `system` (default `system`, which
  resolves the device language once — via `OS.get_locale_language()` — but English is the
  fallback for anything that is not Spanish). `en` is never derived from, and never changes
  with, the system language unless the player picked `system`.

## Placeholder guard

A language whose `%s`/`%d` inventory differs from English can crash a visible
`tr("...")` call — the exact defect class M1 fixed for saves. `game/tools/validate_content.gd`
asserts, for every row, that the multiset of printf placeholders is identical across `en`
and `es`, that every `es` cell is non-blank, and (from M2) that the `en` column is
byte-identical to the authored content files. A language that fails the guard fails the
build. Verified live on boot:
`I18N es rows=525 language=system active=en` (and `language=es active=es` when selected).

## Adding a language

1. Add one column to `strings.csv` (header gains the code; row order untouched) and fill
   every row.
2. Add the code to the `langs` array in `strings.gd:load_catalog()` and a matching branch
   in `strings.gd:apply_language()`.
3. Add a settings choice row value in `ui_layer.gd:_build_settings()` and
   `refresh_locale()`.
4. Run `./scripts/validate.sh`. The placeholder guard plus the non-blank check decide
   whether it can ship.
No display-site change is ever required.

## Names, and what is not translated

The roadmap records no proper-noun decision (D3 only: agent drafts ES, owner reviews the
flagged lines). The ES column therefore ships an agent draft: the island name
**Drift Isle stays English everywhere** (it is the product title, `region.isle.name`),
while most place, item and region names were drafted into Spanish
(`Peat Stane Top` → `Alto de la Turba`, `Greydown Moor` → `Páramo de Greydown`,
`Second Wind, Bottled` → `Segundo Aire, Embotellado`). Whether each class of name should
stay English instead is an open owner question — every such row is on the
`[REVIEW]` handover list in `docs/evidence/m3/acceptance.md`, and the EN column is
untouched, so either answer is a data change.

Never translated, in any locale: engine/dev lines (`PERF`, `AB`, `SETTINGS`, `SAVE`,
`I18N`, `ATLAS`, `DEVDIAG`), ids, lane names, log paths, and every `keys,en` value — the
EN column is byte-frozen by the M2 string guard and is never rewritten to "fix" an ES row.
Idioms, puns and dialect are drafted, never silently rewritten, and flagged `[REVIEW]`.

## Owner review list ([REVIEW])

Every wordplay, idiom and dialect line is marked `[REVIEW]` and left to the owner.
The ES column ships a best-effort reading, never a silent rewrite of the English.
See `docs/evidence/m3/acceptance.md` (Owner review list) for the full EN/ES pairs.

## Font proof (M3, work item 4)

The bundled face is **Open Sans SemiBold** at 16 px — read live from the engine
(`ThemeDB.fallback_font`), not inferred from settings. Probe
`docs/evidence/m3/font-proof.log` checks every Spanish glyph the catalog actually uses
(`á é í ó ú ü ñ ¿ ¡ Á É Í Ó Ú Ü Ñ`): `missing=[] all_covered=true`. Device proof of
panels at the widest text scale lives in `docs/evidence/m3/` once the tablet window
clears section 2.1 (see STATUS; the gate frames are taken with
`-- --textscale 1.3`, a new dev arg that lifts the text size past the 1.18 shipped max).