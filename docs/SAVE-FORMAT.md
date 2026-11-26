# Drift Isle save format (M1)

One file per lane in `user://`, written by `game/scripts/save_service.gd`, validated by
`game/tools/test_save.gd` (run through `./scripts/test.sh`) and by check 18 of
`scripts/verify_adhoc.sh`. This document is the contract; if code and doc disagree, that is
a bug in one of them.

## Files and lanes

| Name | What it is |
|---|---|
| `user://save_player.json` | The real game. The only lane the shipped build uses. |
| `user://save_player.json.bak` | The previous known-good save, written by rotation. |
| `user://save_<lane>.json` | Disposable test lanes (`DRIFT_SAVE` env on desktop, `--lane` dev arg on device). |
| `user://save.json` | Legacy pre-lane file. Adopted once, **copied not eaten**, and only into the player lane. |
| `user://*.corrupt.<epoch>` | Payloads the game refused to load, renamed aside instead of deleted. |
| `user://*.tmp` | The write buffer. Exists only during a write; a test asserts none survives. |

Test lanes exist because agents test against the same `user://` a desktop player uses; a
test run and a player must never share a file.

## Payload (schema 1)

| Key | Type | Notes |
|---|---|---|
| `schema` | int | This build writes `1`. Absent on legacy saves, which read as schema 0. |
| `v` | int | `1`, the pre-M1 version key. Kept so a save written by this build still loads in an older build unchanged. |
| `found` | dict id→true | Discovery ids; the island itself is derived from the seed, never stored. |
| `met` | dict id→true | Residents whose conversation completed. |
| `settings` | dict | `text`, `joy` (float), `right_hand`, `reduced_motion`, `fps30` (bool). |
| `abil` | dict id→true | Carried gear (`swim`, `lantern`, `climb`, `glide`). |
| `quest` | dict key→true | Completed story steps. |
| `flags` | dict name→true | World flags (`ending_seen`). |
| `fog` | string | The fog-of-war mask as base64 PNG (384x384 RGBA, compresses to a few KB). |
| `pos` | `[x, y, z]` | Player position. `JSON.stringify` round trips these exactly (probed, not assumed). |
| `time` | float | World clock within the cycle, seconds. |
| `day` | int | Day counter. |

Unknown keys are ignored on read and dropped on the next write (a save survives visiting a
newer build and coming back). Missing keys fall back to defaults. A value of the wrong type
is rejected field by field at load - a string where a float belongs never reaches the HUD.

## The write (atomic, verified)

1. Serialize, parse the string back in memory (a payload that does not serialize to a
   dictionary never touches the disk).
2. Write `path()+".tmp"` in the same directory, `flush()`, `close()`.
3. Read the temp back and re-parse; any mismatch removes the temp and aborts. The live file
   is untouched at this point.
4. If the current live file is one this process verified (just written, or just parsed at
   load), copy it to `.bak`. A live file of unknown or corrupt quality is never rotated -
   a corrupt payload cannot overwrite the last known-good save.
5. Rename the temp over the live path: one rename, same directory.

Godot does not expose `fsync`, so the honest guarantee is: a process kill (force-stop,
crash, swipe-away) can lose at most the autosave window and never tears the file; a kernel
panic or battery pull at the wrong instant relies on the filesystem journal and still
resolves to "live or `.bak`", not to a half-written file.

Autosave cadence: 0.5 s after a discovery, meeting, ability, story step or setting change;
4 s debounce otherwise; immediate on Android pause / focus loss.

## Reading and recovery

| State on disk | What happens |
|---|---|
| Live parses, `schema` <= 1 | Load (migrating first if legacy). |
| Live is from a newer schema | **Refuse.** `SAVE refused: ... newer than this build ...` and the lane locks: no writes, no rotation, no quarantine - the bytes belong to a future game. Every later autosave attempt leaves them byte-identical (tested). |
| Live corrupt, `.bak` good | `SAVE recovered from backup`, progress loads, live is rewritten from `.bak` byte-for-byte, `.bak` is not touched. |
| Live corrupt, `.bak` corrupt or absent | Each existing file is renamed to `*.corrupt.<epoch>` and kept. Then, only if neither carries a future schema, `SAVE quarantined both copies; starting fresh`. A future schema anywhere in the pair locks the lane instead, because starting fresh would shred a newer build's island. |
| No live, `.bak` exists | Same recovery as corrupt (covers an external wipe of one file). |
| No live, legacy exists (player lane only) | Legacy bytes are copied in and loaded; the legacy file stays. |

## Migration table (`_migrate`)

`schema` is explicit from M1 on. Legacy saves (`v: 1`, no `schema`) read as schema 0 and
climb the table to this build's schema; today's only step (0 -> 1) is a re-stamp because
the v1 payload already carries every schema-1 field. A future format change adds a step
here and bumps `SCHEMA`; every path a real file can take must be covered in
`scripts/test.sh` before it ships. Files newer than this build never migrate - see refusal
above.

## Android Auto Backup

`user_data_backup/allow=true` in `game/export_presets.cfg` (asserted true in the built
manifest by the device gate). The save lives in app-internal `files/`, which Auto Backup
covers; saves, `.bak` and quarantine files all ride along, and a reinstall on a new device
gets the island back with no account and no network permission while playing. Google caps
Auto Backup payload at 25 MB per app. The measured save is 5,351 bytes
(`build/save-vault/pre-m1run-save_player.json`, tablet `TABLET_SERIAL`, 2026-11-26) - about
0.02 % of the cap, with a few KB of headroom needed per 100 % fog explored. Play restore is
re-checked on a throwaway profile in M15.

## Deliberately not stored

- Island layout, discoverable and resident definitions, dialogue, quest trees: derived from
  the fixed seed and content tables, so storing them could only drift.
- The atlas base map: only the fog mask (the holes you punched), not the baked chart.
- Anything about the player beyond the island: no analytics, no telemetry, no account ids.
  The privacy declaration in `docs/PLAY-LISTING.md` ("data is not collected") stays true.
- Unfinished conversation state: `met` records completed conversations, not mid-dialogue
  position; relaunch always starts a fresh conversation.

## Evidence

- `./scripts/test.sh` - 15 headless cases in a throwaway user dir
  (`game/tools/test_save.gd`), including the refusal-freezes-bytes and both-corrupt
  quarantine cases.
- `verify_adhoc.sh` check 18 - real Android: progress recorded on a disposable lane, live
  file truncated, relaunch restores the count, the position and the file bytes, and logs
  the recovery line.