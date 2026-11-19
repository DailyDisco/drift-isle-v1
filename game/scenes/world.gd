extends Node3D
## Drift Isle: the whole island is assembled procedurally at load from a fixed
## seed, so saves only need: found ids, fog mask, player position, clock.

const TREE_COUNT := 150
const ROCK_COUNT := 90
const TUFT_COUNT := 420
const FLOWER_COUNT := 150

const WATER_SHADER := "
shader_type spatial;
render_mode blend_mix, cull_back;
uniform float t = 0.0;
void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	VERTEX.y += sin((wp.x + t * 1.3) * 0.35) * 0.16 + cos((wp.z - t) * 0.28) * 0.14;
}
void fragment() {
	ALBEDO = vec3(0.10, 0.34, 0.46);
	ROUGHNESS = 0.25;
	METALLIC = 0.0;
	ALPHA = 0.62;
	EMISSION = vec3(0.015, 0.05, 0.07);
}
"

var player: CharacterBody3D
var rig: Node3D
var ui: CanvasLayer
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var env: Environment
var water_mat: ShaderMaterial
var blades: Node3D
var fireflies: GPUParticles3D
var beam_pivot: Node3D
var beam: SpotLight3D
var anchors := {}
var crystals := {}
var spinners := []
var lamps := []
var creature_nodes := []
var chime_player: AudioStreamPlayer
var world_time := 0.0
var day := 1

var _rng := RandomNumberGenerator.new()
var _stamp_t := 0.0
var _prev_frac := 0.0
var _perf_t := 0.0
var _shot_at := -1.0
var _done := false
var _shot_done := false


func _ready() -> void:
	Art.init_vc()
	_rng.seed = Island.SEED
	Atlas.ensure()
	_build_env()
	_build_content()
	_build_terrain()
	_build_water()
	_build_structures()
	_build_props()
	_build_fireflies()
	_build_creatures()
	_build_player()
	_build_ui()
	_build_audio()
	SaveService.game = self
	var loaded := SaveService.load_game()
	if loaded:
		for id in SaveService.found:
			if crystals.has(id):
				crystals[id].visible = false
		if SaveService.found_count() > 0:
			ui.show_toast("Welcome back to Drift Isle.")
	ui.set_base_map(_make_base_map())
	ui.set_fog(Atlas.texture)
	ui.set_counter(SaveService.found_count(), SaveService.total_count())
	var ua := OS.get_cmdline_user_args()
	if ua.has("--shot"):
		_shot_at = 6.0
	var hi := ua.find("--hour")
	if hi >= 0 and hi + 1 < ua.size():
		world_time = (float(ua[hi + 1]) - 8.0) / 24.0 * Island.DAY_SECONDS
		if world_time < 0.0:
			world_time += Island.DAY_SECONDS
	var ai := ua.find("--at")
	if ai >= 0 and ai + 2 < ua.size():
		var tp := Island.snap_to_land(float(ua[ai + 1]), float(ua[ai + 2]), 1.6, 26.0)
		if not is_inf(tp.x):
			player.global_position = tp + Vector3(0, 0.4, 0)
	if OS.get_cmdline_user_args().has("--aerial"):
		var c := Camera3D.new()
		add_child(c)
		c.global_position = Vector3(180.0, 190.0, 230.0)
		c.look_at(Vector3(0.0, 6.0, 0.0), Vector3.UP)
		c.fov = 60.0
		c.current = true
	print("WORLD READY found=%d total=%d loaded=%s player=%s" % [SaveService.found_count(), SaveService.total_count(), str(loaded), str(player.global_position)])
	var terr := get_node_or_null("terrain")
	if terr != null:
		print("TERRAIN aabb=%s surf=%d" % [str(terr.mesh.get_aabb()), terr.mesh.get_surface_count()])


# ---------------------------------------------------------------- env

func _build_env() -> void:
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_BG
	env.ambient_light_energy = 0.7
	env.fog_enabled = true
	env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_angular_distance = 5.0
	add_child(sun)


# ---------------------------------------------------------------- terrain

