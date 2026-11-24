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
	if emis > 0.0:
		m.emission_enabled = true
		m.emission = emis_col
		m.emission_energy_multiplier = emis
	_apply_rim(m)
	_mats[key] = m
	return m


static func vc_mat() -> StandardMaterial3D:
	return _vc


static var _vc: StandardMaterial3D


static func init_vc() -> void:
	_vc = StandardMaterial3D.new()
	_vc.vertex_color_use_as_albedo = true
	_vc.cull_mode = BaseMaterial3D.CULL_DISABLED
	_vc.roughness = 1.0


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