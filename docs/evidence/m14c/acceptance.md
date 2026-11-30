# M14c acceptance: graphics II, landmarks, people and sky

Ranks 3 and 4 of `docs/GRAPHICS-1.0.md`, work order `docs/ROADMAP-1.0.md` M14c.
Branch `release/1.0`. Date 2026-11-30. Device: Lenovo Idea Tab Pro `TB373FU` (`TABLET_SERIAL`),
Android 16. Every device command ran inside an admitted `drift-omp-sequence --with-tablet` batch;
this session ran three, and the last one built, installed, soaked, gated and probed the committed
final tree (`c072612` plus the roof/close-up rig commit `bb9dcae`).

**Status: CLOSED. `Current milestone` moves to M14d.** Art landed, frames honest, gate exit 0 on
the committed tree, soak PASS both halves, saves byte-identical.

## What shipped

- **Mill (rank 3, hero architecture).** Gabled roof with eaves that overhang all four sides,
  exposed framing, plinths, warm window, wheel on its pit. The first roof pass crossed above the
  ridge in an X: both mirrored slabs spanned the whole depth and rose toward opposite sides. The
  fix (commit `bb9dcae`) makes each panel cover its own half of the depth, rotated about X so the
  maths reads, with a ridge beam along the long wall and a triangular gable end per side.
  Evidence: `board-hollow-mill.png`, both halves shot at
  `--at -73.0,66.0 --face -76.8,60.0` (see the pose note below).
- **Lighthouse.** Tapered stonework, course band, plinth, lantern gallery:
  `board-moor-lighthouse.png`.
- **Harbour dock.** Planking, pilings, curved-hull boat, ramp: `board-harbour-dock.png`, plus the
  noon/dusk/night trio `board-harbour-noon|dusk|night.png` proving rank 2's moon halo, lamp pool
  and tinted night ambient survive the art pass.
- **Residents (rank 4).** Rounded proportions, flared tunics, sculpted boots, satchels, two oval
  eyes plus cheek tint, distinct hats/hoods/aprons/vests across the 14 residents, proximity cue
  replacing the floating orb. Evidence: `board-resident-noon.png` (whole-body, matched camera) and
  `board-resident-closeup.png` (portrait distance: the before half is the faceless white-ball
  mannequin, the after half reads eyes, scarf and satchel flap). The close-up rig needed its own
  fix: it aimed 4.7 m above the resident's head because the orbit rig adds an anchor lift on top
  of its target; the target now sits below the feet (`bb9dcae`).
- **Materials.** Baked vertex-colour AO under eaves, bases and seams; one shared paper-grain
  texture; roughness varied 0.65 to 0.90; rim light kept (all in `world.gd` art helpers,
  measured by the soak budgets below).

## The frame evidence and how it was made honest

`frame-review.md` records two harness findings and their resolution. Short version:

1. The original before set was shifted by one scene (names from the new pose list, pixels from the
   old one). Both sides were re-shot in one pass; `montage_pairs.sh` now refuses pairs whose `.args`
   sidecars disagree (`2d5a8d1`), and all 13 pairs carry matching sidecars (`board-index.txt`:
   `13 pair(s) built, 0 before-frame(s) without an after`, no `NO-SIDECAR` line).
2. The mill's road pose `--at -76.4,47.5` sits inside the sage clumps in BOTH builds (measured
   against the pre-art tree), so it frames canopy on either side and proves nothing about the mill.
   The hero pose moved to the tarn-side clearing, which the pre-art build shows as an open
   sightline onto the mill's road face; the pair therefore compares the mill, not the shrubs.
   `occlusion-analysis.md` is the static-geometry read that localised the clumps.
3. One committed after frame (`moor-lighthouse`) had been copied from the wrong capture despite an
   identical `FACE` sidecar; re-shot and verified by eye before commit.
4. `hollow-noon`: the after half shows dense sage lobes in the foreground that the before half
   lacks at the same coordinates. Measured: the scatter counts are identical on both trees
   (`SHRUB_COUNT 140`, `TUFT_COUNT 420`), so this is placement moving, not density. [INFERENCE]
   the seeded RNG stream advanced in a different order through the art pass, re-rolling spots;
   this M14b region pose now sits at a clump edge (same failure mode as the mill road pose,
   smaller scale). The pair still shows the new
   mill on the horizon, AO-grounded scatter and contact shadows, but `board-hollow-mill.png` is
   the mill's proof pair, not this one. A scatter-order-stable placement is M14d-size follow-up
   work if the owner wants region poses immune to art-pass re-rolls.

## Acceptance contract, item by item