func _terrain_color(h: float, s: float) -> Color:
	if h < -0.4:
		return Color(0.13, 0.30, 0.38)
	if h < 1.5:
		return Color(0.87, 0.79, 0.58)
	if s > 0.8 or h > 16.0:
		return Color(0.48, 0.46, 0.45)
	if h > 19.0:
		return Color(0.90, 0.92, 0.95)
	return Color(0.34, 0.52, 0.27).lerp(Color(0.23, 0.40, 0.23), clampf((h - 1.5) / 14.0, 0.0, 1.0))


func _build_terrain() -> void:
	var res := 110
	var step := Island.SIZE / float(res)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in res:
		for j in res:
			var x0 := -Island.HALF + float(j) * step
			var z0 := -Island.HALF + float(i) * step
			var pts := [
				Vector3(x0, Island.height(x0, z0), z0),
				Vector3(x0 + step, Island.height(x0 + step, z0), z0),
				Vector3(x0 + step, Island.height(x0 + step, z0 + step), z0 + step),
				Vector3(x0, Island.height(x0, z0 + step), z0 + step),
			]
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = pts[tri[0]]
				var b: Vector3 = pts[tri[1]]
				var c: Vector3 = pts[tri[2]]
				var n := (b - a).cross(c - a).normalized()
				if n.y < 0.0:
					n = -n
				for p in [a, b, c]:
					st.set_color(_terrain_color(p.y, Island.slope(p.x, p.z)))
					st.set_normal(n)
					st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.name = "terrain"
	mi.mesh = st.commit()
	mi.material_override = Art.vc_mat()
	add_child(mi)

	var sb := StaticBody3D.new()
	sb.collision_layer = 3
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	var n := 341
	hm.map_width = n
	hm.map_depth = n
	var data := PackedFloat32Array()
	data.resize(n * n)
	for iz in n:
		for ix in n:
			data[iz * n + ix] = Island.height(-Island.HALF + float(ix), -Island.HALF + float(iz))
	hm.map_data = data
	cs.shape = hm
	sb.add_child(cs)
	add_child(sb)


func _build_water() -> void:
	var pm := PlaneMesh.new()
	pm.size = Vector2(4000, 4000)
	pm.subdivide_width = 48
	pm.subdivide_depth = 48
	var sh := Shader.new()
	sh.code = WATER_SHADER
	water_mat = ShaderMaterial.new()
	water_mat.shader = sh
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = water_mat
	add_child(mi)


# ---------------------------------------------------------------- content

func _near_anchor(x: float, z: float, d: float) -> bool:
	for id in anchors:
		var a: Vector3 = anchors[id]
		if Vector2(x - a.x, z - a.z).length() < d:
			return true
	return Vector2(x - 88.0, z - 74.0).length() < 16.0   # spawn clearing


func _build_content() -> void:
	for e in Island.DISCOVERABLES:
		var p := Island.snap_to_land(float(e.x), float(e.z), 1.6, 24.0)
		if is_inf(p.x):
			p = Vector3(80.0, Island.height(80.0, 80.0), 80.0)
		anchors[e.id] = p
		if e.cat == "Creatures":
			continue
		var marker := Node3D.new()
		marker.position = p
		marker.set_meta("y0", p.y)
		marker.set_meta("ph", _rng.randf() * TAU)
		var crystal_basis := Basis(Vector3.UP, 0.78) * Basis(Vector3.RIGHT, 0.62)
		Art.mesh_node(Art.box(0.44, 0.44, 0.44),
			Art.mat(Color(1.0, 0.95, 0.65), 2.4, Color(1.0, 0.85, 0.4)),
			Transform3D(crystal_basis, Vector3(0, 0.78, 0)), marker)
		Art.mesh_node(Art.cyl(0.3, 0.3, 5.0, 6),
			Art.mat(Color(1.0, 0.97, 0.75), 0.9, Color(1.0, 0.9, 0.5), 0.16),
			Transform3D(Basis.IDENTITY, Vector3(0, 2.5, 0)), marker, false)
		var area := Area3D.new()
		var cs := CollisionShape3D.new()
		var sh := SphereShape3D.new()
		sh.radius = clampf(float(e.r), 2.6, 48.0)
		cs.shape = sh
		cs.position = Vector3(0, 1.0, 0)
		area.add_child(cs)
		area.body_entered.connect(_on_content_body.bind(e.id))
		marker.add_child(area)
		add_child(marker)
		crystals[e.id] = marker
		spinners.append(marker)


