# The grey plates at noon are the gull's hard shadow, not the contact layer

The roadmap premise says the batched contact discs read as opaque plates. A/B first, as the
milestone demands:

- `--nocontact` (built-in arm, `CONTACT discs=1692 -> layer=0`): matched noon rig
  (`--hour 12.0 --at 104,98 --face 118,105`). Plate region (160..250, 545..575) luminance
  146.2 -> 146.4; 4,168 changed pixels frame-wide at threshold 12. **The contact layer is already
  a soft darkening; the slabs survive it.** The acceptance clause "contact reads as soft darkening
  only" was true before any change.
- A temporary `--shadowoff` arm (sun.shadow_enabled=false) was then A/B'd on the same rig: the
  plate region reads 146 -> 215 and the shard near the harbour lamp 179 -> 190. The plates lift
  with the directional shadow pass, so they are cast shadows of small hard-edged meshes drawn on
  open sand - a 40 cm bird throwing a black silhouette the size of its whole body (plus its box
  wings), which at noon reads exactly like a laid-down grey plate.
- The road map's rock-mesh branch was checked too: the angular shards at the lamp base are the
  `_bush_mesh(0.6)` rock layer; they keep normal grounding shadows from the lamp post and rocks,
  but no plate survives on open ground once the gull's own shadow is gone
  (`after/harbour-noon.png`, plate region 227.8 vs 153.4 before - open sand).

## Fix

`_build_gull` passes `shadows = false` for all six parts (body, head, beak, tail wedge, two wing
panels + tips): the bulk is too small for the shadow to buy anything, and the perched pose now
sits on the ground line, which carries the contact. No shadow-caster rules change: the gull joins
the secondary canopy blobs, which M8's frame-budget A/B already moved out of the shadow pass.

`--shadowoff` here was a temporary probe arm and was removed; the shipped tree has no new switch
because the fix is unconditional and the before/after pair above is the permanent evidence.