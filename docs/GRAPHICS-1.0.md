# Graphics upgrade, 1.0

Written 2026-11-29 from a frame-by-frame review of the real tablet screenshots
(`docs/evidence/m10b/`, `docs/tablet-*.jpg`) against `ART-DIRECTION.md`, `DESIGN-1.0.md` and
`POLISH-REPORT.md`. It is the work order for **M14b** (ranks 1 and 2) and **M14c** (ranks 3
to 5), and it ranks by what a player sees first, not by what is easiest to build.

## What reads as placeholder today

- **Terrain** is a bare pastel billiard table: flat heightmap facets with visible diagonal
  shading seams, no paths, no ground grain, no shoreline variation.
- **Ground cover** is pyramid cones poked into the grass; the moor's "heather" is bright
  magenta faceted spheres that read as missing-material debug shapes.
- **Trees** are single spheres or stacked cones on tapered cylinders, and they clip into
  building walls.
- **Hero buildings** are naked boxes and cylinders: the hollow mill is a blank grey box with
  stick crosses, the moor lighthouse a featureless cream tube.
- **Props** float: boulders have no contact shadow, the dock is a yellow plank, the boat an
  orange box with a white rectangle sail, beacons translucent cylinders.
- **Characters** are mannequins with blank faces and a floating yellow orb; gulls are stiff
  white T-crosses.
- **Water** shows a regular square lattice of blurred bright cells, broken shoreline foam, no
  wet sand, and at noon the sea washes into the sky.
- **Clouds** are faceted ellipsoids.
- **UI**: `TEND` overlaps `JOURNAL`, `NEXT` goes white-on-sand, the pause label still reads
  `PAUSA` next to English labels, journal lines clip horizontally with a scrollbar, and the
  minimap contours are cream-on-cream.

Several of those UI items are already known from M10b and belong to rank 5, not to new work.

## Ranked upgrades

### Rank 1: water, wet sand, sea-horizon separation

- Replace the `floor()`-quantised hashes with one seamless 128x128 tileable noise texture for
  continuous foam and glints. One texture fetch is cheaper on Mali-G615 than nested
  procedural trig, so this should be neutral or faster.
- Add a damp wet-sand band just above the waterline inside `WATER_SHADER`, using the existing
  height texture; do not reshape the heightmap.
- Keep a distinct teal sea band against the cream noon sky by tuning `env.fog_light_color`
  rather than adding post.
- Effort 2 to 3 agent-hours. Risk: medium on wading fill rate, must be A/B'd with
  `scripts/wade_arms.sh`. No save-format risk.

### Rank 2: foliage, grass, contact shadows, terrain breakup

- Three-blade wind-swayed grass tufts and muted multi-lobe heather, sage and ochre shrubs in
  place of cones and neon spheres.
- Trees with three to five lobe canopies instead of one ball; shadow casting limited to trunk
  and primary lobe.
- One batched unlit/multiply contact layer under rocks and shrubs, no shadow pass.
- Low-frequency ground tone variation and a path mask in the terrain shader. No
  `DIFFUSE_LAMBERT_WRAP`; it was measured and rejected for dulling noon ground 14 percent.
- Keep grass at three to six triangles and the whole scene's primitives under 230k.
- Effort 3.5 to 4.5 agent-hours. Risk: low to medium. `Island.height()` stays identical.

### Rank 3: hero architecture and props

- Gabled roofs with eaves, timber framing, stone plinths and warm recessed windows on the
  hollow mill; tapered stonework and a lantern gallery on the moor lighthouse; planked dock
  with pilings and a curved-hull boat; arched gull wings; glowing cairns instead of
  translucent pillar beacons.
- Bake vertex-colour AO under eaves, bases and seams; one shared 128x128 paper grain texture
  with roughness 0.65 to 0.90 instead of a flat 1.0; keep the rim light.
- Collision footprints and interaction anchors must match the current bounds, so saved
  coordinates never end up inside a wall.
- Effort 4 to 5 agent-hours. Risk: low, because materials stay cached.

### Rank 4: characters and residents

- Rounded low-poly proportions, flared tunics, sculpted boots and satchels, scarf tails, a
  simple friendly face (two oval eyes and a cheek tint, not anime eyes), and mix-and-match
  hats, hoods, aprons and vests across the 14 residents.
- Replace the floating yellow orb with a clean proximity cue.
- Effort 2.5 to 3.5 agent-hours. Resident ids and positions unchanged.

### Rank 5: sky, HUD, journal, minimap

- Soft-edged pastel cloud cards tinted by hour, twelve to eighteen at most.
- HUD buttons about 20 percent smaller but never under 48 dp, `TEND`/`NEXT` overlaps fixed,
  corner buttons hidden behind open modals, journal text wrapped instead of scrolled,
  darker minimap ink.
- Effort 2.5 to 3 agent-hours.

## Order

1 then 2 then 3 then 4 then 5. Water first because it is the most distracting artifact, the
smallest scope, and it stress-tests the wading fill-rate budget before any new geometry
lands.

## What not to change

- No photoreal textures, PBR normal/metal maps, or high-poly sculpting. Keep the flat-shaded
  pastel storybook identity and chunky silhouettes.
- No black outlines, hard cel bands, or giant anime eyes.
- No fullscreen post: `WorldEnvironment` glow measured **-27 fps**, and a single
  2944x1840 blended vignette quad cost **+12 to +33 points** of under-55 dips. Keep the filmic
  tonemap, the current colour adjustment and `Art.RIM_SIZE`.
- No `DIFFUSE_LAMBERT_WRAP` on terrain and no AgX; both were measured and rejected.
- No new directional shadow casters: keep `directional_shadow_max_distance = 50`, terrain and
  water not casting, secondary canopies unshadowed.
- No heightmap reshaping, no external asset packs, no save or gameplay schema changes.

## Acceptance

Matched-camera before and after frames, same pose, hour and FOV:

- harbour noon: teal sea distinct from the horizon, continuous foam, visible wet sand, no
  square lattice, planked dock, readable faces, no button overlaps;
- harbour dusk and night: warm horizon, soft clouds, moon and stars, warm lamp pools;
- hollow noon: timber-and-stone mill, no wall or hat clipping, layered canopies, grounded
  rocks;
- moor noon: tapered lighthouse with gallery, layered heather grounded on terrain, curved
  gull wings;
- journal, dialogue and minimap: no clipped lines, no horizontal scrollbar, corner HUD hidden
  behind modals, legible `NEXT`, darker contours.

Device and automated:

- `./scripts/validate.sh` exit 0 with no shader or script errors; `./scripts/verify_adhoc.sh`
  exit 0.
- Frame contract: both halves of the 30-minute soak at median >= 58 fps, primitives median
  <= 230k, VRAM < 250 MB. This is where M14's open bar is closed, on the new art.
- `scripts/wade_arms.sh` shows no median or minimum regression against the pre-graphics
  baseline.
- Touch targets >= 48 dp, text contrast >= 4.5:1 day and night.
- `save_player.json` md5 unchanged, and existing saves load at their coordinates without
  falling through terrain or clipping inside a remodeled building.