func _on_content_body(body: Node3D, id: String) -> void:
	if body != player:
		return
	if not SaveService.mark_found(id):
		return
	if crystals.has(id):
		crystals[id].visible = false
	Atlas.stamp_landmark(anchors[id].x, anchors[id].z, Color(0.85, 0.32, 0.2, 1.0))
	ui.hide_hint()
	for e in Island.DISCOVERABLES:
		if e.id == id:
			ui.show_toast("Found: " + String(e.name))
	if chime_player != null:
		chime_player.play()
	ui.set_counter(SaveService.found_count(), SaveService.total_count())
	_check_done()


func _check_done() -> void:
	if _done or SaveService.found_count() < SaveService.total_count():
		return
	_done = true
	beam.light_energy = 6.0
	ui.show_completion()
	ui.show_toast("The atlas is finished. The lamp is lit again.")


# ---------------------------------------------------------------- structures

func _build_structures() -> void:
	_build_lighthouse(anchors.lighthouse)
	_build_hut(anchors.hut)
	_build_windmill(anchors.windmill)
	_build_stones(anchors.stones)
	_build_dock(anchors.dock)
	_build_wreck(anchors.wreck)


func _build_lighthouse(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	Art.mesh_node(Art.cyl(4.4, 5.2, 2.4, 12), Art.mat(Color(0.50, 0.48, 0.46)), Art.xform(Vector3(0, 1.0, 0)), n)
	Art.mesh_node(Art.cyl(2.2, 2.9, 15.0, 12), Art.mat(Color(0.93, 0.92, 0.88)), Art.xform(Vector3(0, 9.6, 0)), n)
	Art.mesh_node(Art.cyl(2.5, 2.5, 1.6, 12), Art.mat(Color(0.72, 0.25, 0.20)), Art.xform(Vector3(0, 12.4, 0)), n)
	Art.mesh_node(Art.cyl(3.2, 3.2, 0.4, 12), Art.mat(Color(0.35, 0.32, 0.30)), Art.xform(Vector3(0, 17.3, 0)), n)
	Art.mesh_node(Art.box(2.8, 2.4, 2.8), Art.mat(Color(1.0, 0.9, 0.6), 1.5, Color(1.0, 0.85, 0.5)), Art.xform(Vector3(0, 18.7, 0)), n)
	Art.mesh_node(Art.cone(2.5, 1.8, 8), Art.mat(Color(0.55, 0.25, 0.18)), Art.xform(Vector3(0, 20.8, 0)), n)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 18.7, 0)
	lamp.omni_range = 36.0
	lamp.light_color = Color(1.0, 0.85, 0.55)
	n.add_child(lamp)
	lamps.append(lamp)
	beam_pivot = Node3D.new()
	beam_pivot.position = Vector3(0, 18.7, 0)
	n.add_child(beam_pivot)
	beam = SpotLight3D.new()
	beam.rotation_degrees.x = -6.0
	beam.spot_range = 110.0
	beam.spot_angle = 10.0
	beam.light_energy = 0.0
	beam.light_color = Color(1.0, 0.9, 0.6)
	beam.shadow_enabled = false
	beam_pivot.add_child(beam)