- [x] **Matched-camera before/after frames** for hollow noon, moor noon, harbour noon/dusk/night,
      the mill, the lighthouse, the dock, a resident at noon and a resident close-up, plus the
      journal, dialogue and minimap panels. 13 pairs in `docs/evidence/m14c/`, sidecar-matched.
      The three panel pairs show the rank 5 before-state honestly (journal clipped at its lower
      edge); rank 5's fixes are M14d's contract, as split in the roadmap.
- [x] **No hat or body clipping into walls; boulders and shrubs grounded.** Collision footprints
      and interaction anchors unchanged (roadmap constraint; the coordinate probe below loads the
      player's real save and lands on terrain). Static proof on the final tree vs the before-tree
      checkout: every collision shape line (15 `Shape3D`/size/radius/`StaticBody3D` lines in
      `world.gd`) and all four hero `DISCOVERABLES` anchor entries in `island.gd` diff clean.
      Contact-shadow discs ground scatter (`CONTACT discs=1692 draws=1`, M14b instrument, still
      live); board pairs inspected for clipping at every hero building.
- → M14d **Journal has no clipped lines and no horizontal scrollbar; `NEXT` legible; corner HUD
      hidden behind modals.** This item is M14d's (rank 5 split-out); the panel pairs are the
      honest before-frames it starts from. Recorded as transferred, not as passed.
- → M14d **Touch targets >= 48 dp and text contrast >= 4.5:1 day and night.** Unchanged by M14c
      (no UI geometry changed); M14d owns the measured re-verification, with the same
      before-frames. Recorded as transferred, not as passed.
- [x] **`validate.sh` and `verify_adhoc.sh` exit 0; both soak halves still median >= 58.**
      `validate.sh` exit 0 (`validate-final.log`); `verify_adhoc.sh` exit 0: **181 PASS,
      0 FAIL** (`docs/evidence/m14c/gate-run.log`, `AD-HOC VERIFICATION PASSED`). Soak on the
      same build: half 1 fps median 60 / prims 190,790, half 2 median 60 / prims 191,916,
      whole run p5 55 / median 60 / min 48, VRAM peak 201.2 MB, `VERDICT PASS`
      (`soak-batch.log`, `soak/soak-report.txt`). Whole-run numbers recorded for the record:
      draw median 239 (max 754) and under-55 share 4.6%, against half-1 prim 190,790 and
      half-2 191,916 inside the 230k budget. Batch log: `M14C BATCH DONE (exit 0)`
      (`docs/evidence/m14c/batch-run.log`, `batch-console.log`).
- [x] **Existing saves load at their coordinates without falling through terrain or clipping
      inside a remodeled building; player md5 unchanged.** Carried-save coordinate probe
      (`scripts/m14c_batch.sh` step 5): the player's real save is COPIED into a disposable lane
      (`m14cload`), never opened in place, and booted with `--footprints`:
      `FOOTPRINT player=(28.00237, 5.447306, -19.25409) terrain=5.44 inside=none` - the loaded
      player stands on terrain at its own height and inside no hero footprint, including the
      remodeled mill (identical line in the two earlier batches, `footprints-probe.log`).
      Relaunch frame: `footprints-relaunch.png`. The real profile stayed byte-identical through
      the batch: `VAULT INTACT build/save-vault/m14c-batch-20261130-043037 (every save* md5
      matches, no new save* files)`, step 1 and step 6 alike; `save_player.json` md5
      `487b6576e92235153253d29f4b56177d` before and after.

## Frame budget on the new art (soak, final tree)

30-minute real-touch walk (`scripts/soak.sh` inside the final batch, `soak-batch.log`):

| measure | half 1 | half 2 | gate |
|---|---|---|---|
| fps median | 60 | 60 | >= 58 |
| prims median | 190,790 | 191,916 | <= 230k |
| VRAM peak | 201.2 MB | 201.2 MB | < 250 MB |

Whole run: fps p5 55 / median 60 / min 48, under-55 share 4.6%, prim median 191,249, draw
239/754. `VERDICT PASS`. Against M14's half-2 median of 51, the art pass is inside budget; the
art also raised primitives from M14b's ~183k to ~191k and draw median from 156 to 239, worth
watching in M14d if the frame contract moves.

## Static checks on the final tree

- `./scripts/validate.sh` exit 0: 125 content entries, 14 residents, 0 errors, world assembled
  headless, sky shader compiled (`validate-final.log`).
- `python3 scripts/tools_selftest.py`: 47/47 PASS after the `verify_adhoc.sh` patch.

## The gate, and the two instrument bugs it exposed

GATE-GATE-GATE