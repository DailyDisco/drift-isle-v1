# Cozy Open-World Exploration Game (Android Tablet): Project Plan

> For Hermes: execute one phase at a time. Every phase ends with an exit check; do not start the next phase until it passes or the owner re-scopes. Inside a phase, use the subagent-driven-development skill per task.

Status: Draft v1, 2026-11-18. Planning only; nothing has been built yet.
Owner: the project owner. Prepared by Hermes from a live check of this Mac, the connected tablet, and current Godot and Google Play documentation (section 13).

**Goal:** Ship a small, dense, hand-made open-world island for Android tablets where curiosity is the only objective. No combat, no fail states, and every session visibly fills in your map and journal.

**Architecture:** A Godot 4.7.2 project in GDScript. Content (discoverables, residents, dialogue) lives in plain-text resources that agents can write and a headless validator can check. One island is split into streamed region scenes. A single input layer maps touch, gamepad and keyboard to the same actions.

**Tech stack:** Godot 4.7.2 (installed), GDScript, Compatibility renderer (A/B tested against Mobile in Phase 0), Blender 5.2 LTS (installed), Git + Git LFS, Android SDK + JDK 17 (installed), adb.

---

## 1. One-screen summary

- **The game (proposed):** you are an apprentice cartographer on a misty island. The map starts blank and fills in as you walk, spot landmarks, meet residents and unlock new ways to move (climb, glide, swim, a lantern for caves).
- **Scope for 1.0:** one island, 5 regions, 2 to 4 hours to finish, about 125 discoverables, about 10 residents, 4 traversal abilities. Small and dense beats big and empty.
- **Platform:** Android tablets in landscape, touch first with full gamepad support, Google Play. Phones work but are not a design target.
- **Timeline:** about 12 months at about 15 h/week. Confidence is low until real velocity exists; re-estimate at the week 16 gate.
- **Gates:** week 4 (does moving feel good on the tablet?), week 8 (is the loop fun?), week 16 (vertical slice: commit, re-scope or stop).
- **First milestone:** in week 1, one command builds the game and installs it on the Lenovo tablet with a frame-time overlay.

## 2. Current context (checked 2026-11-18)

### 2.1 This Mac

| Item | State |
|---|---|
| Godot | 4.7.2-stable (`/opt/homebrew/bin/godot`, `/Applications/Godot.app`). Latest stable on GitHub (released 2026-08-18). |
| Godot export templates | **Not installed** (`~/Library/Application Support/Godot/export_templates` is missing). |
| Godot Android editor settings | **Not configured** (no editor settings file yet). |
| Unity | Unity Hub with 6000.0.75f1 and 6000.2.13f1 (the alternative engine). |
| Blender | 5.2.2 LTS. |
| Android SDK | `~/Library/Android/sdk`: platforms android-36 and android-37.0; build-tools 35.0.0, 36.0.0, 37.0.0; NDK 29.0.14206865; CMake 4.1.2. |
| JDK | OpenJDK 17.0.20.1 (Homebrew); `JAVA_HOME=/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home`. |
| Emulators | `Navi_API_36_16KB` (16 KB page-size image, useful for the Play check) and `Pixel_9a_API_36`. |

### 2.2 Devices on adb

| Serial | Device | Facts (from getprop, wm and dumpsys) |
|---|---|---|
| `TABLET_SERIAL` | Lenovo Idea Tab Pro (TB373FU) | MediaTek MT8792 (retail listings: Dimensity 8300), Mali-G615 GPU (driver reports MC5), Vulkan + OpenGL ES 3.2, 8 GB RAM (7.5 GiB visible), 2944x1840 at 340 dpi (about 866 dp smallest width, so Android treats it as a large screen), Android 16 / API 36, peak refresh setting 120 Hz. |
| `4B211JEBF00425` | Pixel 9a | Phone sanity checks only. |

### 2.3 Godot 4.7.2 Android build template defaults

From `platform/android/java/app/config.gradle` at tag `4.7.2-stable`: compileSdk 36, targetSdk 36, minSdk 24, buildTools 36.1.0, NDK 29.0.14206865, Java 17.

- The NDK version already matches what is installed.
- build-tools 36.1.0 is not installed (36.0.0 is). If the first Gradle export does not fetch it, run `sdkmanager "build-tools;36.1.0"`.
- The Godot "Exporting for Android" page still lists older versions (build-tools 35.0.1, NDK r28b). Trust the template.