func _build_hut(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotate_y(0.6)
	add_child(n)
	Art.mesh_node(Art.box(6.0, 3.0, 4.6), Art.mat(Color(0.62, 0.46, 0.30)), Art.xform(Vector3(0, 1.5, 0)), n)
	Art.mesh_node(Art.box(4.6, 0.22, 3.4), Art.mat(Color(0.48, 0.30, 0.20)),
		Transform3D(Basis(Vector3.UP, 1.5708) * Basis(Vector3.RIGHT, 0.62), Vector3(-1.35, 3.6, 0)), n)
	Art.mesh_node(Art.box(4.6, 0.22, 3.4), Art.mat(Color(0.48, 0.30, 0.20)),
		Transform3D(Basis(Vector3.UP, 1.5708) * Basis(Vector3.RIGHT, -0.62), Vector3(1.35, 3.6, 0)), n)
	Art.mesh_node(Art.box(1.2, 2.2, 0.16), Art.mat(Color(0.35, 0.22, 0.14)), Art.xform(Vector3(0, 1.1, 2.38)), n)
	Art.mesh_node(Art.box(1.0, 0.9, 0.16), Art.mat(Color(1.0, 0.85, 0.5), 1.4, Color(1.0, 0.8, 0.45)), Art.xform(Vector3(1.8, 1.8, 2.38)), n)
	Art.mesh_node(Art.box(0.7, 1.6, 0.7), Art.mat(Color(0.5, 0.47, 0.45)), Art.xform(Vector3(-1.9, 4.0, -1.0)), n)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.0, 0)
	lamp.omni_range = 10.0
	lamp.light_color = Color(1.0, 0.75, 0.45)
	n.add_child(lamp)
	lamps.append(lamp)


func _build_windmill(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	Art.mesh_node(Art.cyl(1.3, 2.0, 9.0, 10), Art.mat(Color(0.85, 0.80, 0.72)), Art.xform(Vector3(0, 4.5, 0)), n)
	Art.mesh_node(Art.cone(1.7, 1.6, 10), Art.mat(Color(0.55, 0.25, 0.18)), Art.xform(Vector3(0, 9.8, 0)), n)
	blades = Node3D.new()
	blades.position = Vector3(0, 7.4, 2.1)
	n.add_child(blades)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = float(i) * PI / 2.0
		blades.add_child(arm)
		Art.mesh_node(Art.box(0.5, 5.2, 0.16), Art.mat(Color(0.9, 0.87, 0.8)),
			Transform3D(Basis.IDENTITY, Vector3(0, 2.9, 0)), arm)


func _build_stones(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	for i in 5:
		var a := float(i) * TAU / 5.0
		Art.mesh_node(Art.box(1.3, 3.8, 1.3), Art.mat(Color(0.55, 0.53, 0.52)),
			Art.xform(Vector3(cos(a) * 5.0, 1.7, sin(a) * 5.0), a, 1.0, Vector3(0.1 * sin(a), 0.0, 0.1 * cos(a))), n)


func _build_dock(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	add_child(n)
	var dir := Vector3(at.x, 0.0, at.z).normalized()
	n.look_at(at + dir * 10.0, Vector3.UP)
	Art.mesh_node(Art.box(2.4, 0.3, 20.0), Art.mat(Color(0.60, 0.45, 0.30)), Art.xform(Vector3(0, 1.0, -10.0)), n)
	for i in 5:
		Art.mesh_node(Art.box(0.3, 2.2, 0.3), Art.mat(Color(0.45, 0.34, 0.24)),
			Art.xform(Vector3(0.9 if i % 2 == 0 else -0.9, -0.1, -2.0 - float(i) * 4.0)), n)
	var boat := Node3D.new()
	boat.position = Vector3(2.4, 0.5, -11.0)
	boat.rotate_y(0.4)
	n.add_child(boat)
	Art.mesh_node(Art.box(1.7, 0.8, 4.2), Art.mat(Color(0.75, 0.35, 0.25)), Transform3D(Basis.IDENTITY, Vector3.ZERO), boat)
	Art.mesh_node(Art.cyl(0.07, 0.09, 2.6, 6), Art.mat(Color(0.85, 0.82, 0.75)), Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), boat)


func _build_wreck(at: Vector3) -> void:
	var n := Node3D.new()
	n.position = at
	n.rotate_y(2.1)
	add_child(n)
	Art.mesh_node(Art.box(3.0, 2.6, 8.5), Art.mat(Color(0.47, 0.36, 0.27)),
		Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3(0, 0.5, 0)), n)
	Art.mesh_node(Art.cyl(0.12, 0.15, 4.2, 6), Art.mat(Color(0.55, 0.45, 0.35)),
		Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(0, 2.6, 1.4)), n)


# ---------------------------------------------------------------- props

