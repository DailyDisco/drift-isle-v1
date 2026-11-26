# M1 save integrity - evidence notes (2026-11-26, tablet TABLET_SERIAL)

Everything measured on build commit `9206fe3` + this milestone's tree (one commit; the APK
the gate installed was built from it by check 3 of its own run). Battery 52 % -> 55 %
across the three gate runs; device idle, one process at a time throughout.

## Headless tests

- `./scripts/test.sh` -> `SAVE TEST OK (15 cases, user-dir throwaway, log:
  build/test-save.log)`, exit 0. Copy here: `test-save.log`.
- Cases (game/tools/test_save.gd, run under `--user-dir` so the developer's own desktop
  saves are never opened): round trip of every key, unknown key ignored and dropped,
  missing keys default, wrong types rejected field-by-field, truncated live recovers from
  `.bak`, recovery leaves `.bak` untouched byte-for-byte, both corrupt quarantine to
  `.corrupt.*` and start fresh, corrupt live without backup quarantines, future schema
  refused and frozen across every write path, future schema in a corrupt pair locks
  instead of starting fresh, legacy `save.json` adopted only on the player lane (and kept),
  lane isolation, fog base64 round trip, pos/time/day exact round trip, no `.tmp` left
  after success or recovery.

## Device gate

- `DEVICE=TABLET_SERIAL ./scripts/verify_adhoc.sh` -> `VERIFY_EXIT=0`, 18 checks, 81 PASS,
  0 FAIL. Full log: `verify_m1.log`.
- New check 18 (`recovery-1-before-truncation.log` = run that recorded progress,
  `recovery-2-after-truncation.log` = run that recovered):
  disposable lane `rec18` recorded `found=1` at `(95.0, y, -88.0)`; the live file was then
  truncated to 40 bytes with the `.bak` holding the full save; the relaunched game logged
  `SAVE recovered from backup (live file corrupt: rec18)`, booted
  `WORLD READY found=1 ... loaded=true player=(95.0, 7.289268, -88.0)` (position, not just
  the counter), rewrote the live file byte-identical to the backup (md5 `71316c1b...`), and
  produced no script errors.
- Auto Backup: `PASS Android Auto Backup enabled in the built manifest` (aapt2 xmltree on
  the gate's own APK, `android:allowBackup=true`).
- Save rescue now discovers every `save*` file (`.bak`, quarantines included), refuses to
  start on a poisoned read, restores every one by md5, sweeps test litter that was absent
  before the run, and re-checks 25 s after the restore.

## Protected player state (unchanged by the whole milestone)

| File | md5 before (M0 reference) | md5 after this run |
|---|---|---|
| `files/save.json` | `5febc100f7c06e16db69b8045379ec` | same |
| `files/save_player.json` (5,351 B) | `6ea909bd5d0b9a6298ad30ba81b1e4c2` | same |
| `files/save_m0base.json` | `fbad447eff770b1f20da86d4ca2a54ee` | same |
| `files/save_player.json.bak` | absent (recorded) | absent again (swept after test rotation) |

## Bugs found and fixed by the runs themselves (kept because they are the point)

1. The Auto Backup manifest assertion first demanded `0xffffffff`; aapt2 prints `=true`.
   The manifest was always right; the grep was wrong (the first run stopped on this and was
   restarted after the fix).
2. `adb shell` inside the restore/recheck `while read` loops consumed the loop's own
   stdin: only the first rescued file got restored (the second run, which still reported
   PASSED because the loop simply ended; caught by reading the log, not by the exit code).
   All loop-internal adb calls now carry `</dev/null`, and the green third run names all
   files in restore AND 25 s re-check lines. The device was hand-restored from the vault
   and md5-verified before re-running.

## Not claimed

- Play reinstall restore on a throwaway profile: M15 acceptance, not measured here.
- Power-cut durability below the filesystem journal: Godot exposes no fsync;
  `docs/SAVE-FORMAT.md` states the exact guarantee.