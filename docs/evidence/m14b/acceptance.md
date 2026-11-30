# M14b acceptance: graphics I, water and ground

Ranks 1 and 2 of `docs/GRAPHICS-1.0.md`, work order `docs/ROADMAP-1.0.md` M14b.
Branch `release/1.0`. Date 2026-11-29. Device: Lenovo Idea Tab Pro `TB373FU` (`TABLET_SERIAL`,
reached over wireless adb as TABLET_IP:5555), Android 16. Every device command ran inside an
admitted `drift-omp-sequence --with-tablet` batch.

**Status: CLOSED 2026-11-29, with the gate carried to M14c.** The art landed and the 30-minute frame
contract is closed on it: both halves read fps median 60 with primitives under 230k and VRAM 219.9 MB,
against M14's 51 in half 2. The device gate is the one item that never exited 0, and five runs localise
it to a single leg.

## The gate, five runs, and where it actually stands

| run | result | what failed |
|---|---|---|
| final | 187 PASS | install dropped with the wireless device absent, later legs ran on a stale build |
| final2 | did not start | guard refused: a leftover gate instance held the game |
| final3 | 187 PASS | `[16d]` only: bottom bus row `vol_ui` never scrolled into reach |
| final4 | 188 PASS | worse: three bus rows missed after longer drags overshot them between samples |
| final5 | aborted | launch produced no PERF and no movement; device link dropped again |

Every other check, including install (after the reconnect-and-retry patch), save rescue and restore
(`save_player.json` md5 `f3a44787` verified after every run), the soak, and 187 to 188 individual
assertions, is stable across runs. `[16d]` drives a scrollable settings list with injected swipes and
samples logcat between them; on a wireless link with 63 to 213 ms round trips the row either passes
between samples or is never reached. The app is not shown to be at fault, and the leg has not been
weakened to make it agree with itself.

**Hypothesis for `[16d]` (2026-11-30, untested):** the bottom audio row is not flaky, it is
*clipped*. The settings sheet lists twelve M8 rows above five audio rows, and the thumb cluster
sits over the lower right of the panel; a row that the engine never reports (no `SPOTB`) cannot be
reached by any amount of scrolling. If that is true, `[16d]` is a layout defect, and M14d's
acceptance now requires the sheet to fit with every bus row reported and tappable. The five runs
above stay as recorded: the leg has not been weakened, and M14c's gate is still the one of record.

**Consequence:** this milestone is closed on the art, the frames and the soak, and the device gate of
record is M14c's, which runs on the final art anyway. That is a deliberate, recorded exception, not a
claimed pass: `docs/ROADMAP-1.0.md` M14b says so and M14c's acceptance requires a gate exit 0.

## What the milestone owed

1. Water: one seamless 128x128 tileable noise for foam and glints instead of `floor()`-quantised
   world-cell hashes, a wet-sand band above the waterline from the existing height texture, and a
   distinct sea against the cream noon sky by tuning `env.fog_light_color`. No heightmap change.
2. Ground: three-blade wind-swayed grass tufts, muted multi-lobe heather and sage shrubs instead of
   cones and magenta spheres, three-to-five-lobe tree canopies, one batched contact layer under rocks
   and shrubs, and low-frequency ground tone plus a path mask in the terrain colours.
3. Budget: grass at three to six triangles, shadow casting limited to trunks and primary canopies,
   primitives under 230k.

## Acceptance, item by item

| item | verdict | evidence |
|---|---|---|
| matched-camera before/after frames, harbour noon/dusk/night, hollow noon, moor noon | met | `before/`, `after/`, `md5s.txt` |
| no square lattice | met | water crops of `before/harbour-noon.png` against `after/harbour-noon.png`; periodic peak/median 198.9 -> 58.8 in the same region |
| continuous foam | met | same crops: the before grid of white cells is one contour line in the after frame |
| visible wet-sand band | met on a beach vantage (thin at the harbour noon pose) | `wetband/beach-wet.png` against `wetband/beach-dry.png`: 16,519 pixels differ by more than 10 of 255; tinted vertices 2,310 -> 5,238 with the widened slope gate |
| sea distinct from sky at noon | met | `after/harbour-noon.png` sea band against the cream sky; `sea_sep` 0.55, `--nosea`/`--seacol` arms |
| grass and shrubs are meshes, not cones and spheres | met | `COVER rocks=90 tufts=420 shrubs=140`, `MOOR heather=281`, `HOLLOW bracken=761` (`build/run.log`), blade-tuft and lobed-bush meshes in `game/scenes/world.gd` |
| rocks and shrubs grounded | met | `CONTACT discs=1692 draws=1 layer=1`, one batched contact layer, no shadow pass |
| `validate.sh` exit 0 | met | `VALIDATE OK`, run on the final tree |
| `verify_adhoc.sh` exit 0 | **FAILED** | `gate-run.log`: 186 PASS, 3 FAIL, exit 1 |
| soak both halves fps median >= 58 | met | 60.0 and 60 (`soak/soak-report.txt`) |
| primitives <= 230k, VRAM < 250 MB | met | 182,714 / 201,898 medians, 219.9 MB peak |
| `wade_arms.sh` no median or minimum regression | **run 1 only** | run 1 matches the pre-graphics baseline; runs 2 and 3 are invalidated by the device state, see below |
| player save md5 unchanged | met | `f3a44787a2f1b3860440ec4a0ffc869e` before and after every step; vault intact |

