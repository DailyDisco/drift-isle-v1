# Drift Isle art direction: cozy storybook with anime influence

Status: target for the visual rebuild. Gameplay and content stay as they are.

## One-line target

A warm, hand-painted low-poly storybook island with soft anime-inflected light and shapes. Cozy first, anime second. Not a cel-shaded JRPG.

## Anti-goals

- No black outlines or hard cel-shading bands.
- No giant anime eyes or full chibi proportions. Friendly stylization only.
- No neon, grimdark, photoreal, or high-contrast "epic" lighting.
- No new gameplay, NPCs, regions, settings, or Play work in this pass.

## Pillars

1. Palette: warm cream, peach, sage, sky blue, deep teal, soft coral. Warm highlights, cool shadows. No grey and no washed-out fog.
2. Light: one warm sun, cool sky fill, gentle rim light on the character and foliage, soft shadows, atmospheric perspective. Use WorldEnvironment glow, tonemap, and color adjustments on Mobile.
3. Shape: rounded, chunky, layered silhouettes. Replace hero cones and boxes with beveled or layered meshes. Foliage in clusters with varied heights and colors.
4. Material: not flat single-color roughness 1. Use vertex-color gradients, subtle noise, small hand-painted textures, roughness variation, and a custom soft-toon or storybook shader with wrap lighting and rim light.
5. Sky: soft layered cloud puffs with alpha falloff, horizon glow at dawn and dusk, a readable night ramp, moon, and stars. No hard white blobs.
6. Water: stylized depth gradient, shoreline foam, wet sand, gentle glints, and no visible near/far seam. The far sea blends into the horizon fog.
7. Character: readable silhouette, simple friendly face, hair or hat, scarf or cloak, warm outfit, rim light. Chibi-adjacent but not full anime.
8. UI: parchment map with ink lines, terrain, discovery icons, and a clear player marker. Smaller soft buttons with icons. Stamina bar integrated. Journal on paper.
9. Camera: slightly lower FOV, gentle vignette and depth haze, framing that shows the character and the landscape.

## Technical constraints

- Godot 4.7.2 Mobile renderer, Lenovo tablet, 55+ fps at the harbor.
- Keep MultiMesh for foliage. Prefer vertex colors and small textures over heavy per-pixel work.
- No paid assets or external packs. Use image_gen for style targets if available.
- Keep the current save format and gameplay.
- Verify with `./scripts/verify_adhoc.sh` and `DEVICE=TABLET_SERIAL` after each pass.

## Phases

0. Style board, 30 to 45 minutes: create `docs/style/` with 3 generated targets (aerial day, dusk harbor, character close-up), palette swatches, and a current-versus-target gap list.
1. Global look, 2 to 3 hours: palette, WorldEnvironment glow, tonemap and adjustments, sun fill and rim light, fog color, sky gradient, cloud material. Capture tablet day, dusk, and night.
2. World shapes, 3 to 4 hours: terrain verticality and bevels, layered trees, rocks, grass, flowers, water shader, landmark detail, cozy props.
3. Character and UI, 2 to 3 hours: character face, outfit and rim light; walk, run, climb, glide poses; parchment map; smaller HUD; journal.
4. Device pass: 55+ fps, 10/10 checks, before and after frames, `docs/STATUS.md`, commit.

## Acceptance checklist

- [ ] Palette and lighting match the three targets. No washed-out grey.
- [ ] Clouds have soft edges. Dusk has a horizon glow. Night has a moon and 100+ stars.
- [ ] Water has depth, foam, glints, and no visible near/far seam from gameplay or aerial camera.
- [ ] Hero props are no longer naked primitives. Trees are layered and varied.
- [ ] Character has a readable face and silhouette with rim light.
- [ ] Map is legible parchment with terrain, icons, and a player marker. HUD is smaller.
- [ ] Tablet 55+ fps at the harbor. `verify_adhoc.sh` exits 0.
- [ ] Before and after frames in `docs/style/`. `docs/STATUS.md` current. Commit clean.
