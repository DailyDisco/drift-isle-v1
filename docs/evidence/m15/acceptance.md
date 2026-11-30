# M15 evidence: store assets, signed build, closed test

Run 2026-11-30 on the developer Mac and the Lenovo Idea Tab Pro (TB373FU, 2944x1840).
Automatic Backup keeps the live player save; nothing here touched it.

## Version

- `game/export_presets.cfg`: `version/code=100`, `version/name="1.0"`. The previous head was
  0.2.1 / 3, so the candidate is above every version uploaded so far.
- `./scripts/build_android.sh`: BUILD OK. The debug APK is
  `build/game-debug.apk`, 81,932,523 bytes, sha256
  `4adb2317282cdef0c4e103acfd3daec01243e2dd0edc74b3bf7121af1488c6c9`.
- `aapt2 dump badging`: `versionCode='100' versionName='1.0'`, label `Drift Isle`,
  `targetSdkVersion='36'`.
- Signer: Android debug certificate (`V2 Signer: CN=Android Debug`, SHA-256 digest
  `3e3dc22dc3fabadb9f004166d79bf035b8dfe1dc23bf0de565c8e4545bac45b3`). This is the debug
  APK, not the release candidate.

## Manifest permissions

- `aapt2 dump permissions build/game-debug.apk`: `android.permission.VIBRATE` only. No
  INTERNET, no BILLING, no other entry. Matches the approved permission list.

## Uploadable AAB: blocked on the owner key, as designed

- `./scripts/build_aab.sh`: exit 2, prints the keystore export commands and points at
  `docs/RELEASE.md`. There is no upload keystore on this machine and none may be created
  here: the upload key belongs to the owner and is backed up outside the repo.
- Owner sequence (already documented in `docs/RELEASE.md`):
  1. Create `~/keystores/driftisle-upload.jks` with `keytool -genkeypair`, back it up.
  2. Export `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `..._USER`, `..._PASSWORD` (read -rs).
  3. Run `./scripts/build_aab.sh`, then M4's bundle/APK verification.
  4. Upload the first internal build; every later build rises in version code.

## Store assets

- Icon: `docs/store/assets/icon-512.png`, 512x512 RGBA (8-bit), generated from
  `game/icon.png` with an opaque alpha channel; outer 8 px alpha minimum 1 (no
  transparency).
- Screenshots (tablet, 8) and phone (4): see `docs/store/assets.md`. Frames land in
  `build/store/`.
- Feature graphic 1024x500: harbour at dusk, from a tablet frame.

## Owner-only checks, still open

- Play Console app creation, listing entries, Data safety and IARC forms.
- Internal smoke test, pre-launch report, 12 testers and the 14-day closed test.
- Play-delivered download size, clean install on a supported 4 GB tablet, Auto Backup
  restore on a throwaway profile, physical controller walkthrough.