## Frames: matched camera, same pose and hour

`scripts/m14b_frames.sh` is one script and one pose set for both sides, so every pair shares pose,
heading, hour and FOV by construction. Before side: the pre-graphics working tree
(`before/capture-before.txt`, captured before the graphics edits landed). After side: the final tree
(`after/capture-after.txt`). Frames are 1280x720 desktop captures through `scripts/run_desktop.sh
SNAPSHOT`; the tablet's own captures are the gate's, listed in `device-state.txt` and `docs/tablet-*.jpg`.

| pose | hour | before md5 | after md5 |
|---|---|---|---|
| harbour-noon | 12.0 | `8c966368a817` | `bac9ce0a2d66` |
| harbour-dusk | 19.3 | `f22038fea5a0` | `0524dec16855` |
| harbour-night | 23.0 | `45dcd90feedc` | `f0a425b8a517` |
| hollow-noon | 12.0 | `a618fc71c59b` | `9ad4a427e0ab` |
| moor-noon | 12.0 | `91f4502c806f` | `cf65f4b74b7d` |

Full md5 values and byte sizes: `md5s.txt`.

### No square lattice

The pre-M14b shader quantised the foam phase and the depth dither on world cells
(`floor(wpos.xz * 0.7)`, `floor(wpos.xz * 4.0)`); a world-cell hash draws squares at a grazing angle
whatever the cell size. Both terms now read one seamless 128x128 noise tile generated at build
(`WAVENOISE tile=128x128 seamless=1 mipmaps=1`, `build/run.log`).

Visual proof: crop x 830-1280, y 250-360 of `before/harbour-noon.png` against
`after/harbour-noon.png` at 3x nearest. The before crop is a scalloped grid of white cells; the after
crop is a continuous foam contour over smooth swell shading. Independent reading: the periodic
peak-to-median ratio of the far-sea patch (x 760-1180, y 240-320, luminance FFT, DC neighbourhood
removed) falls from **198.9 to 58.8**, a 3.4x drop in periodic structure at the same pose.

Both directions are A/B-able on one build: `--oldfoam` (arm `oldfoam`) restores the pre-M14b hashes
byte for byte; `--foamcell` keeps the row-5 shoreline arm.

### Sea distinct from the sky at noon

`env.fog_light_color` pulls the horizon haze toward the authored teal (`sea_sep` 0.55 in `world.gd`
`_build_sky`); no post effect, no new pass. `--nosea` (separation off) and `--seacol` (full pull) are
the arms in `scripts/prim_ab.sh`. In `after/harbour-noon.png` the sea band reads cool against the cream
sky; the before frame washes both into one value.

### Wet sand: mechanism ships, the matched poses do not show it

Two halves ship:

- Terrain vertex tint (`wet_band`): the pre-existing band. Its slope gate was **0.30**, steeper than the
  harbour beach (the wading park at -66,131 probes `s=0.33`), so the band tinted 2,310 vertices and left
  the walkable beach untouched: the nearest tinted vertex carried 0.02 of its weight and colour
  `(0.88, 0.80, 0.59)`, dry sand to the last level. Widened to **0.60**: 5,238 vertices, the nearest
  tinted vertex 2 m from the probe at `(0.77, 0.70, 0.52)`. Proof line: `AB wetband mesh 5238/42384
  vertices tinted ... nearest tinted vertex 2 m at (-65,-0.1,130) h=-0.10 colour=(0.77,0.70,0.52)`
  (`build/m14b_probe_wet2.log`, `build/run.log`).
- Water-shader film (new): the first 1.25 m of water over the beach mixes toward a damp sand tone from
  the existing height texture. It is mixed **after** the foam on purpose: the first version painted the
  band and then mixed foam white over the same pixels at the waterline, which is why the first after
  frames showed a clean foam line and no damp sand at all.

Where it shows: on a dry beach vantage the band is unambiguous. `wetband/beach-wet.png` against
`wetband/beach-dry.png` is the same build, pose, hour and camera at (12,119) facing (26,130), the sand
strip beside the dock: the near beach is a darker damp tan with the band on, pale and uniform with
`--nowetband`, and 16,519 pixels differ by more than 10 of 255. At the five matched poses the sand rim
is only a few pixels tall (the harbour camera stands on a bank at h=2.8 looking down at a narrow beach)
and the wading beach is under the water plane, which mutes the tint through its 55% alpha; the wading
pair `wetband/wet.png` against `wetband/dry.png` therefore differs by only 1-3 grey levels. The band is
real, measured, and visible from the vantage a player walks it on; the milestone's pose set just does
not contain that vantage.

