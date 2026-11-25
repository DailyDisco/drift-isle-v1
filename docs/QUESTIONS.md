# Non-blocking questions

Things the polish work raised that are decisions for the owner but do **not** stop the work order. Each one
names what I did instead, so the work keeps moving and nothing here is a request for permission to
continue. Answering any of them just changes a later row, not this one.

## Row 4 - canopy wrap lighting needs a custom light function, so it is not free

`docs/POLISH-BRIEF.md` Phase 2 asks for wrap lighting on "terrain, props and foliage". The engine ships
wrap lighting as a material property (`diffuse_mode = DIFFUSE_LAMBERT_WRAP`), which I applied to the two
`StandardMaterial3D` families (terrain, props) behind `--terwrap` and `--propwrap`. The canopy family is a
`ShaderMaterial` (`FOLIAGE_SHADER` in `game/scenes/world.gd`), and in Godot 4 the only way to change a
diffuse terminator in a shader is to write the `light()` function - which takes over **every** light on
that material, including the harbour lamps and the campfire that light the trees at night. That is a night
regression risk on a look term nobody has asked to see at night.

**Done instead:** the canopy family got the two storybook terms that live in `ALBEDO` and touch no lighting
path at all (vertical gradient `--folgrad`, per-canopy value break `--foljit`), and the wrap question is
left open for the canopies.

**Your call, whenever:** approve or decline a canopy `light()` that handles the sun plus every omni light by
hand, priced on the attribution table like anything else, and re-checked against the night frames before it
is kept. Declining it is fine - it just means pillar 4's wrap term covers ground and props, not trees.

## Row 4 - per-instance colour variation on props needs vertex-coloured prop meshes

The cheap channel for "these five crates are not all exactly the same colour" is `MultiMesh` instance
colours, which the engine feeds in as a vertex colour. It only reaches the screen when the material has
`vertex_color_use_as_albedo` on, and the prop family's cached `Art.mat()` materials do not (they use
`albedo_color`, which is what keeps every hand-placed prop on one shared material). So a `--propjit` switch
would have been inert - the worst kind of measurement.

**Done instead:** the per-instance variation went where it is already live, in the canopy shader
(`--foljit`), and the prop family keeps its single flat colour per prop type.

**Your call, whenever:** whether it is worth rebuilding the instanced prop meshes (trunks, rocks) with a
colour array and switching those layers onto the vertex-colour material to get per-instance variation on
props. No draw calls change, but it is a mesh-build change per layer, so it deserves its own attribution
row rather than being folded into this one.

## Row 4 - roughness variation is the last item of checklist row 5 I have not priced

`docs/evidence/polish/art-checklist.md` row 5 lists "roughness variation" alongside the wrap and gradient
terms. Every shaded surface here ships `roughness = 1.0`, which is why nothing has a specular sheen; a
variation would be a material property, so it is cheap to switch and cheap to price, but it is a different
look question from the wrap (it changes how the sun reads on wet rock and roofs, not how shadow ends on a
form), so it is not folded into row 4's table.

**Done instead:** logged here, and row 4's table prices wrap and gradient only.

**Your call, whenever:** name which surfaces should stop being perfectly matte, or say the matte look is the
look and I will mark that half of row 5 met-by-decision with your word for it.