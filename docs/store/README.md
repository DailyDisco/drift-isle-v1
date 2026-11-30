# Store pack: prepared, owner still submits

Everything a Play listing needs that can be written before the signed build exists. The
Console entries themselves stay with the owner, as does anything that touches the upload key.

| file | what it is |
|---|---|
| `privacy.html` | the public privacy policy page; static, no external requests |
| `listing-en.md` | title, short and full description, What's new, category and tags |
| `listing-es.md` | the same in Spanish, matching the in-game language |
| `data-safety.md` | answers for the Data safety form, with the evidence behind each |
| `content-rating.md` | IARC questionnaire answers |
| `tester-kit.md` | instructions, feedback template and what to watch for in the 14-day test |
| `trailer-script.md` | a 40-second trailer beat sheet and capture notes |
| `assets.md` | the screenshot, feature graphic and icon list with specs and capture commands |

## Facts this pack is built from (2026-11-29)

- Package `com.craftdigital.driftisle`; the 1.0 candidate is version name 1.0, code 100 in
  `game/export_presets.cfg` (above any version uploaded so far; raise it again only if a
  build with this code is ever uploaded).
- `minSdk 24`, `targetSdk 36`, Godot 4.7.2, Mobile renderer, FSR at 0.70.
- Permissions in the built manifest: **`VIBRATE` only**. 1.0 stays that way: no billing, no
  internet, nothing to restore.
- Saves are local files under the app's own storage. There is no account, no cloud save, no
  telemetry, no ads, no in-app purchases, no third-party SDK that phones home.
- Languages: English and Spanish in-game.
- Verified on Lenovo Idea Tab Pro (TB373FU, Mali-G615, 2944x1840). Phone support is a smoke
  check, not a tuned layout.

## Capture status (2026-11-30, version code 100)

Tablet frames are in `build/store/tablet/` (ignored; move the finals under
`docs/evidence/store/` with the version code in the name).

| slot | file | state |
|---|---|---|
| 1 harbour noon | `1-harbour-noon.png` | done |
| 2 journal | `2-journal.png` | done |
| 3 dialogue | `3-dialogue.png` | done, Maren's line and name readable; the speaker stands behind the lamp post |
| 4 soup pot | `4-pot.png` | partial: pot and TEND prompt, no steam (needs the ritual running for a mid-stir frame) |
| 5 atlas | `5-atlas.png` | done |
| 6 shelf | `6-shelf.png` | done on the build with the M14 scroll fix; ten keepsakes and provenance lines |
| 7 lake dusk | `7-lake-dusk.png` | done |
| 8 peak night | `8-peak-night.png` | partial: needs a re-shoot under the arch, the pass stood outside it and the sky is hidden |
| feature graphic | `feature-graphic-1024x500.png` | done (harbour at dusk, lighthouse lit) |
| foreground / dusk | `fg-harbour-dusk.png` | done; lighthouse top is just outside the frame |
| settings | `6-settings.png` | done; accessibility rows read at thumbnail size but it is not one of the eight |

Phone shots (four, 1080x2400 portrait) are **not captured**: no phone has been connected
to this machine yet. The 2400x1080 layout is still only a smoke check.

## Owner decisions

1. **D1, price: decided 2026-11-29 (second call). 1.0 is free and complete. Anything added
   after 1.0 is paid content.** No in-app purchase, no wall and no billing permission ship in
   1.0, so Data safety stays "nothing collected" and the IARC form answers Purchases: no. A
   future content pack is what would introduce Play Billing, in its own release, with its own
   compliance update.
2. **What counts as "new".** A paid pack after 1.0 means new regions or a new island, sold as
   its own release; fixes and polish to shipped content are free, always.
3. **App name.** `Drift Isle` is assumed; the Console name must match the listing exactly.
4. **Tester list.** Twelve testers, opt-in email addresses, or a Google Group.
5. **Reviewer contact.** An address that is monitored, because Play shows it publicly.
