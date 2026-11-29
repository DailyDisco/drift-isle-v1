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

- Package `com.craftdigital.driftisle`; version name 0.2.1, code 3 in the current build; the
  shipping build is 1.0 with a code above any uploaded version.
- `minSdk 24`, `targetSdk 36`, Godot 4.7.2, Mobile renderer, FSR at 0.70.
- Permissions in the built manifest: **`android.permission.VIBRATE` only**. No internet, no
  billing, no location, no storage permissions.
- Saves are local files under the app's own storage. There is no account, no cloud save, no
  telemetry, no ads, no in-app purchases, no third-party SDK that phones home.
- Languages: English and Spanish in-game.
- Verified on Lenovo Idea Tab Pro (TB373FU, Mali-G615, 2944x1840). Phone support is a smoke
  check, not a tuned layout.

## Owner decisions this pack cannot make

1. **D1, price.** Paid upfront or free with an unlock. The listing's price, the "In-app
   purchases" declaration and the Data safety answers depend on it. Drafted as paid upfront.
2. **App name.** `Drift Isle` is assumed; the Console name must match the listing exactly.
3. **Tester list.** Twelve testers, opt-in email addresses, or a Google Group.
4. **Reviewer contact.** An address that is monitored, because Play shows it publicly.