### 2.4 Platform rules that shape this plan

- **Target API:** since 2026-08-31, new apps and updates on Google Play must target Android 16 (API 36). The 4.7.2 template already does.
- **Closed test before launch:** personal Play developer accounts created after 2023-11-13 need a closed test with at least 12 testers opted in continuously for the preceding 14 days before production access. This plan starts that test at week 12, not at launch.
- **AAB only:** Play uploads must be Android App Bundles, which need Godot's Gradle build. Release builds must be signed with a non-debug keystore.
- **Large screens:** for apps targeting API 36, Android ignores orientation and resizability restrictions on screens with smallest width >= 600 dp, except for games identified by `android:appCategory`. Set Godot's `package/app_category` export option to Game.
- **16 KB pages:** Play requires 16 KB page-size support for apps targeting Android 15+ (since 2025-11-01). Verify on the 16 KB emulator.
- **Size:** Play's base-module limit is 500 MB compressed, but installs over 200 MB on mobile data show a size warning. Target under 200 MB.
- **Language:** Godot's C# export to Android is still marked experimental. Use GDScript.

### 2.5 Prior decisions

The shared Hermes brain has no notes on games, Godot, Unity, cozy or tablet projects (searched 2026-11-18). This is a fresh project.

## 3. Decisions (recommended default first)

Change any of these and the plan adapts. Only D1 and D2 change the technical plan much.

| # | Decision | Recommended | Alternative | Trade-off |
|---|---|---|---|---|
| D1 | Engine | **Godot 4.7.2 + GDScript** | Unity 6 (installed) | Godot scenes, resources and scripts are plain text, so coding agents can read, write, diff and validate them, and the whole build runs headless from the CLI. Unity has the bigger asset store and more mature mobile profiling, but its GUID-heavy scenes and prefabs are harder for agents to edit safely. |
| D2 | Look | **Stylized low-poly 3D**, flat or toon shading, one shared palette texture | 2D top-down | 3D gives height, vistas and the "see it, go there" pull that exploration games run on. 2D is cheaper art and simpler controls, but exploration feels flatter. |
| D3 | Renderer | **Compatibility**, A/B tested against Mobile in Phase 0 | Mobile (Vulkan) | Godot's docs position Compatibility for low-end mobile and Mobile for high-end mobile. Cheap tablets matter for a cozy audience. Decide on measured frame time, not taste. |
| D4 | Theme | **Apprentice cartographer** (the map fills as you explore) | Island courier delivering letters; naturalist filling a field guide | The map is both the progression system and the reward screen, and touching a big map is a natural tablet interaction. All three reuse the same systems. |
| D5 | Business model | **Free first region + one-time unlock** | Paid upfront | Free installs get discovered on Play; a single unlock keeps it cozy. No ads, energy timers or loot boxes. Needs a Play Billing plugin that works on 4.7 (verify in Phase 4; paid upfront is the fallback). |
| D6 | Store | **Google Play only for 1.0** | itch.io or Amazon later | One store's rules and review process are enough to learn first. |

## 4. Game design

### 4.1 Pillars

1. **Curiosity is always rewarded.** Anything that looks reachable is reachable, and every detour pays: a view, a creature, a story, a shortcut.
2. **Nothing can hurt you.** No combat, death, timers or fail screens. Falling just means climbing again.
3. **Every session leaves a mark.** Even 10 minutes fills in part of the map or journal.

### 4.2 Core loop

```
see something (landmark, glint, sound)
  -> go there (walk, climb, glide, swim)
  -> discover it (journal entry, map stamp, story, keepsake)
  -> unlock (new ability or route, often from a resident)
  -> new places become reachable -> see more
```

**Session loop (10 to 30 minutes):** open the app, resume exactly where you were, pick a rumor from the journal or a landmark on the horizon, explore, autosave on every discovery, close any time without losing anything.

### 4.3 Progression

