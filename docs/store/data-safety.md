# Data safety answers

Play's form, answered from the build rather than from memory. The evidence column is what to
re-check if the build changes.

| section | answer | evidence |
|---|---|---|
| Does your app collect or share any of the required user data types? | **No** | no network permission in the manifest |
| Data types collected | none | `unzip -p build/game-debug.apk AndroidManifest.xml` shows only `VIBRATE` |
| Data shared with third parties | none | no SDK, no analytics, no ads |
| Is all of the user data encrypted in transit? | Not applicable, no data leaves the device | no internet permission |
| Do you provide a way for users to request data deletion? | Not applicable; uninstalling or clearing app storage deletes the local save | saves are app-private files |
| Is your app's data collection independently validated? | No | n/a |
| Does your app use advertising or tracking? | No | no Play Services Ads, no identifiers |
| Purchase history | **Collected by Google Play, not by the app** | the app receives only a signed entitlement; card data never reaches it |
| Does your app target children? | No, but it is suitable for all ages | see content-rating.md |

## Notes that matter for review

- The game writes a save file under the app's private storage, plus a `.bak` copy. Local files
  that never leave the device are not "collection" under Play's definition.
- The one-time unlock goes through Google Play Billing. In the console, declare Purchase history
  as collected and **not** shared, handled by Play; everything else stays "none". The app never
  sees a name, an address or a card.
- Haptics uses `VIBRATE`, which is not a data type.
- If D1 adds any online feature later, this whole form changes. The app currently cannot make a
  network request at all, which is the strongest possible answer and worth keeping.

## Console steps (owner)

1. App content, then Data safety, and answer "No" to collection and sharing.
2. Confirm the privacy policy URL points at `privacy.html` once it is hosted.
3. If Play asks for a "Data deletion" URL because the app has accounts, state that no accounts
   exist.
