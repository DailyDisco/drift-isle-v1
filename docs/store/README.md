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
- Permissions in the built manifest today: **`VIBRATE` only**. The 1.0 build adds Play Billing,
  which brings `com.android.vending.BILLING` and the internet permission; that is the only
  network use the game will ever make and it exists solely to complete and restore a purchase.
- Saves are local files under the app's own storage. There is no account, no cloud save, no
  telemetry, no ads, no in-app purchases, no third-party SDK that phones home.
- Languages: English and Spanish in-game.
- Verified on Lenovo Idea Tab Pro (TB373FU, Mali-G615, 2944x1840). Phone support is a smoke
  check, not a tuned layout.

## Owner decisions

1. **D1, price: decided 2026-11-29. Free to try, one-time unlock of the full island.** The wall
   sits after the first ritual, never inside the first five minutes. That decision changes four
   things and they are already reflected here: the app gains Play Billing and therefore the
   internet permission, Data safety must declare purchase history, the IARC form answers
   Purchases: yes, and the privacy page has a purchases section.
2. **App name.** `Drift Isle` is assumed; the Console name must match the listing exactly.
3. **Tester list.** Twelve testers, opt-in email addresses, or a Google Group.
4. **Reviewer contact.** An address that is monitored, because Play shows it publicly.