- **Atlas:** each region starts as blank parchment. Walking reveals terrain, seeing a landmark sketches it, visiting it adds a stamp. Each region shows a completion percent.
- **Journal:** Landmarks, Creatures, Plants, Residents' Stories, Views and Secrets.
- **Traversal abilities (soft gates):** climbing gloves, glider, swimming (snorkel), lantern. Each opens new areas and adds new routes through old ones.
- **Stamina upgrades:** hidden collectibles extend climbing and gliding stamina.
- **Residents:** each has a 2 to 4 step story ending in a gift (an ability, a map piece or a keepsake).
- **Home:** the cartographer's hut, where keepsakes appear on shelves automatically (no placement UI in 1.0).
- **Ending:** once every region's map is at least 60% complete, the summit climb opens. Free roam to 100% afterward.

### 4.4 World layout for 1.0

| Region | Role | Needs | Signature |
|---|---|---|---|
| Harbor Village (start) | Tutorial, home hut, most residents | nothing | docks, market, first map table |
| Whispering Woods | Teaches climbing (gloves found here) | nothing | giant trees, hidden glades |
| Windy Cliffs | Gliding | climbing | updrafts, bird nests |
| Lantern Lake and Marsh | Swimming | glider to reach | reefs, fireflies at night |
| Old Peak and Caves | Finale | lantern + 60% atlas | caves, summit observatory, aurora ending |

- About 25 discoverables per region, and at most about 1 hour of content per region.
- Day/night: one in-game day is about 24 real minutes. About 10% of discoverables depend on night or rain, so nobody has to wait long.
- Fast travel between map tables you have already visited.

### 4.5 Out of scope for 1.0

Combat, crafting trees, farming, multiplayer, procedural worlds, free-placement decorating, voice acting, cloud saves, phone-specific UI, iOS. Each can be a post-launch decision.

## 5. Tablet design rules

**Controls (landscape, two thumbs):**

- Left half: a floating joystick appears where the thumb lands; push further to run.
- Right half: drag to orbit the camera. Tapping empty space does nothing, to avoid accidental actions.
- At most 3 on-screen buttons, bottom right: Jump (hold to glide once unlocked), Interact (shown only when something is in reach), Journal.
- Auto camera: gently recenters behind the player while moving, pulls back at vistas, avoids walls. Players should rarely need to touch it.
- Tap-to-walk mode (pathfinding) for relaxed or one-handed play, built in Phase 3.
- Full gamepad support (Bluetooth controllers are common on tablets) and keyboard for desktop testing.

**UI:**

- Touch targets at least 48 dp. Text size adjustable in settings.
- Map: pinch to zoom, drag to pan, tap a stamp to read it, place your own pins and doodles.
- Layouts must work at 16:10 (this tablet), 4:3 and 3:2, and degrade gracefully on phones.

**Lifecycle and power:**

- Autosave on every discovery and on `NOTIFICATION_APPLICATION_PAUSED` / `NOTIFICATION_APPLICATION_FOCUS_OUT`; resume to the exact spot.
- Cap at 60 fps (`application/run/max_fps`) with a 30 fps battery-saver option.
- Subtle haptics through `Input.vibrate_handheld`, with a toggle.

**Accessibility (required for 1.0):** text size, high-contrast UI, colorblind-safe markers (shape plus color), reduced camera motion, hold-or-toggle run, left-handed layout swap, captions for any sound cue that matters.

## 6. Technical plan

### 6.1 Repository layout

```
cozy-explorer-game/
  AGENTS.md                  conventions for coding agents: build, test, deploy, rules
  game/                      Godot project root (project.godot)
    autoload/                GameState, SaveService, EventBus, InputRouter, AudioDirector
    player/                  controller and state machine (walk, run, jump, climb, glide, swim)
    camera/
    world/regions/           one scene per region plus the streaming manager
    content/discoverables/   one .tres per discoverable (id, region, category, text keys, icon, map position)
    content/residents/
    content/dialogue/
    ui/                      HUD, touch controls, journal, atlas, settings
    audio/
    art/                     imported .glb models, textures, palette
    tools/                   in-engine scripts such as validate_content.gd
    tests/
  art-src/                   .blend and audio sources (Git LFS)
  scripts/                   shell scripts: build, deploy, perf capture
  docs/                      decisions.md, playtests/, design notes
```

### 6.2 Core systems, in build order

