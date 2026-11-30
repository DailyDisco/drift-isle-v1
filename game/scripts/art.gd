class_name Art
extends RefCounted
## Shared flat-shaded material and primitive helpers. Keeps the whole island in a
## small set of reused materials so mobile batching stays cheap.

static var _mats := {}

# Pillar 2's rim light (docs/ART-DIRECTION.md), as a material property instead of a shader. The
# engine's rim term is a Fresnel edge coloured by the light that casts it, so the warm sun draws a
# warm edge and the moon a cool one with nothing new tracked per hour. Every shaded surface here is
# one of these cached StandardMaterial3Ds, so one call over the cache rims the whole island.
# Two surfaces are deliberately outside it: emissive props (lamps, windows, the beacon) are already
# their own light and an edge on them reads as a halo, and the terrain is never rimmed - it is
# vertex-lit, and a Fresnel edge on a grazing plane sits exactly at the waterline angle that the
# Phase 1 dip measurements keep landing on (docs/POLISH-REPORT.md).
const RIM_SIZE := 1.8
const RIM_TINT := 0.55
static var rim_on := true


static func set_rim(on: bool) -> void:
	rim_on = on
	for m in _mats.values():
		_apply_rim(m)


static func _apply_rim(m: StandardMaterial3D) -> void:
	m.rim_enabled = rim_on and not m.emission_enabled
	if m.rim_enabled:
		m.rim = RIM_SIZE
		m.rim_tint = RIM_TINT


# Pillar 3 / Phase 2 row 4 (docs/POLISH-BRIEF.md "a storybook material: wrap lighting"). The engine
# ships wrap lighting as a diffuse model, not a shader: `diffuse_mode = DIFFUSE_LAMBERT_WRAP` slides the
# terminator around the form instead of cutting it at 90 degrees, which is what makes a flat-shaded blob
# read as round. It costs no draws and no extra pass, so it is worth pricing per family, and it is
# switched per family rather than globally because the three families are three different materials and
# the brief asks for attribution per family:
#   - `_vc` (`Art.vc_mat()`): the terrain mesh plus the instanced layers that use it. The largest
#     surface in frame, so the most expensive place to re-light.
#   - `_mats` (the cached `Art.mat()` set): every hand-placed prop, and the instanced trunks and rocks.
#   - the canopy family is a ShaderMaterial and is NOT in either list; see FOLIAGE_SHADER in world.gd.
# Emissive props stay outside it, the same exclusion as the rim: their shaded side is already supposed
# to be dark, and wrapping it lifts the glow's own base without helping the read.
# Probed off the engine (`ClassDB.class_get_integer_constant_list("StandardMaterial3D")`), because the
# GDScript name is not the enum hint's wording: DIFFUSE_BURLEY / DIFFUSE_LAMBERT / DIFFUSE_LAMBERT_WRAP /
# DIFFUSE_TOON. `BaseMaterial3D.DIFFUSE_*` would be the qualified spelling used by the other enums above.
const WRAP_DIFFUSE := 2      # BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
const BASE_DIFFUSE := 0      # BaseMaterial3D.DIFFUSE_BURLEY, the shipped default
static var wrap_terrain := false
static var wrap_props := false


static func set_wrap_terrain(on: bool) -> void:
	wrap_terrain = on
	if _vc != null:
		_apply_wrap(_vc, true)


static func set_wrap_props(on: bool) -> void:
	wrap_props = on
	for m in _mats.values():
		_apply_wrap(m, false)


static func _apply_wrap(m: StandardMaterial3D, is_terrain: bool) -> void:
	var want := (wrap_terrain if is_terrain else (wrap_props and not m.emission_enabled))
	m.diffuse_mode = WRAP_DIFFUSE if want else BASE_DIFFUSE


# M14c rank 3, materials: one shared 128x128 paper-grain texture and a roughness that
# varies 0.65 to 0.90 across the cached set. The flat 1.0 roughness was part of why every
# prop read as injection-moulded plastic under the same light; GRAPHICS-1.0 names the grain
# and the roughness band, and both ride inside Art.mat so every existing call site gets them
# without touching a scene. Emissive props and translucent props are skipped: the grain on a
# lamp or a water-alpha prop would read as dirt, not paper. The texture is generated, not
# imported (no external asset packs, per the standing rules), one allocation for the island.
static var _grain: ImageTexture


static func grain() -> ImageTexture:
	if _grain != null:
		return _grain
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	# A value noise at two octaves, kept inside a narrow band so the grain breaks flatness
	# without ever reading as a pattern at gameplay distance.
	for y in n:
		for x in n:
			var a := _hash2(x, y)
			var b := _hash2(int(x * 0.5), int(y * 0.5))
			var v := 0.93 + 0.07 * (a * 0.6 + b * 0.4)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	# ImageTexture has no repeat flag of its own (probed against the engine: create_from_image
	# takes one argument); tiling is a per-material property, and every consumer below sets
	# texture_repeat alongside texture_albedo.
	_grain = ImageTexture.create_from_image(img)
	return _grain


static func _hash2(x: int, y: int) -> float:
	var h := float((x * 73856093) ^ (y * 19349663))
	var v := sin(h) * 43758.5453123
	return v - floor(v)