func _scatter_spots(count: int, hmin: float, hmax: float, smax: float, keep: float) -> Array:
	var spots: Array = []
	var tries := 0
	while spots.size() < count and tries < count * 60:
		tries += 1
		var x := _rng.randf_range(-150.0, 150.0)
		var z := _rng.randf_range(-150.0, 150.0)
		var h := Island.height(x, z)
		if h < hmin or h > hmax:
			continue
		if Island.slope(x, z) > smax:
			continue
		if keep > 0.0 and _near_anchor(x, z, keep):
			continue
		spots.append({pos = Vector3(x, h, z), s = _rng.randf_range(0.75, 1.5), yaw = _rng.randf() * TAU})
	return spots


func _multi_mesh(mesh: Mesh, mat: Material, spots: Array, y_add: float, shadows: bool) -> void:
	if spots.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		var d: Dictionary = spots[i]
		var b := Basis(Vector3.UP, float(d.yaw)).scaled(Vector3(d.s, d.s, d.s))
		mm.set_instance_transform(i, Transform3D(b, Vector3(d.pos) + Vector3(0, y_add * float(d.s), 0)))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = MeshInstance3D.SHADOW_CASTING_SETTING_ON if shadows else MeshInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_props() -> void:
	var trees := _scatter_spots(TREE_COUNT, 3.0, 13.5, 0.55, 14.0)
	_multi_mesh(Art.cyl(0.22, 0.34, 2.4, 6), Art.mat(Color(0.36, 0.25, 0.17)), trees, 1.2, true)
	var mats := [Color(0.13, 0.33, 0.19), Color(0.19, 0.42, 0.22), Color(0.42, 0.33, 0.13)]
	for v in 3:
		var sub: Array = []
		for i in trees.size():
			if i % 3 == v:
				sub.append(trees[i])
		_multi_mesh(Art.cone(2.1, 3.8, 7), Art.mat(mats[v]), sub, 4.2, true)
	_multi_mesh(Art.sph(0.6, 5, 3), Art.mat(Color(0.50, 0.48, 0.47)), _scatter_spots(ROCK_COUNT, 1.4, 16.0, 0.95, 5.0), 0.25, false)
	_multi_mesh(Art.cone(0.17, 0.6, 5), Art.mat(Color(0.36, 0.56, 0.30)), _scatter_spots(TUFT_COUNT, 2.0, 14.0, 0.85, 2.0), 0.25, false)
	var flower_cols := [Color(0.85, 0.30, 0.32), Color(0.95, 0.85, 0.35), Color(0.92, 0.92, 0.95)]
	for v in 3:
		var sub: Array = []
		var fs := _scatter_spots(int(FLOWER_COUNT / 3.0), 2.0, 10.0, 0.6, 2.0)
		for i in fs.size():
			sub.append(fs[i])
		_multi_mesh(Art.sph(0.09, 6, 3), Art.mat(flower_cols[v]), sub, 0.42, false)


func _build_fireflies() -> void:
	fireflies = GPUParticles3D.new()
	fireflies.amount = 70
	fireflies.lifetime = 6.0
	fireflies.emitting = false
	fireflies.position = Vector3(-45.0, 4.0, -30.0)
	fireflies.visibility_aabb = AABB(Vector3(-55, -8, -55), Vector3(110, 18, 110))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.13, 0.13)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.95, 0.55)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.88, 0.45)
	fm.emission_energy_multiplier = 4.0
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.albedo_color.a = 0.95
	quad.material = fm
	fireflies.draw_pass_1 = quad
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(35, 3, 35)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.5
	pm.scale_min = 0.4
	pm.scale_max = 1.1
	fireflies.process_material = pm
	add_child(fireflies)


# ---------------------------------------------------------------- creatures