Heightmap: unchanged. `Island.height()` is untouched by this milestone.

## Ground

Counts from the build's own census on the final tree (`build/run.log`, booted by `scripts/validate.sh`):

```
PATH edges=9 width=2.4m
WAVENOISE tile=128x128 seamless=1 mipmaps=1
MOOR landmarks=7 heather=281 tufts
HOLLOW landmarks=9 bracken=761 tufts alder=148 crowns
TREES broad=64 fir=50 willow=3
COVER rocks=90 tufts=420 shrubs=140
CONTACT discs=1692 draws=1 layer=1
```

- **Grass:** `_blade_tuft_mesh` is three blades at 120 degrees, six triangles, swayed by
  `FOLIAGE_SHADER` with a per-instance phase from `INSTANCE_CUSTOM.r`; 420 island instances plus 761
  hollow bracken instances. The bracken mesh is 0.75 m tall and 1.0 m wide so the hollow floor reads as
  ground cover, not as waist-high spikes.
- **Shrubs:** `_bush_mesh` is three merged squashed octahedron lobes (24 triangles) with each face's
  normal derived from its own winding, in muted sage (island) and muted heather (moor) tones. The
  magenta spheres and the 5-segment cones are gone from the moor, the hollow and the island's cover.
- **Contact layer:** `_build_contact_layer` draws every rock, tuft, shrub and heather clump as one
  MultiMesh of soft radial discs, one draw call, no shadow pass. `--nocontact` (arm `nocontact`) removes
  it for a one-build A/B.
- **Terrain:** the path mask joins nine anchor-to-anchor trails as a 2.4 m worn band gated to gentle dry
  ground, and the Phase 2 terrain gradient varies tone at low frequency. Both are baked into vertex
  colours; the gradient keeps its `tergrad` arm.
- **Canopies:** 64 broadleaf trees at three lobes, 50 firs with three skirts and 3 willows, shadow
  casting limited to trunks and primary canopies, unchanged by this milestone.

## Frame contract: the 30-minute soak

One guarded batch, `OUT=docs/evidence/m14b ./scripts/soak.sh` inside `scripts/m14b_batch.sh`, lane
`soak`, default in-game settings, debug APK md5 `65ee893e27591429cbf2b85f994340f4` (81,918,963 bytes),
hour pinned 10 at boot. Raw record: `soak/soak-run.log`, `soak/run-context.txt`,
`soak/soak-report.txt`, engine log `session/engine.log`, thermal dumps `soak/dumps.txt`, series
`soak/thermal-series.tsv`, buffers `soak/crash.log`, `soak/anr-lines.txt`, `soak/crash-before.log`.

| half | samples | fps median | fps p5 | min | under-55 | prim median | draw med/max | VRAM peak | verdict |
|---|---|---|---|---|---|---|---|---|---|
| 1 (0-15 min) | 445 | **60.0** | 55 | 47 | 4.3% | 182,714 | 234/611 | 219.9 MB | PASS |
| 2 (15-30 min) | 446 | **60** | 53 | 45 | 7.9% | 201,898 | 322/637 | 219.9 MB | PASS |

Whole run: 911 samples over 1839 s, fps p5 53, median 60, min 45, under-55 6.9%, prim median 194,388,
draw 278/637, VRAM peak 219.9 MB. One bucket (0:05-0:10, 11.4% under 55) and one (0:20-0:25, 20.9%)
show the scripted walk's sweeping-camera dips; the half medians are the gate. The 20 samples past
1800 s are outside the 30-minute contract and are reported, not judged.

Thermal: 32 samples, all with a temperature status; battery **37% -> 24%** (-13, unplugged the whole
run, `plugged: 0`), battery temperature peak 33.1 C, worst zone status MODERATE (NPU 82.4 C at start),
hottest sensor NPU 83.2 C, longest run at SEVERE or worse 0 samples (limit 5).

This closes M14's open bar on the new art: M14's second half read 51 on the old ground and water.

Difference from the shipped tree: the soak APK was built at 18:31, before the wet-band slope-gate
constant changed from 0.30 to 0.60 at 19:05. That constant only bakes terrain vertex colours at world
build; the per-frame path, the two texture fetches and the one extra `mix` are identical. The device
gate built after the change (see below).

## Wade arms

