# Drift Isle release checklist (owner's document, M4)

Everything here runs on the build machine. Play Console actions are explicitly **not**
in this file: they are M15 owner work, and no script here uploads anything.

## Honesty notes

- This repo has **no remote**, so `.github/workflows/ci.yml` has never run. Until a
  remote exists, `./scripts/ci.sh` on a clean tree is the real CI gate. Do not cite the
  workflow file as evidence of a run.
- No real upload key exists. The signing path was proven end to end with a throwaway
  keystore under `build/` (gitignored, safe to delete); see
  `docs/evidence/m4/acceptance.md` for what was actually verified.

## One-time: create and protect the upload keystore

```sh
mkdir -p ~/keystores
keytool -genkeypair -v -keystore ~/keystores/driftisle-upload.jks \
  -alias driftisle-upload -keyalg RSA -keysize 4096 -validity 10000
```

- Back the file and its password up twice (password manager + offline copy). With Play
  App Signing (M15), this key is your account recovery path; losing it is a support ticket.
- The keystore, its password, and any copy must never enter the repo, git history, or a
  committed log. `build/` is gitignored; that is also the only place a throwaway key may live.

## Per release

1. **Version bump** (updates `game/export_presets.cfg` and prepends `CHANGELOG.md`):
   ```sh
   NOTE="what shipped" ./scripts/version.sh bump patch   # or minor|major
   ```
2. **Green device-free CI** on a clean tree:
   ```sh
   git status --porcelain   # expect empty apart from the two files version.sh just changed
   ./scripts/ci.sh          # must end: CI OK
   ```
3. **Release build + full verification** (refuses to run without the keystore env):
   ```sh
   export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$HOME/keystores/driftisle-upload.jks"
   export GODOT_ANDROID_KEYSTORE_RELEASE_USER=driftisle-upload
   read -rs GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD && export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
   ./scripts/build_aab.sh
   ```
   `build_aab.sh` then proves, or fails trying: validate before packaging; `jarsigner`
   sign+verify of the bundle; `bundletool validate`; the bundle signer SHA-256 equals the
   keystore certificate; `bundletool build-apks` from that exact bundle; `apksigner
   verify --print-certs` (v2+ scheme, signer matches) and `zipalign -c -P 16 -v 4` on
   every generated APK; native libraries stored uncompressed in the bundle with ELF
   `p_align >= 16384` (Android 16 KB page guidance,
   https://developer.android.com/guide/practices/page-sizes).
4. **Record**: keep `build/aab-verify.log` beside the release notes and confirm the
   printed `Signer SHA-256` matches every previous release of this track. A changed
   SHA-256 means a different key: stop and investigate, do not upload.
   `sha256sum build/game-release.aab build/game-release.apks` goes in the release note.
5. **Commit** the two version files (`game/export_presets.cfg`, `CHANGELOG.md`) with the
   release, e.g. `build: release 0.3.1 (code 4)`.

## Then (M15 owner work, out of scope for this checklist)

Create the Play Console listing and upload `build/game-release.aab` to internal
testing. Nothing in this repo authenticates to Play or uploads anything, by design.

## Rollback

There is no deploy automation to unwind: a rollback is "upload the previously recorded
AAB again" or move the track back in Console. That is why step 4 records the exact
artifact hash per release.

## Throwaway proof (how M4 proved this path without a real key)

```sh
keytool -genkeypair -v -keystore build/ci-keystore.jks -alias ci-upload \
  -keyalg RSA -keysize 2048 -validity 3650 -storepass "$PW" -keypass "$PW" \
  -dname "CN=Drift Isle CI throwaway, OU=test, O=local, C=US"
GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/build/ci-keystore.jks" \
GODOT_ANDROID_KEYSTORE_RELEASE_USER=ci-upload \
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="***" ./scripts/build_aab.sh
rm -f build/ci-keystore.jks   # delete when done; it is worthless anyway, that is the point
```

The throwaway keystore lives only in `build/` (gitignored) and is deleted after the
proof run. Its SHA-256 is recorded in `docs/evidence/m4/acceptance.md` only to show the
comparison actually happened; a throwaway cert is not a secret and not trust material.