func _build_creatures() -> void:
	var cols := {"rabbit_ash": Color(0.62, 0.60, 0.58), "rabbit_moss": Color(0.55, 0.68, 0.48), "rabbit_pip": Color(0.80, 0.70, 0.52)}
	for e in Island.DISCOVERABLES:
		if e.cat != "Creatures":
			continue
		var p: Vector3 = anchors[e.id]
		var n := Node3D.new()
		n.position = p
		add_child(n)
		var col: Color = cols.get(e.id, Color(0.7, 0.7, 0.7))
		Art.mesh_node(Art.sph(0.3, 7, 4), Art.mat(col),
			Transform3D(Basis.IDENTITY.scaled(Vector3(1.0, 0.9, 1.35)), Vector3(0, 0.42, -0.05)), n)
		Art.mesh_node(Art.sph(0.19, 7, 4), Art.mat(col), Transform3D(Basis.IDENTITY, Vector3(0, 0.74, 0.3)), n)
		Art.mesh_node(Art.box(0.07, 0.3, 0.06), Art.mat(col), Transform3D(Basis.IDENTITY, Vector3(-0.08, 1.0, 0.28)), n)
		Art.mesh_node(Art.box(0.07, 0.3, 0.06), Art.mat(col), Transform3D(Basis.IDENTITY, Vector3(0.08, 1.0, 0.28)), n)
		creature_nodes.append({node = n, center = p, phase = _rng.randf() * TAU, id = e.id})


# ---------------------------------------------------------------- player / camera / ui / audio

func _build_player() -> void:
	player = preload("res://scripts/player.gd").new()
	add_child(player)
	var spawn := Island.snap_to_land(104.0, 88.0, 2.0, 5.0)
	player.global_position = spawn + Vector3(0, 0.4, 0)
	rig = preload("res://scripts/camera_rig.gd").new()
	add_child(rig)


func _build_ui() -> void:
	ui = preload("res://scripts/ui_layer.gd").new()
	add_child(ui)
	ui.setup(self)
	EventBus.toast.connect(ui.show_toast)


func _build_audio() -> void:
	for spec in [["res://audio/ocean.wav", -13.0], ["res://audio/wind.wav", -18.0], ["res://audio/pad.wav", -21.0]]:
		if not ResourceLoader.exists(spec[0]):
			push_warning("missing audio: " + spec[0])
			continue
		var w := load(spec[0]) as AudioStreamWAV
		if w == null:
			continue
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		var p := AudioStreamPlayer.new()
		p.stream = w
		p.volume_db = spec[1]
		add_child(p)
		p.play(_rng.randf() * 2.0)
	if ResourceLoader.exists("res://audio/chime.wav"):
		chime_player = AudioStreamPlayer.new()
		chime_player.stream = load("res://audio/chime.wav")
		chime_player.volume_db = -8.0
		add_child(chime_player)


# ---------------------------------------------------------------- base map

func _make_base_map() -> Image:
	var img := Image.create(Island.MAP_SIZE, Island.MAP_SIZE, false, Image.FORMAT_RGB8)
	var paper := Color(0.93, 0.87, 0.72)
	for py in Island.MAP_SIZE:
		for px in Island.MAP_SIZE:
			var x := -Island.HALF + (float(px) + 0.5) / float(Island.MAP_SIZE) * Island.SIZE
			var z := -Island.HALF + (float(py) + 0.5) / float(Island.MAP_SIZE) * Island.SIZE
			var h := Island.height(x, z)
			var c := _terrain_color(h, Island.slope(x, z))
			var dh := Island.height(x - 4.0, z - 4.0) - Island.height(x + 4.0, z + 4.0)
			var shade := clampf(1.0 + dh * 0.05, 0.72, 1.28)
			c = Color(clampf(c.r * shade, 0.0, 1.0), clampf(c.g * shade, 0.0, 1.0), clampf(c.b * shade, 0.0, 1.0))
			img.set_pixel(px, py, c.lerp(paper, 0.22))
	return img


# ---------------------------------------------------------------- per-frame

