# Play Store listing copy - Drift Isle (internal track draft)

Written 2026-11-19 from the build at HEAD of this branch. Every claim below is something the
tablet build actually does today; `scripts/verify_adhoc.sh` (16 checks) is the evidence. Nothing
here has been uploaded anywhere, and no store account, keystore or payment was created or used.

## Title (30 chars max)

`Drift Isle: a slow exploration game`  (35 - too long)

Use: **`Drift Isle: slow exploration`** (26)

Alternate: `Drift Isle: cozy explorer` (25)

## Short description (80 chars max)

**`Wander a low-poly island at your own pace. No timer, no fail state, no rush.`** (69)

## Full description

Drift Isle is a quiet exploration game about a small island and the people who keep it.

You arrive with a satchel and no instructions. There is a lighthouse that nobody lights any more,
a harbour that still smells of rope, a peak you can see from everywhere and reach from nowhere in a
hurry. Somewhere there is a moor you have not walked yet, behind a single pass in its own ridge,
with a round tower that lost its top and a fire that nobody has let go out.

What you do:

- Walk. Then climb, once you find the gloves, and glide, once you find the wings. Stamina refills
  when you stop, so the island asks for pacing rather than reflexes.
- Find 40 hand-named places, views, curios and creatures across two regions. Nothing is
  procedurally generated filler: each one has a name and a line that someone wrote.
- Talk to the five people who live on the harbour. They have four lines each and remember that you
  met.
- Keep a Field Journal that fills in as you go, and an atlas that uncovers itself as you walk it.
- Come back tomorrow: the island keeps a day cycle, and the night sky has a moon, drifting clouds
  and actual stars.

It is designed for a tablet in bed. Reduced motion, larger text, a bigger or left-handed
joystick and a gentle 30 fps mode are all in the game, they apply immediately and they come back
next time you open it.

There is no timer, no score, no energy system, no ads, no purchases, no accounts and no network
permission. Your progress lives on your device.

## Category and tags

Game > Adventure (secondary: Casual). Tags: exploration, cozy, relaxation, low-poly, offline,
walking simulator, no ads.

## Content rating self-assessment (IARC)

No violence, no horror, no gambling, no user generated content, no social features, no in-app
purchases. Expected rating: Everyone / 3+. Nothing in the game depicts controlled substances or
strong language; the moor text mentions burning peat as a fuel.

## Privacy and data declaration

- No analytics, no crash SDK, no ad SDK, no account system. Nothing is transmitted, and this is
  measured rather than assumed: `aapt2 dump badging build/game-debug.apk` reports
  `package: name='com.craftdigital.driftisle' versionCode='2' versionName='0.2'`,
  `targetSdkVersion:'36'` and **no `uses-permission` entries at all** - the build does not even ask
  for the internet. Re-run that one command before any upload; if a plugin ever adds a permission,
  this declaration and the Console form both have to change.
- Saves are written to app-private internal storage (`user://`) and are removed with the app.
- No data is collected, shared or sold. Declaration: "Data is not collected".

## Testing notes for the internal track

- Tested on a 2944x1840 tablet, landscape, arm64-v8a only, `min_sdk` as exported by the preset.
- The harbour holds 55+ fps with all content in the build (measured 56-58 fps on the test device;
  `verify_adhoc.sh` fails the build if it drops below 55).
- Device checks cover the cold launch, touch movement, climbing and gliding, the night sky, NPC
  dialogue and save persistence, settings persistence across relaunch, the second region, and zero
  GDScript runtime errors in any captured logcat slice.

## Exact blocker for actually shipping this

The export preset has **no release keystore**: `game/export_presets.cfg` lines 54-56 are empty
(`keystore/release=""`), and only the local debug keystore exists
(`~/.android/debug.keystore`). Consequences, and what is deliberately *not* done here:

- A real upload key does not exist, so no artifact in this repo is Play-uploadable.
- No Play Console account was created and nothing was submitted (also out of scope by instruction).
- `scripts/build_aab.sh` now requires the release keystore through
  `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD`: without them it exits 2 with the owner
  commands, and with them it produces a release-signed AAB plus full signature, alignment and
  16 KB verification. The signing path itself was proven end to end with a throwaway keystore
  (M4; see `docs/evidence/m4/acceptance.md`). It still refuses to pretend an artifact is
  upload-ready until a real key backs it.

To finish shipping, a human needs to: create and back up a release keystore outside the repo,
export the three `GODOT_ANDROID_KEYSTORE_RELEASE_*` variables (injected at build time, never
committed), bump `version/code` with `scripts/version.sh`, then create the Console listing and
upload. `docs/RELEASE.md` is the step-by-step checklist.