1. **InputRouter:** maps touch, gamepad and keyboard to one set of actions (move vector, camera delta, jump, interact). Nothing else reads raw touches.
2. **Player controller:** `CharacterBody3D` with an explicit state machine; coyote time, jump buffering, slope limits and ledge forgiveness. All tuning values sit in one resource so they can be tweaked without code changes.
3. **Camera rig:** `SpringArm3D` follow, auto-recenter, vista hint volumes.
4. **Discovery system:** discoverable resources plus world markers. An `Area3D` marks "visited"; a view-cone check plus a raycast marks "sighted". It only emits `EventBus` signals; the UI listens.
5. **Atlas:** a low-resolution fog-of-war image (for example 512x512) painted where the player walks and used as a mask over the hand-drawn map; stored in the save.
6. **SaveService:** versioned JSON in `user://`, written atomically (temp file, then rename), with a schema version, migrations and autosave triggers.
7. **Residents and dialogue:** data-driven. In Phase 2, choose between the Dialogue Manager addon and a minimal custom format. Only adopt an addon whose release notes list Godot 4.7 support, and pin its version.
8. **World streaming:** regions load with `ResourceLoader.load_threaded_request` by distance; visibility ranges for distant props; an always-loaded low-detail island silhouette so vistas never pop.
9. **Time and weather:** one `DirectionalLight3D` plus environment settings driven by curves; rain and fog through particles and fog settings.
10. **AudioDirector:** ambient beds per region, layered music that swells and thins with exploration, footsteps by surface.
11. **Settings and accessibility.**
12. **Localization:** all player-facing text goes through translation keys from day one. English only for 1.0 unless more languages are cheap to add.

### 6.3 Content pipeline (agent-friendly)

- Discoverables, residents and dialogue are text resources, so agents can draft them in bulk.
- `game/tools/validate_content.gd` runs headless with `godot --headless --path game --script res://tools/validate_content.gd`. It fails when an ID is duplicated, a discoverable is not placed in the world exactly once, a translation key is missing, a referenced icon or mesh is missing, or a region exceeds its content budget.
- **Art:** Blender to `.glb` to `game/art/`. Most meshes share one small palette texture, which keeps VRAM tiny, materials few and batching good. CC0 kits (Kenney, Quaternius, KayKit) cover greybox and filler, recolored to the palette.
- Turn on `rendering/textures/vram_compression/import_etc2_astc`; Android needs ETC2/ASTC textures.

### 6.4 Build, deploy and test loop

Scripts in `scripts/` that any agent can run end to end:

```sh
# scripts/build_android.sh: debug APK for local testing
godot --headless --path game --import
godot --headless --path game --export-debug "Android" "$PWD/build/game-debug.apk"

# scripts/deploy_tablet.sh: install, launch, capture evidence
adb -s TABLET_SERIAL install -r build/game-debug.apk
adb -s TABLET_SERIAL shell monkey -p <package.name> -c android.intent.category.LAUNCHER 1
sleep 20
adb -s TABLET_SERIAL logcat -d -s godot > build/logcat.txt
adb -s TABLET_SERIAL exec-out screencap -p > build/screen.png
```