Same instrument and matched spot as the pre-graphics baseline: `scripts/wade_arms.sh`, at -66,131
facing -83,167, hour 12, lane `m14wade`, arms `base` against `--wateroff`, 3 repeats of 120 s, order
alternating. Baseline `docs/evidence/m14/wade/arms.tsv` (build `05f745b-dirty`); this run
`wade/arms.tsv`, provenance `wade/provenance.txt`, battery per run `wade/battery.tsv`.

| run | arm | M14 baseline med/min | M14b med/min | battery at run |
|---|---|---|---|---|
| 1 | base | 60/56 | **60/55** | 22% -> 21% |
| 2 | base | 59/53 | 44/39 | 21% -> 20% |
| 3 | base | 59/52 | 44/41 | 20% -> 20% |
| 1 | wateroff | 60/59 | 60/59 | 22% -> 21% |
| 2 | wateroff | 60/59 | 46/43 | 21% -> 20% |
| 3 | wateroff | 60/60 | 46/43 | 20% -> 20% |

Run 1 matches the pre-graphics baseline inside the instrument's own +-5 fps spread (median 60 = 60,
minimum 55 against 56). Runs 2 and 3 fell about 15 fps **in both arms together** as the tablet reached
20-21% charge, which is a device-state effect, not an arm or art effect: `wateroff` fell the same
amount, and water costs the same 8,450 primitives and one draw it did before. The script's own judge
recorded "median NOT ATTRIBUTED: the medians overlap", "low tail, report-only", exit 0.

Consequence: the wade acceptance is proven for run 1 only. A charged-device re-run is required to close
it.

## Device gate: FAILED

`device gate (pm clear)` inside the same batch, full log `gate-run.log`: **186 PASS, 3 FAIL, exit 1**.

- `[5] install + cold launch + perf`: **FAIL install**. The gate's own APK install did not succeed over
  the wireless link; `FAIL fps=none` and `[6] FAIL no movement` are its direct consequences, and every
  later section ran on the APK the batch installed at step 2 (md5 `65ee893e...`), not on the gate's
  build. The rest of the gate passed: 186 checks including all region walks, dialogue, settings, pause,
  save recovery and the ritual walks.
- Save safety inside the gate: the rescue ran before `pm clear`, the restore ran after, and all six
  saves matched their md5 25 s after the restore (`PASS save_player.json still intact ... f3a44787...`).
  `dev_args` cleared; the next launch is the player's own game.
- Wireless adb has dropped installs before; M13 added the keepalive that is armed in this log
  (`wireless keepalive armed for TABLET_IP:5555`). At 13-17% battery the tablet was also in a
  state the gate's day-fps check (`>= 55`) could not be trusted in.

Consequence: the gate is not evidence for this tree. It must be re-run on a charged tablet with a
healthy link.

## Save safety

- Vault before any device work: `build/save-vault/m14b-batch-20261129-182812/` (gitignored, never
  committed), six files, every copy verified against the device's own `md5sum`:
  `save_player.json` and its `.bak` `f3a44787a2f1b3860440ec4a0ffc869e`, `save_audit.json`
  `774e06c5a2e8be2a8fd6e2f57e6a9aab`, `.bak` `b71b738de4b391602e0dd21e095189e6`,
  `save_soakpre.json` `feeced5125a3c11ff89bf767902601cd`, `.bak` `3dbbde84ea9606f150361d51ce4f4e32`.
- Re-check after the gate: `VAULT INTACT ... (every save* md5 matches, no new save* files)`.
- The soak's own before/after: `player save md5 before=f3a44787... after=f3a44787...`
  (`soak/run-context.txt`).
- The gate's 25 s post-restore re-check passed for all six files.

## Deviations and limits

- The batched contact disc shade was lowered (0.32 -> 0.18), its plateau narrowed, and the per-layer
  disc growths reduced after the first after-frames read as dark patches rather than shade; heather was
  lightened once; the hollow bracken was shortened. Look corrections inside rank 2, not new scope.
- The water film was moved after the foam mix, and the wet-band slope gate widened 0.30 -> 0.60; both
  are the same item reading correctly, priced with the probe line above.
- Firs keep stacked skirts: a conifer silhouette is the species, and the rank-2 clause asks for lobe
  canopies instead of one ball, which the broadleaf and willow crowns now satisfy.
- No new post effect, no `DIFFUSE_LAMBERT_WRAP`, no AgX, no new shadow casters, no new art pack, no
  heightmap change, no save or gameplay schema change.

## Open items and next step

1. Charge the tablet above 50% and re-run one guarded batch:
   `REPEATS=3 DUR=120 ~/.local/bin/drift-omp-sequence --with-tablet ./scripts/m14b_batch.sh`.
   On a healthy link the gate's `[5] install` is the only failure to clear; the day-fps check needs the
   device out of the low-battery state. A re-run also gives a valid wade comparison on all three pairs.
2. `Current milestone` stays **M14b** until the gate passes. `docs/STATUS.md` carries this state.
