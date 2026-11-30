# M14c frame review, 2026-11-30

Produced with `scripts/montage_pairs.sh docs/evidence/m14c M14c`, which pairs `before/` and
`after/` by file name and labels both halves. Ten pairs built; the three panel scenes have no
after-frame yet because rank 5 moved to M14d.

## The finding: the mill camera is inside the new foliage

`board-hollow-mill.png` is the one to look at. Both halves were shot by the same harness with the
same arguments (`--at -76.4,47.5 --face -76.8,60.0`), yet:

- BEFORE shows the mill approach from open ground.
- AFTER is a wall of canopies with the mill nowhere in frame.

So the ground and landmark work has grown foliage across that sightline. Two consequences:

1. **The after-frame is invalid as evidence.** It does not show the mill, so it cannot prove the
   mill improved. It has to be re-shot, either from a camera that is clear of the canopies or
   after thinning them at that spot.
2. **It is also a player-facing regression, not just a camera problem.** `--at -76.4,47.5` is
   standable ground; if a player standing there sees only canopy, the hollow's hero building is
   hidden from its own approach. That is the kind of thing ranks 2 and 3 were supposed to avoid.

The same check should be applied to `board-moor-lighthouse.png` and `board-harbour-dock.png`
before either is used as acceptance evidence.

## Second finding: the before set is shifted by one scene

Reading the boards rather than trusting the file names:

| board | BEFORE actually shows | AFTER actually shows | usable? |
|---|---|---|---|
| `harbour-dock` | the **Field Journal** panel | the new planked dock with pilings and a curved boat | no, before is the wrong scene |
| `moor-lighthouse` | the **harbour dock** and boat | the lighthouse tower close up | no, before is the wrong scene |
| `hollow-mill` | open ground near a pale column | a wall of canopies | no, after does not show the mill |

So the before-frame set was written under names that do not match its content. The likely cause:
the harness grew new shots (dock, mill, lighthouse, the three panels) after the before set was
captured, and the names came from the new list while the files came from the old one. The after
set is self-consistent: the dock board's AFTER genuinely shows planking, pilings and a red
curved-hull boat, which is rank 3 working.

**Consequence: no board in this folder is valid acceptance evidence yet.** Both sides must be
re-shot in one pass from the current harness, then montaged again. That is one batch, not two.

## What is already good in these pairs

- The harbour noon, dusk and night trio reads correctly: the parchment HUD, the water band and
  the sky separation are visibly different from the earlier build, with the same framing.
- `resident-closeup` now exists, which the earlier harness lacked; the face and wardrobe work is
  what rank 4 needs to show.

## Resolution (later the same day)

Both sides were re-shot in one pass from the current harness, then montaged again. Every board in
this folder now carries a `.args` sidecar on both halves and `montage_pairs.sh` refuses mismatched
pairs, so the one-shifted-set failure cannot recur silently.

- **hollow-mill.** The road pose `--at -76.4,47.5` sits inside the sage clumps in BOTH builds
  (measured against `before/1041ee5`: the same canopy wall), so it could not frame the mill on
  either side. The pose moved to the tarn-side clearing (`--at -73.0,66.0 --face -76.8,60.0`),
  which the pre-art build shows as open sightline onto the mill's road face: the pair compares
  the mill, not the shrubs. Both halves show the building; the after half shows gabled roof,
  framing, plinth, warm window and the wheel on its pit.
- **moor-lighthouse.** The committed after frame had been copied from the wrong capture (bracken,
  no tower) despite an identical `FACE` sidecar. Re-shot: the after half now shows the tapered
  shaft, course band and plinth; the before half the cream tube.
- **harbour-dock.** Re-shot on both sides from the same pose; the before half is the yellow-plank
  dock, the after half planking, pilings and the curved-hull boat.
- **resident-closeup.** The rig aimed 4.7 m above the resident's head (the orbit target adds its
  own anchor lift). Dropped the target below the feet and fixed the pitch; the pair now reads
  face-on: before is the white-ball mannequin under a cone hat, after shows the two oval eyes,
  cheek tint, scarf and satchel flap at portrait distance.
- **hollow-noon.** The after half carries sage lobes in the foreground that the before half lacks
  at the same coordinates. Scatter counts are identical on both trees (`SHRUB_COUNT 140`), so
  placement moved between builds, not density; `[INFERENCE]` the seeded stream re-rolled through
  the art pass. The mill still reads on the horizon with AO and contact shadows; the mill's proof
  pair is `board-hollow-mill.png`, shot at the tarn-side clearing pose.
- **The three panels** have after frames (journal, dialogue, minimap). Rank 5's fixes are M14d's
  contract; these frames are the before-state evidence M14d starts from. The before-side `.args`
  were derived from the capture manifest (the panels predate the sidecar mechanism); the harness
  runs one pose set for both sides, so the manifest line IS the pose.