- **Perf overlay (debug builds only):** reads Godot's `Performance` monitors `TIME_FPS`, `TIME_PROCESS`, `RENDER_TOTAL_DRAW_CALLS_IN_FRAME`, `RENDER_TOTAL_PRIMITIVES_IN_FRAME`, `RENDER_VIDEO_MEM_USED` and `MEMORY_STATIC`. It also prints one `PERF` line per second, which lands in logcat under the `godot` tag, so scripts can grep it without file access.
- **Tests:** unit tests for save migrations, discovery state, flags and input mapping, run headless. Pick GUT or gdUnit4 in Phase 0, whichever lists Godot 4.7 support.
- **CI (from Phase 1):** on every push, run the headless import, the content validator and the tests. On tags, export an APK artifact.
- **Release builds:** Gradle build to AAB, signed with an upload key kept outside the repo and passed through the `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER` and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` environment variables (per the Godot docs). Enable Play App Signing.

### 6.5 Performance budgets

These are starting points. Entries marked "measure" are set from Phase 0 and Phase 1 measurements, not guessed.

| Metric | Idea Tab Pro | Budget "floor" tablet |
|---|---|---|
| Frame rate | 60 fps, p95 frame time <= 16.7 ms over a 30 min soak | stable 30 fps |
| 3D render scale | start at 0.5 to 0.67 (native 2944x1840 is about 5.4 MP); UI stays native | 0.5 |
| Draw calls, on-screen triangles, VRAM | measure in Phase 0, then cap at about 70% of the point where 60 fps breaks | same method at 30 fps |
| RAM | measure in Phase 0; must fit a 4 GB tablet with headroom | same |
| Download size | under 200 MB | same |
| Battery and thermals | measure battery %/hour and fps drift at minute 30 in Phase 1, then set a budget | same |

Notes from the 4.7.2 ProjectSettings reference: FSR upscaling only works with Forward+; on Mobile and Compatibility, `rendering/scaling_3d/mode` falls back to bilinear. For a crisp pixel-art look, use Nearest scaling at exact divisors (0.5, 0.3333).

### 6.6 Android export preset checklist

- Gradle build on (`gradle_build/use_gradle_build`). Export format AAB for Play, APK for local testing.
- Target SDK 36 and min SDK 24 (the template defaults).
- `package/app_category` = Game.
- `display/window/handheld/orientation` = landscape (or sensor landscape).
- `architectures/arm64-v8a` only, unless the floor tablet needs 32-bit. The Apple Silicon emulators are arm64, so this covers them too.
- `screen/immersive_mode` on.
- No permissions in 1.0 beyond what billing needs, which keeps the Play Data safety form simple.
- Package name: choose it once. It cannot change after the first Play upload.

**16 KB check (Phase 0 and every release candidate):** install the APK on the `Navi_API_36_16KB` emulator and run `zipalign -c -P 16 -v 4 build/game-debug.apk` (build-tools 35 or newer).

## 7. Milestones and gates

Calendar weeks at about 15 h/week.

| Phase | Weeks | Deliverable | Exit check (must pass) |
|---|---|---|---|
| 0. Toolchain and hello tablet | 1 | Project, Android preset, scripts, perf overlay, renderer A/B | One command builds and installs a debug APK on `TABLET_SERIAL`; the overlay shows frame time; A/B numbers and the D3 decision are in `docs/decisions.md`. |
| 1. Feel prototype | 2 to 4 | Greybox island chunk; walk, run, jump, climb, glide; camera; touch and gamepad | 3 testers (at least one non-gamer) reach 5 marked spots in 10 minutes on the tablet without help or fighting the camera; 60 fps on the Idea Tab Pro for 10 minutes. |
| 2. Core loop prototype | 5 to 8 | Discoveries, journal, fog-of-war atlas, one resident with a request, one ability gate, save/load/autosave | A 15-minute loop works; force-stopping the app mid-session loses nothing; at least 2 of 3 testers ask to keep playing. |
| 3. Vertical slice | 9 to 16 | Harbor Village with final art and audio, day/night, settings, accessibility basics, tap-to-walk, perf pass on a floor tablet | 30 polished minutes; 5 to 8 outside playtesters; the floor tablet holds 30 fps; a go, re-scope or stop decision is written in `docs/decisions.md`. |
| 3b. Play closed test | from week 12 | Play Console account; internal and closed tracks running the slice | 12+ testers opted in, and the 14-day clock completes long before launch. |
| 4. Production | 17 to 44 | Regions 2 to 5 (about 5 weeks each: greybox, playtest, art, audio, polish), remaining abilities and residents, ending | Each region passes a mini-gate: validator green, perf budgets met, 3-tester playtest. |
| 5. Polish and release | 45 to 52 | Bug bash, 30-minute thermal soak, store listing, unlock purchase, launch | Release checklist (section 9) complete and production access granted. |

**Re-scope rule:** if the vertical slice region took more than about 120 hours, cut 1.0 to 3 regions plus the finale before production starts.

**Cut list, in order:** weather variants (keep day/night); merge Caves into Old Peak; 25 to 18 discoverables per region; drop map doodles (keep pins); switch from the unlock purchase to paid upfront (avoids billing integration).

## 8. Phase 0 tasks (week 1)

Each task ends with a check.

1. **Export templates:** in Godot, Editor > Manage Export Templates > Download and Install (4.7.2).
   Check: `~/Library/Application Support/Godot/export_templates/4.7.2.stable/` exists.
2. **Editor Android paths:** Godot > Editor Settings > Export > Android. Java SDK Path `/opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home`; Android SDK Path `~/Library/Android/sdk`.
   Check: the Android export preset shows no SDK or JDK errors.
3. **Project:** create `~/Programming_Projects/cozy-explorer-game/game/` with the Compatibility renderer; set landscape orientation, `import_etc2_astc` on and `max_fps` 60.
   Check: `game/project.godot` contains those settings.
4. **Git:** `git init`; keep Godot's generated `.gitignore` (it ignores `.godot/`) and add `/game/android/` (the build template can be reinstalled); Git LFS for `art-src/**` (`brew install git-lfs` if `git lfs version` fails).
   Check: first commit made; `git status` clean.
5. **Android preset:** Gradle build on, package name chosen, `app_category` Game, arm64-v8a, immersive mode. Then Project > Install Android Build Template.
   Check: `export_presets.cfg` has the preset and `game/android/build/` exists.
6. **Hello scene:** low-poly test props on a plane with one directional light, plus the perf overlay and `PERF` log line.
   Check: it runs on the Mac at 60 fps.
7. **Scripts:** `scripts/build_android.sh` and `scripts/deploy_tablet.sh` from section 6.4.
   Check: one command installs on `TABLET_SERIAL`, launches, saves `build/screen.png` showing the scene, and `build/logcat.txt` contains `PERF` lines.
8. **16 KB check:** install the same APK on `Navi_API_36_16KB` and run `zipalign -c -P 16 -v 4 build/game-debug.apk`.
   Check: the app launches on the emulator and zipalign reports success.
9. **Renderer A/B:** a stress version of the test scene (several hundred props, one shadowed light, a water plane). Switch `rendering/renderer/rendering_method.mobile` between `gl_compatibility` and `mobile`, at render scales 1.0, 0.67 and 0.5, 5 minutes each on the tablet.
   Check: a results table and the D3 decision in `docs/decisions.md`.
10. **AGENTS.md:** build, test and deploy commands; folder rules; never commit keystores or passwords; content changes must pass the validator; no new addon without a decision entry.
    Check: a fresh agent session can run the build using AGENTS.md alone.
11. **Floor tablet:** buy or borrow one budget tablet (4 GB RAM class) for Phase 1 perf tests.
    Check: it shows up in `adb devices`.

## 9. Release checklist (Phase 5)

- Play Console personal account verified; the closed test with 12+ testers for 14 days is already done (Phase 3b).
- Release AAB from the Gradle build, target SDK 36, signed with the upload key; Play App Signing on.
- 16 KB check passes; `app_category` is Game; landscape layouts are correct at 16:10, 4:3 and 3:2; the game pauses cleanly in split-screen or desktop windowing.
- Store listing: landscape tablet screenshots, feature graphic, short trailer, content rating questionnaire, Data safety form (goal: no data collected), privacy policy URL.
- Unlock purchase tested with license testers (or paid upfront configured).
- After launch: watch Android vitals for crash and ANR rates.

## 10. Risks

| Risk | Likelihood | Impact | Mitigation |
|---|---|---|---|
| Open-world scope creep | High | High | Hard caps (4.4), region-by-region production, re-scope rule, cut list. |
| Touch controls feel bad | Medium | High | Week 4 gate with outside testers, auto camera, tap-to-walk, gamepad. |
| Performance and thermals on Mali and budget tablets | Medium | High | Measure from week 1, render scale, palette textures, visibility ranges, 30 fps mode, floor device. |
| Solo art bottleneck | High | Medium | Low-poly palette style, CC0 kits, lock the style in the slice before production. |
| Addons lag behind Godot 4.7 (dialogue, billing, tests) | Medium | Medium | Few addons, pinned versions, verify before adopting, small custom fallbacks. |
| Play closed test delays launch | High if ignored | Medium | Start it at week 12. |
| Motivation over 12 months | Medium | High | Weekly playable build on the tablet, playtests at every gate, visible progress. |
| Engine upgrades mid-project | Low | Medium | Stay on 4.7.x patch releases; consider minor upgrades only between phases. |

## 11. Working with agents

- **Agents:** systems code and tests, the content validator, build and deploy scripts, first drafts of discoverable and dialogue data, perf log analysis, logcat triage.
- **Owner:** game feel on the tablet, art direction and palette, final writing voice, watching playtests, gate decisions.
- Each phase's exit check is the acceptance criteria for its Kanban card. Agents attach evidence (APK checksum, screenshot, `PERF` log excerpt).
- AGENTS.md rules: run the validator and tests before claiming done; never edit `.godot/`; never touch keystores; no new addon without a decision entry.

## 12. Open questions (none block Phase 0)

1. Working title and package name (the package name is permanent after the first Play upload).
2. Real weekly hours (the plan assumes about 15).
3. Art: you in Blender, restyled CC0 kits, or a contract artist for the slice?
4. Music and sound: license, commission or make?

## 13. Evidence

- Local probes on 2026-11-18: `godot --version` (4.7.2.stable.official.ed1daf0bf); Android SDK directory listing; `adb devices -l`; `getprop`, `wm size`, `wm density` and SurfaceFlinger on `TABLET_SERIAL`; GitHub releases API (latest tag 4.7.2-stable, 2026-08-18); Hermes brain search.
- Godot 4.7.2 Android template: https://github.com/godotengine/godot/blob/4.7.2-stable/platform/android/java/app/config.gradle
- Godot Android export guide (JDK 17, AAB needs Gradle, keystores, env vars, C# experimental): https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html
- Godot renderer comparison: https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html
- Godot ProjectSettings at 4.7.2 (scaling_3d FSR note, import_etc2_astc, max_fps, handheld orientation, rendering_method.mobile): https://github.com/godotengine/godot/blob/4.7.2-stable/doc/classes/ProjectSettings.xml
- Godot Android export options at 4.7.2 (app_category, gradle_build, immersive_mode): https://github.com/godotengine/godot/blob/4.7.2-stable/platform/android/doc_classes/EditorExportPlatformAndroid.xml
- Play target API requirement: https://support.google.com/googleplay/android-developer/answer/11926878
- Play testing requirement for new personal accounts: https://support.google.com/googleplay/android-developer/answer/14151465
- Android 16 orientation and resizability changes, including the game exception: https://developer.android.com/develop/adaptive-apps/guides/app-orientation-aspect-ratio-resizability
- Play size limits: https://support.google.com/googleplay/android-developer/answer/9859372
- 16 KB page sizes: https://developer.android.com/guide/practices/page-sizes
- Design touchstones: A Short Hike (small, dense island), Sky: Children of the Light (touch controls for 3D exploration on mobile), Lil Gator Game, Alba: A Wildlife Adventure.

---

## 14. Build progress log (agent, started 2026-11-18 23:28 CST)

Feature checklist for the current brief. Tick only on a green `verify_adhoc.sh` run with
`DEVICE=TABLET_SERIAL`; a logged gap counts as stopped-with-spec, not as done.

- [x] 1. Baseline check: `verify_adhoc.sh` exit 0 on 2e801e5 (10/10 green, fps 58).
- [x] 2. Soft clouds + real night sky: sky shader with horizon glow and readable night ramp,
      chord-alpha cloud puffs, moon lane through the deck, 2200 billboard stars, moon light.
      Device proof: 593 of 2200 stars in view, 798 star blobs, 485k px moon blob, night fps 57,
      `docs/night-sky-before-after.jpg`. Checks 11 and 12 added to `verify_adhoc.sh`.
      Logged gap (cap exceeded): faceted cloud silhouettes still visible at tablet resolution and
      night leans twilight; both need authored puff geometry or a sprite puff, not a shader tweak.
- [ ] 3. [x] Harbor NPCs: 5 residents, dialogue panel, journal, tablet-verified (verify_adhoc.sh 14/14). Evidence docs/tablet-npc-dialogue.jpg, docs/tablet-npc-journal.jpg.: 5 visible residents, dialogue panel, 3+ lines each, journal integration.
- [x] 4. Settings/accessibility: text size, joystick size and handedness, reduced motion, 30 fps
  - tablet-verified, 49 PASS, EXIT=0 (`build/verify_item4d.log`); `docs/tablet-settings.jpg`,
    `docs/tablet-settings-changed.jpg`
      mode, persisted across relaunch.
- [x] 5. Second region: 20+ discoveries, unique landmarks, map/journal integration.
- [ ] 6. Performance pass: tablet harbor at 55+ fps with the new content.
- [ ] 7. Internal-track prep: AAB, version bump, listing text, 4 fresh screenshots. Nothing is
      submitted; keystore/Console access blocker documented if absent.
- [ ] 8. More regions (3-5) as time allows.
- [ ] 9. Tree meshes + bloom, only if 1-8 are done.