# Deterministic 0.65..0.90 roughness per colour, so two boxes of the same wood share one
# material and one roughness, and the roughness never changes the cache key.
static func _rough_for(col: Color) -> float:
	var w := sin(col.r * 12.9898 + col.g * 78.233 + col.b * 37.719) * 43758.5453
	return 0.65 + 0.25 * (w - floor(w))


static func mat(col: Color, emis: float = 0.0, emis_col: Color = Color(1.0, 0.9, 0.6), alpha: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%s|%.2f" % [col.to_html(true), emis, emis_col.to_html(true), alpha]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	m.roughness = 1.0
	m.metallic = 0.0
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emis <= 0.0 and alpha >= 1.0:
		m.roughness = _rough_for(col)
		m.albedo_texture = grain()
		m.texture_repeat = true   # probed: 4.7.2 exposes this as a bool, not the old enum
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = emis_col
		m.emission_energy_multiplier = emis
	_apply_rim(m)
	_apply_wrap(m, false)   # the switch is parsed before the island is built, so most materials
	_mats[key] = m          # reach here with the flag already set and the cache loop already run
	return m


# The vertex-AO twin of mat(): same grain and roughness band, plus vertex colours as albedo,
# so a hero mesh can carry a baked contact-darkening at its base without a second pass.
# A separate cache: vertex-colour-on is a material state, not a property a plain prop wants.
static var _ao_mats := {}


static func ao_mat(col: Color) -> StandardMaterial3D:
	var key := col.to_html(true)
	if _ao_mats.has(key):
		return _ao_mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = col
	m.roughness = _rough_for(col)
	m.metallic = 0.0
	m.albedo_texture = grain()
	m.texture_repeat = true   # probed: 4.7.2 exposes this as a bool, not the old enum
	_apply_rim(m)
	_apply_wrap(m, false)
	_ao_mats[key] = m
	return m


static func vc_mat() -> StandardMaterial3D:
	return _vc


static var _vc: StandardMaterial3D


static func init_vc() -> void:
	_vc = StandardMaterial3D.new()
	_vc.vertex_color_use_as_albedo = true
	_vc.cull_mode = BaseMaterial3D.CULL_DISABLED
	_vc.roughness = 1.0
	_apply_wrap(_vc, true)


static func box(sx: float, sy: float, sz: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(sx, sy, sz)
	return m


static func cyl(r_top: float, r_bottom: float, h: float, seg: int = 10) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bottom
	m.height = h
	m.radial_segments = seg
	m.rings = 1
	return m


static func cone(r: float, h: float, seg: int = 8) -> CylinderMesh:
	return cyl(0.02, r, h, seg)


static func sph(r: float, seg: int = 8, rings: int = 5) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = seg
	m.rings = rings
	return m


## M14c rank 3: bake vertex-colour AO into one primitive. GRAPHICS-1.0 asks for AO "under
## eaves, bases and seams" without a second shadow pass, and a vertex gradient is the only
## way to get it for free: the darkening rides the mesh, so the draw call and the shadow
## budget are untouched. The ramp is over the mesh's LOCAL y inside the caller's own
## height window, so the same call reads as "base dark, top clean" on a tower or a wall.
## PrimitiveMesh surfaces are immutable, so the AO copy is a fresh ArrayMesh, one per
## hero shape; a caller that places the same tower twice shares the ArrayMesh, never copies it.
static func ao_mesh(mesh: Mesh, h0: float, h1: float, dark: float = 0.62) -> ArrayMesh:
	var out := ArrayMesh.new()
	var src := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var cols := PackedColorArray()
	var span := maxf(h1 - h0, 0.001)
	for v in verts:
		var k := clampf((v.y - h0) / span, 0.0, 1.0)
		# Smoothstep by hand: the foot of the form carries the full dark, the head none.
		var t := k * k * (3.0 - 2.0 * k)
		var a := lerpf(dark, 1.0, t)
		cols.append(Color(a, a, a, 1.0))
	var arrays := src.duplicate()
	arrays[Mesh.ARRAY_COLOR] = cols
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## The mesh_node twin that takes an AO-baked primitive and its Art.ao_mat colour.
static func ao_node(mesh: Mesh, col: Color, xform: Transform3D, parent: Node,
		h0: float, h1: float, shadows: bool = true, dark: float = 0.62) -> MeshInstance3D:
	return mesh_node(ao_mesh(mesh, h0, h1, dark), ao_mat(col), xform, parent, shadows)


static func mesh_node(mesh: Mesh, material: Material, xform: Transform3D, parent: Node, shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.transform = xform
	mi.cast_shadow = MeshInstance3D.SHADOW_CASTING_SETTING_ON if shadows else MeshInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func xform(origin: Vector3, rot_y: float = 0.0, scale_v: float = 1.0, tilt: Vector3 = Vector3.ZERO) -> Transform3D:
	var b := Basis(Vector3.UP, rot_y)
	if tilt != Vector3.ZERO:
		b = Basis.from_euler(tilt) * b
	b = b.scaled(Vector3(scale_v, scale_v, scale_v))
	return Transform3D(b, origin)