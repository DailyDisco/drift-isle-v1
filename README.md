# Drift Isle

> **This repository is an experiment.** The question: what can a local model do with just a plan from Claude? Claude Opus wrote the plans, and `Qwen3.8-Flash-Next`, running locally, built the whole game from them, from the first commit to the `v1.0.0` release. The details are in [How it was made](#how-it-was-made).

Drift Isle is a quiet island you visit for ten to thirty minutes at a time. You arrive as a stranger, walk, climb, glide, swim and carry a lantern across five regions, meet the people who live there, and leave, eventually, as a regular. It is a cozy exploration and slice-of-life game for Android tablets, built in Godot 4.7.2. Nothing can hurt you: there is no combat, no death, no fail screen, no timer and no currency. The island keeps its own time, and the save file records a stay rather than a score.

| | |
|---|---|
| ![The harbour at noon](docs/press/harbour-noon.jpg) | ![Talking with a resident](docs/press/dialogue.jpg) |
| ![Lantern Lake at dusk](docs/press/lake-dusk.jpg) | ![The keepsake shelf](docs/press/keepsake-shelf.jpg) |

## What is in 1.0

- **Five regions:** Drift Isle and its harbour, Greydown Moor, Wren Hollow, Lantern Lake and Old Peak.
- **125 hand-written discoveries** across Places, Views, Curios and Creatures. The content validator counts 125 of 125 before a build is allowed to export.
- **14 residents**, at least two in every region, with multi-step stories, keepsakes, and three positions by time of day (day, dusk, night).
- **Five daily rituals**, one per region: the harbour soup pot, the moor peat fire, the hollow mill loaf, the lake dusk count, and the peak observatory log. Each resets at the in-game dawn.
- **Fifteen small warmth interactions**, three per region: sit, lean, ring, feed, light. Each is one prompt, one short line and an animation, with no journal entry and no reward. A gull follows at the harbour.
- **Traversal:** climb, glide, swim and lantern. Climb and glide are findable gear. Stamina can end a climb and drop you to the ground; it can never kill you or strand the game.
- **A journal** with a Today page for who is around, which ritual is ready and what changed; resident notes and story progress.
- **A fog-of-war atlas** that fills as you walk, with a live minimap and a full parchment chart.
- **A keepsake shelf** in the hut with a provenance line for every keepsake, plus ten letters delivered to the hut door after the original residents' stories end.
- **An eight-minute day** (480 seconds) with a moving sun, dusk light, moonlight, lamps and fireflies.
- **English and Spanish**, switchable in settings at runtime, with every player-facing string in `game/content/i18n/strings.csv`.
- **Touch, keyboard and gamepad** input, including a controller focus caret and controller-specific button glyphs. A physical Bluetooth controller walkthrough is still pending.
- **Accessibility and comfort settings:** text size, joystick size, handedness, reduced motion, a 30 fps cap, camera sensitivity, invert Y, haptics, hold-or-toggle run, captions for meaningful sound cues, shape markers for colourblind players, five audio bus levels and mute.

## Install (sideload)

The 1.0.0 APK is attached to the GitHub Release for tag `v1.0.0` as `drift-isle-v1.0.0.apk`, together with a `SHA256SUMS` file.

1. Download `drift-isle-v1.0.0.apk` and `SHA256SUMS` from the release.
2. Verify the download: `sha256sum -c SHA256SUMS` on Linux, or `shasum -a 256 -c SHA256SUMS` on macOS.
3. On the tablet, allow installs from your file manager or browser, then open the APK. With adb, `adb install drift-isle-v1.0.0.apk` does the same thing.
4. The build targets arm64 devices running Android 7.0 or newer (minSdk 24). It was tested on a Lenovo Idea Tab Pro (TB373FU, 2944x1840). Phone layouts were smoke-checked only.

**Signing note.** This APK is debug-signed because no release keystore exists yet. A future Google Play build will carry a different signature and will not install over this one. Uninstall this build first. Uninstalling deletes the local save in the app's private storage.

## Build from source

Requirements: Godot 4.7.2 with the Android export templates, JDK 17, and the Android SDK.

```sh
./scripts/validate.sh        # content validator, string guard, headless world boot
./scripts/build_android.sh   # validates, then exports build/game-debug.apk
./scripts/run_desktop.sh     # runs the game windowed on the Mac (WASD and mouse)
```

The scripts honour these environment variables:

- `GODOT_BIN`: Godot binary. Defaults to `/opt/homebrew/bin/godot`.
- `JAVA_HOME`: JDK 17. Defaults to the Homebrew OpenJDK 17 path.
- `ANDROID_HOME`: Android SDK. Defaults to `$HOME/Library/Android/sdk`.

`build_android.sh` refuses to export a tree that does not validate, and writes `build/game-debug.apk`. The release APK and AAB paths are documented in `docs/RELEASE.md`.

## How it was made

> I had Claude generate a plan for the game, then used a local Qwen Flash Next to execute the plan start to finish using /goal in omp.

The executor was `Qwen3.8-Flash-Next` at EXL3 4.18 bpw (`4.18bpw_h6_ng8`), tensor parallel across four RTX 3090s.

Claude Opus wrote two plans, and Qwen executed both:

- [.hermes/plans/2026-11-18_192058-cozy-exploration-game-plan.md](.hermes/plans/2026-11-18_192058-cozy-exploration-game-plan.md): the build plan. Qwen built the playable game from it, one phase at a time.
- The 1.0 plan, which Qwen followed one milestone at a time up to the release:
  - [PLAN.md](PLAN.md): the entry point, the order of work, and the first goal.
  - [docs/ROADMAP-1.0.md](docs/ROADMAP-1.0.md): the milestone sequence, acceptance bars, standing rules and stop rules.
  - [docs/DESIGN-1.0.md](docs/DESIGN-1.0.md): the cozy design bar every content decision is measured against.

The working method, the local model configuration, and the commands to reproduce it are in [docs/RUN-WITH-QWEN.md](docs/RUN-WITH-QWEN.md).

## About this history

This repository carries the development history up to 1.0, with personal details (email, device serial, network addresses, local paths) replaced and two device logs cut down to the game's own lines. Commit ids quoted in the docs refer to the development history; [docs/commit-map.tsv](docs/commit-map.tsv) maps each one to its commit here.

## License

Copyright 2026 DailyDisco. All rights reserved.

There is no LICENSE file. All rights are reserved: people may read the project and play the game, but the code, art and audio may not be reused. If you want to use something, ask.