func _process(delta: float) -> void:
	world_time += delta
	water_mat.set_shader_parameter("t", world_time)
	if blades != null:
		blades.rotate_z(1.1 * delta)
	for s in spinners:
		if s.visible:
			s.rotate_y(1.4 * delta)
			s.position.y = float(s.get_meta("y0")) + 0.14 * sin(world_time * 2.0 + float(s.get_meta("ph")))
	_update_daylight()
	player.in_water = player.global_position.y < 0.35
	player.cam_yaw = rig.get_yaw()
	rig.target = player.global_position

	# Rabbits wander; proximity discovers them.
	for c in creature_nodes:
		var t2 := world_time * 0.22 + float(c.phase)
		var want: Vector3 = c.center + Vector3(cos(t2), 0.0, sin(t2 * 1.3)) * 9.0
		if Island.height(want.x, want.z) < 1.0:
			want = c.center
		var node: Node3D = c.node
		var np := node.position.lerp(want, 1.2 * delta)
		np.y = maxf(Island.height(np.x, np.z), 0.0) + 0.02
		node.position = np
		if not SaveService.is_found(String(c.id)) and player.global_position.distance_to(np) < 3.0:
			_on_content_body(player, String(c.id))

	# The map fills by walking.
	_stamp_t -= delta
	if _stamp_t <= 0.0:
		_stamp_t = 0.15
		Atlas.reveal_world(player.global_position.x, player.global_position.z, 26.0)

	if _done and beam_pivot != null:
		beam_pivot.rotate_y(0.5 * delta)

	# Dev: --shot captures one frame after load; PERF lines feed device benchmarks.
	if _shot_at > 0.0:
		_shot_at -= delta
		if _shot_at <= 0.0:
			_take_shot()
	_perf_t += delta
	if _perf_t >= 2.0:
		_perf_t = 0.0
		var pp := player.global_position
		print("PERF fps=%d draw=%d prim=%d vram=%.1f found=%d pos=%.0f,%.0f,%.0f" % [
			Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			SaveService.found_count(), pp.x, pp.y, pp.z,
		])


func _take_shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null:
		print("SHOTFAIL no image")
		return
	var path := ProjectSettings.globalize_path("user://shot.png")
	var err := img.save_png(path)
	print("SHOTSAVED %s err=%d" % [path, err])


func _update_daylight() -> void:
	var frac := fmod(world_time, Island.DAY_SECONDS) / Island.DAY_SECONDS
	if frac < _prev_frac:
		day += 1
		SaveService.request_save()
	_prev_frac = frac
	var hour := 8.0 + frac * 24.0
	var elev := sin(TAU * (hour - 6.0) / 24.0)
	var day_k := clampf((elev + 0.10) / 0.35, 0.0, 1.0)

	sun.rotation_degrees = Vector3(-rad_to_deg(asin(clampf(elev, -1.0, 1.0))), 30.0 - 60.0 * frac, 0.0)
	sun.light_energy = lerpf(0.22, 1.2, day_k)
	sun.light_color = Color(0.55, 0.68, 1.0).lerp(Color(1.0, 0.98, 0.94), day_k)

	var top := Color(0.02, 0.04, 0.10).lerp(Color(0.33, 0.56, 0.85), day_k)
	var horiz := Color(0.05, 0.07, 0.14).lerp(Color(0.82, 0.88, 0.94), day_k)
	var sunset := clampf(1.0 - absf(elev - 0.10) / 0.20, 0.0, 1.0)
	horiz = horiz.lerp(Color(0.98, 0.55, 0.32), sunset * 0.65)
	sun.light_color = sun.light_color.lerp(Color(1.0, 0.62, 0.40), clampf(sunset * 0.85, 0.0, 1.0))
	sky_mat.sky_top_color = top
	sky_mat.sky_horizon_color = horiz
	sky_mat.ground_bottom_color = horiz.darkened(0.4)
	sky_mat.ground_horizon_color = horiz
	env.fog_light_color = horiz
	env.fog_density = lerpf(0.0035, 0.0006, day_k)
	env.ambient_light_energy = lerpf(0.55, 0.9, day_k)
	for L in lamps:
		L.light_energy = lerpf(1.8, 0.0, day_k)
	if fireflies != null:
		fireflies.emitting = day_k < 0.35
	ui.set_clock(day, hour)


func _unhandled_input(ev: InputEvent) -> void:
	if OS.has_feature("editor") and ev is InputEventKey and ev.pressed and ev.keycode == KEY_F5:
		SaveService.save_now()
		print("SAVED")


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		SaveService.save_now()