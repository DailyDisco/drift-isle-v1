# M4 acceptance: release engineering and CI

Run date: 2026-11-26 (America/Chicago). Machine: this Mac (Homebrew Godot
4.7.2.stable.official.ed1daf0bf, OpenJDK 17.0.20.1, Android build-tools 37.0.0,
bundletool 1.18.3 installed at ~/.local/bin/bundletool). No tablet, no adb, no
network beyond the bundletool jar download from google/bundletool releases.
No Play Console, no push, no spending.

## Acceptance items, each with its proof

| # | Requirement | Result | Evidence |
|---|---|---|---|
| 1a | `./scripts/ci.sh` exits 0 on a clean tree | `CI_EXIT=0`, six PASS lines (validate, selftest, save-tests, frame-night, frame-moon, frame-day) | `docs/evidence/m4/ci-clean.log` |
| 1b | `ci.sh` exits nonzero on a deliberately broken script | one invalid line appended to `game/scripts/ui_layer.gd` -> `FAIL validate`, `CI_BROKEN_EXIT=1`; file reverted clean (`git diff` empty) | `docs/evidence/m4/ci-broken-script.log` |
| 2 | `build_aab.sh` with no keystore exits 2 and prints the owner command | `EXIT=2`, full keytool/export instructions on stderr | `docs/evidence/m4/no-credentials.txt` |
| 3 | Throwaway key produces a validated AAB with matching certificate and SHA-256; its generated APKs pass signature and alignment verification | full chain green, `AAB_EXIT=0` (see walkthrough below) | `docs/evidence/m4/throwaway-build-run.log`, `docs/evidence/m4/aab-verify.log`, `docs/evidence/m4/artifact-hashes.txt` |
| 4 | `CHANGELOG.md` exists and `version.sh bump` updates code and name | `bump patch`: `version/code` 2 -> 3, `version/name` "0.2" -> "0.2.1", entry prepended to `CHANGELOG.md` | `docs/evidence/m4/version-bump.txt`; `game/export_presets.cfg` + `CHANGELOG.md` in this commit |
| 5 | `docs/RELEASE.md` complete enough for the owner to sign and upload | one-time key setup, per-release steps, verification chain, SHA-256 recording, rollback, honesty notes | `docs/RELEASE.md` |
| 6 | No keystore or password in git | keystore and password file live only under gitignored `build/` (`git check-ignore` -> `.gitignore:3:build/`); all logs grep-clean for the password; post-commit `git log -p` scan recorded below | this file, checked column |

## Throwaway signing walkthrough (item 3, from `throwaway-build-run.log`)

Throwaway key: `build/ci-keystore.jks`, alias `ci-upload` (RSA 2048,
`CN=Drift Isle CI throwaway`), created with `keytool -genkeypair`, used once,
deleted after the proof. Public cert SHA-256:
`516ee029e576f50cf5874ea0a4a55b08c1808a2919955e6cd208ebd2639c252b` (throwaway
material, recorded only to show the comparison ran; it is not trust material).

1. `validate.sh` green before packaging (content 125/125, `WORLD READY`, boot OK).
2. `godot --headless --export-release Android` consumed
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH/_USER/_PASSWORD`; AAB written (26 MB),
   no gradle FAILURE line. `game/export_presets.cfg` restored by trap
   (working tree shows only the intended version bump).
3. `jarsigner` signed the bundle container with the upload key and
   `jarsigner -verify` printed `jar verified.` (self-signed / no-timestamp
   warnings are expected and listed in the log).
4. Signer extracted from `META-INF/DRIFTISL.RSA` inside the AAB: SHA-256 equals
   the keystore certificate above -> unexpected-certificate rejection is live.
5. `bundletool validate --bundle=build/game-release.aab` -> structurally valid.
6. Bundle native libs: 2 `.so` entries (deflate inside the AAB container per
   AAB spec); ELF `PT_LOAD p_align` = 16384 on every load segment of both
   `libgodot_android.so` and `libc++_shared.so` -> Godot 4.7.2 templates are
   16 KB-page aligned (Android page-sizes guidance).
7. `bundletool build-apks` from that exact signed bundle -> 87 APKs (base +
   language/density/config splits + arm64 splits + assetPackInstallTime).
   Every APK: `apksigner verify -v --print-certs` -> v1+v2+v3 `true`, signer
   SHA-256 equal to the expected certificate on all 87;
   `zipalign -c -P 16 -v 4` -> `Verification successful` on all 87;
   ELF p_align re-checked inside the generated APKs.
8. Artifact hashes at the proof run (`artifact-hashes.txt`):
   AAB `b477780146badf8a651b352e6e209c5647e4156aa36e1fa619898c83b257f1b0`,
   APK set `38a72cd4d15d0c548c70a7f9eaaf7cc8a156f76ec5c701f1ccee5505780ddb5d`.

## Honest notes

- Godot's AAB export leaves the bundle CONTAINER unsigned (observed:
  `jar is unsigned` on the debug-path bundle); `build_aab.sh` signs it with the
  upload key via `jarsigner` and that is what gets verified. Embedded APK
  signing happens inside Godot's gradle/bundletool step with the same key.
- This JDK's `keytool`/`jarsigner` do not expand `env:`/`file:` password
  prefixes (tested); the script pipes passwords on stdin and uses a 0600
  `mktemp` file for bundletool's `file:` form. No password ever appears in
  argv, logs, or git (verified by grep against the actual value).
- `.github/workflows/ci.yml` has NEVER RUN: the repo has no remote. The file
  is written for the day one exists and says so in its header comment.
- The throwaway proof exercises packaging + signing, not store acceptance;
  Play-side validation is M15 owner work.
- No tablet was touched this milestone: every M4 check is device-free, so the
  save-safety gate (section 2.1) was never armed and no device probe ran.

## Secret hygiene (run 2026-11-26 against the exact committed file set)

- `git grep -F "$PASSWORD"` over all tracked files -> no matches.
- Recursive grep for the actual password value over the whole worktree,
  excluding gitignored `build/` -> no matches (logs, docs, scripts all clean).
- No `.jks`/keystore binary exists anywhere outside gitignored `build/`
  (`find` -> none).
- `git check-ignore` confirms both `build/ci-keystore.jks` and
  `build/ci-keystore.pw` are ignored by `.gitignore:3` (`build/`).
- After the milestone commit the same scan was repeated over
  `git log -1 -p` output and returned empty.