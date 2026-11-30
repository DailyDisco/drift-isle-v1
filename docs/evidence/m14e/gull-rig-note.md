# Why the gull reads as a deflated blob

From `_build_gull` (world.gd ~7181):

- Body: a sphere of radius 0.24 squashed to `Vector3(1.5, 0.8, 0.9)`, so 0.72 m long, 0.38 m tall,
  0.43 m wide, at the node origin.
- Head: radius 0.11 at `(0, 0.14, 0.30)`; a 0.16 m cone beak at `(0, 0.13, 0.44)`.
- Wings: two boxes `0.72 x 0.035 x 0.30` on pivots at `(+/-0.16, 0.06, 0)`, each rotated
  `+/-0.35 rad` about UP and pushed to `(+/-0.36, -0.05, 0)`. That is a 0.72 m plank held
  **horizontally** at 0.035 m thick, plus a 0.20 m tip panel angled down and back.
- Position: `dock + (-6, height + 2.0, 0)`, so it starts 2 m in the air and settles.

At gameplay distance that silhouette is an ellipsoid with two flat boards out to the sides. A gull at
rest has its wings **folded against the body**, tail behind, nose slightly up. Nothing here is folded.

## Fix, all local to `_build_gull` and the rest branch of `_update_gull`

1. Fold at rest: rotate each wing pivot to about `+/-1.15 rad` about UP so the 0.72 m panel lies along
   the body instead of across it, and drop the pivot to `(+/-0.10, 0.02, 0.02)`.
2. Body: `(1.35, 0.85, 0.95)` with a 0.10 rad nose-up tilt, plus a small tail wedge cone behind, so
   the head and tail break the ellipse.
3. Ground: rest at `Island.height(x, z) + 0.18`, not `+ 2.0`, and keep the existing beat code so the
   flying pose still spreads the wings.

## Acceptance

- At 3 to 6 m the silhouette shows folded wings along the body, a distinct head and a tail.
- No ground clipping while idle; the wing beat while following is unchanged.
- `GULL built` still prints; no new nodes outside the gull.
