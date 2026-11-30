# The dusk column is a discovery pillar. Not a defect.

Four observations, one object:

- survives `--skioff`
- survives `--nofog`
- survives `--wateroff`
- vanishes when the camera faces north

`--skioff` (world.gd, the `--skioff` branch) hides exactly six sky meshes: `clouds_a`, `clouds_b`,
`stars`, `sun_disc`, `moon_disc`, `birds`. A column that survives it is neither sky nor fog nor
water.

Discovery pillars are built as their own nodes (`shafts[e.id]`), outside that list, and they stand
only within `SHAFT_NEAR` so that "this one, here" is true. Standing at the lake at 19:18, 12 m in
front of the player, a find's pillar is exactly a bright vertical column rising from the ground,
with the crystal at its top. That is the blob at the top of the frame in the capture: the crystal,
not a star.

## Confirm in one probe

`--streakprobe` already projects visible meshes into screen space. It should name a shaft node (or
its crystal) at the streak pixel. Second check: walk 60 m away. The pillar retracts by design while
the crystal keeps glinting, so the column disappears and nothing else changes.

## Consequence

- Not a bug. Do not change the sky shader for this.
- For media: stand off a discovery when capturing a hero frame, or accept the pillar as the game's
  own design language.
- The `atan` seam in the milky way and aurora is real and separate. Fix that; leave this alone.
