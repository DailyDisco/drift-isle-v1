# Drift Isle: agent rules

A cozy, no-combat island exploration game for Android tablets. Godot 4.7.2, GDScript. The world is
assembled procedurally at load from a fixed seed in `game/scenes/world.gd`.

(Kept here instead of a root `AGENTS.md` because that path needs an approval prompt.)

## Commands

| What | Command |
|---|---|
| Validate content + parse all scripts | `./scripts/validate.sh` |
| Device-free CI: validate + string guard, tool self-tests, save tests, sky frames | `./scripts/ci.sh` |
| Version bump + changelog entry (M4) | `NOTE="..." ./scripts/version.sh bump patch\|minor\|major` |
| Release-signed AAB + full verification (needs keystore env; `docs/RELEASE.md`) | `./scripts/build_aab.sh` |
| Self-test the frame-budget tools (no tablet needed) | `python3 scripts/tools_selftest.py` |
| The whole M14 device contract in one guarded batch (soak, gate, vault) | `./scripts/m14_batch.sh` |
| 30-min soak on shipping settings (device, inside a guarded batch) | `OUT=docs/evidence/m14 ./scripts/soak.sh` |
| Judge a soak log: 5-min buckets + section 2.2 floor per 15-min half | `scripts/soak_stats.py docs/evidence/m14/session/engine.log --thermal docs/evidence/m14/soak/dumps.txt` |
| Repeated fixed-camera wade arms, base vs `--wateroff` | `REPEATS=3 DUR=120 ./scripts/wade_arms.sh` |
| Independent save* vault (backup / check / restore) | `./scripts/save_vault.sh backup build/save-vault/<tag>` |
| Local download-size estimate from the built package | `python3 scripts/size_estimate.py build/game-debug.apk` |
| Watch the game's paging while a run is in flight | `DEVICE=TABLET_SERIAL SECONDS=600 scripts/mem_watch.sh out.tsv` |
| Build debug APK | `./scripts/build_android.sh` |
| Install + launch on tablet + screenshot | `./scripts/deploy_tablet.sh` |
| Play on the Mac (WASD + mouse, F5 saves) | `./scripts/run_desktop.sh` |
| Capture one frame | `SNAPSHOT=1 ./scripts/run_desktop.sh` |
| Scenic shot | `SNAPSHOT=1 EXTRA="--shot --at -92,-88 --hour 10" ./scripts/run_desktop.sh` |
| Regenerate ambient audio | `python3 scripts/gen_audio.py` |
| Regenerate app icon | `python3 scripts/gen_icon.py` |

Dev args (after `--`): `--shot`, `--aerial`, `--hour N`, `--at X Z`.

## Rules

- Run `./scripts/validate.sh` before claiming a content or script change is done. It parses every
  script and proves every discoverable stands on real ground.
- Never edit `game/.godot/`, `game/android/build/`, `build/`, or keystores.
- Player-facing text currently lives in `game/scripts/island.gd` `DISCOVERABLES`. When it grows,
  move it to `game/content/` resources with translation keys; never hardcode strings in UI code.
- Saves are `user://save.json` (found ids, fog mask as base64 PNG, player pos, clock). Keep the
  schema versioned and additive.
- Art comes from primitives + shared materials in `game/scripts/art.gd`: one palette, flat shading.
  New meshes: `.glb` with ETC2/ASTC compression on.
- New addons: pin the version and record a decision first.
- Keep the `PERF fps=... draw=... prim=...` log line working; device benchmarks depend on it.

## Device target

Lenovo Idea Tab Pro (TB373FU), Android 16 / API 36, Mali-G615, adb serial `TABLET_SERIAL`.
Budget: 60 fps, about 230k primitives, about 100 draw calls, under 250 MB VRAM, download under 200 MB.
