extends CanvasLayer
## Touch-first HUD: floating joystick (left half), camera drag (right half), JUMP,
## live atlas preview + full map, journal, clock, toasts. Built entirely in code.

const JOY_BASE := 78.0
var joy_r := JOY_BASE        # JOY_BASE scaled by the joystick size setting

# M10b HUD language: the journal's own parchment, dark-brown ink, brown keyline. No
# near-black plates anywhere on the shipped HUD; --hudclassic keeps the pre-M10b dark
# family byte-for-byte for scripts/prim_ab.sh attribution rows.
const HUD_PARCH := Color(0.94, 0.89, 0.76)          # journal paper (panels already use this)
const HUD_INK := Color(0.25, 0.18, 0.10)            # headings / icons on parchment
const HUD_INK_SOFT := Color(0.35, 0.30, 0.24)       # body copy on parchment
const HUD_BORDER := Color(0.55, 0.44, 0.30, 0.9)    # the _panel() keyline, reused
const JOY_RIM := Color(0.25, 0.16, 0.08, 0.85)      # joystick rim that reads on pale sand
var _right_hand := false     # move-side flip from Settings
var _reduced_motion := false

var world
var pad: Control
var root: Control
var vignette: TextureRect      # pillar 9's gentle vignette; `--novig` hides it to price itself
const VIGNETTE_ENABLED := false  # Phase 2 row 2 measured it out, not in. One blended quad at panel
                                 # resolution costs the frame 12 to 33 points of under-55 on this GPU
                                 # (same build, same route, `--novig` session 12.0% against 23.9% and
                                 # 45.0% with it on, in-water share held at ~35% across all three).
                                 # The look is kept as code because pillar 9 still asks for it and
                                 # Phase 4 is the pass that may find somewhere cheaper to put it.
const VIG_EDGE_A := 0.12       # alpha at the frame edge and corners. The first tuning was 0.16 and the
                               # tablet read of it (Phase 2 row 2, docs/POLISH-REPORT.md) measured -13% at
                               # the top edge against -0.7% at the centre and called the top band muddy
                               # over the HUD safe area, so the falloff starts later and lands softer.
var joy_center := Vector2.ZERO
var joy_pos := Vector2.ZERO
var joy_id := -1
var cam_id := -1
var base_tex: ImageTexture
var preview_box: Control
var preview_fog: TextureRect
var preview_arrow: Control    # M10b: rotating player arrow + discovery stamps on the minimap
var _arrow_sig := ""          # cheap signature; the arrow redraws only when it changes
var _fog_rev := -1            # Atlas.rev the fog rects last drew (redraw-on-change)
var _joy_seen := false        # M10b: the joystick ring stays hidden until the first touch
var _redraw_dev := false      # --hudredraw: periodic REDRAW counter line for the gate
var _redraw_n := [0, 0, 0]    # pad / minimap-arrow / stamina-ring draw callbacks per REDRAW
var _redraw_t := 0.0
var fullmap: Control
var fullmap_holder: Control
var fullmap_view: Control     # the 560x560 map area: pinch zoom, drag pan, tap to inspect
var fullmap_fog: TextureRect
var fullmap_base: TextureRect
var player_dot: Control
var travel_box: VBoxContainer # one button per found table, offered only while at a found table
var travel_hint: Label
var inspect_label: Label      # name + region of the stamped mark under the last tap
var journal: Control
var journal_box: VBoxContainer
var toast: Label
var _toast_panel: Control         # M8: the pill's CenterContainer wrapper (fade + shrink)
var clock: Label
var counter: Label
var counter_icon: TextureRect   # M10b: discovery-stamp glyph beside the count
var _fu_row: HBoxContainer      # M10b: first-use label row above the thumb discs
var _corner_hud: Control        # M14c: the top-right minimap panel, hidden behind modals
var _info_panel: PanelContainer # M14d: the top-left clock/counter plate, hidden behind modals too
var _talk_want := false         # M14c: cached prompt intents, see _set_corner_hud
var _rit_want := false          # M14c: ditto
var _act_want := false          # M14c: ditto
var _journal_atlas: Button      # M10b: the atlas folded into journal navigation (row 0)
var hint: Label
var caption: Label            # M8: text for meaningful sound cues (captions setting)
var _caption_panel: Control       # M8: caption pill wrapper (CenterContainer, shrink-to-text)
var _caption_tw: Tween
var _captions_prev := false
var map_marks: Control        # M8: optional shape-coded find markers on the full map
var _marker_shapes := false
var _marks_rev := -1
var _settings_scroll: ScrollContainer
var _spot_scroll_y := 0
var _spot_settle := 0.0
var stam: Control
var classic_hud := false   # --hudclassic: old text pills + detached band
var _stam_k := 1.0
var completion: Label
var _toast_tw: Tween
var _toast_key := ""   # M13: which keyed message the pill currently carries ("" = unkeyed)
var _hint_timer := 18.0


# Harbor residents (item 3): one contextual touch button plus a dialogue panel.
var talk_btn: Button
var dialogue: PanelContainer
var dlg_name: Label
var dlg_line: Label
var dlg_next: Button
const RitualPanel := preload("res://scripts/ritual_panel.gd")   # M11 panel content (see its header)
var rit_btn: Button               # M11: the pot's TEND/LOOK prompt, anchored where TALK anchors
var act_btn: Button               # M12b: the warmth/READ prompt, same shared anchor as TALK
var _rit_center: CenterContainer = null   # the ritual panel while it is open (freed on close)
var _rit_open := false
var _shelf_open := false                   # M12b: the keepsake shelf sheet while it is open
var _shelf_center: CenterContainer = null
var _shelf_buttons := {}
var _shelf_close: Button = null
var _shelf_rows := {}                      # {keeps: [{name,prov} keys], letters: [{key,header}]}
var _act_verb := "ui.hud.sit"              # M12b: the prompt pill's current verb key
var _rit_buttons := {}
var _rit_cbs := {}
var _rit_close: Button = null
var _rit_last_st := {}
var _dlg_open := false
var hud_settings: Button
var hud_pause: Button        # M7: the pause pill in the thumb cluster
var settings_panel: Control
var region_legend: Label            # atlas footer: where you are, and how much of it you know
var cluster: HBoxContainer      # thumb cluster; settings moves it for handedness
var cluster_anchor_left := Vector2(-620, -190)
var _settings_open := false
var _map_zoom := 1.0
var _map_pan := Vector2.ZERO
var _map_fingers := {}        # touch index -> {p: last known position, m: px dragged}
var _map_pinch_d := 0.0
var _map_pinch_mid := Vector2.ZERO
var _map_mouse := {}          # left-drag anchor: {pos, pan}
var _travel_t := 0.0
var _travel_sig := ""
var _inspect_name := ""
const MAP_BASE_REF := 560.0
var MAP_BASE := MAP_BASE_REF
var MAP_C := Vector2(MAP_BASE_REF / 2.0, MAP_BASE_REF / 2.0)   # centre of the map area
var _atlas_box: VBoxContainer   # M8: measured against the real layout on every atlas open
const MAP_ZMIN := 0.75
const MAP_ZMAX := 4.0
var _spot_rows := {}
var _row_buttons := {}
var _row_values := {}
var _row_heads := {}          # M3: row title labels, repainted on a live locale switch
var _row_titles := {}         # M3: the tr() key behind each row title
var _row_names := {}          # M3: the tr() keys behind each row's button labels
var _journal_head: Label      # M3: panel titles built once, so repaint them by reference
var _atlas_head: Label
var _settings_head: Label
var _settings_note: Label
var _legend_region := ""      # last region the atlas footer was told to name
# Where the HUD buttons actually land on the real panel, reported once for the device gate.
var hud_journal: Button
var hud_atlas: Button
var hud_jump: Button
var _pt_report := 2.5

var _touch_log := false      # --touchlog: print what the pad actually receives, per finger
var _drag_logged := 0          # the log shows the first few camera drags, enough to see it move
var _hud_pass := false       # --hudpass: let a look drag that starts on a HUD button reach the pad
var _mouse_guard := false    # --mouseguard: on the tablet Godot synthesises one mouse event per
                             # touch; while armed NO mouse event may touch the pad slots at all
var _walk_logged := false    # --touchlog: one walk assertion line per joystick press cycle
var _hud_fit := false        # --hudfit (M14d): report thumb-cluster overlaps/offscreen once

func setup(w) -> void:
	world = w
	layer = 10
	# Dev switches on the tablet arrive ONLY through world._dev_args(): the launcher cannot pass
	# user args (world.gd's dev_args.txt note), so reading the bare cmdline here meant --touchlog
	# and --hudpass were silently dead in every on-device probe. Same channel as the world, now.
	var _args: PackedStringArray = w._dev_args()
	_touch_log = "--touchlog" in _args
	_redraw_dev = "--hudredraw" in _args
	if _redraw_dev:
		print("AB hudredraw=1 REDRAW counter every 4s; steady HUD must show pad=0")
	# Phase 3 row 1 shipped on 25 Nov: both fixes are the default path now (priced free -
	# docs/evidence/polish/p3fix: fix and base rows byte-identical, medians equal to the digit,
	# two matched runs). The opt-out arms are what prim_ab.sh's `notouchfix` A/Bs back to.
	_hud_pass = not ("--nohudpass" in _args)
	_mouse_guard = not ("--nomouseguard" in _args)
	_hud_fit = "--hudfit" in _args
	if _hud_fit:
		print("AB hudfit=1 HUDFIT overlap/offscreen audit line follows after layout settles")
	if not _hud_pass:
		print("AB nohudpass=1 pre-fix button path (accept_event eats the look drag)")
	if not _mouse_guard:
		print("AB nomouseguard=1 touchscreen=%s (mouse doubles may steal finger slots)"
			% DisplayServer.is_touchscreen_available())
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font_size = 26
	root.theme = th
	add_child(root)

	# Before `pad`, on purpose: see _build_vignette.
	if VIGNETTE_ENABLED:
		_build_vignette()

	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	pad.gui_input.connect(_on_pad_gui)
	pad.draw.connect(_on_pad_draw)
	root.add_child(pad)

	_build_hud()
	_build_fullmap()
	_build_journal()
	EventBus.locale_changed.connect(refresh_locale)
	if _hud_pass:
		_hud_pass_apply()


func _hud_plate(radius: int, ink_border: bool) -> StyleBoxFlat:
	# M10b: every persistent HUD plate is the journal's own parchment with a brown
	# keyline. --hudclassic returns the pre-M10b dark plate untouched so prim_ab.sh's
	# base rows stay byte-identical.
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.10, 0.72) if classic_hud else Color(HUD_PARCH.r, HUD_PARCH.g, HUD_PARCH.b, 0.94)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(10)
	if ink_border and not classic_hud:
		sb.set_border_width_all(2)
		sb.border_color = HUD_BORDER
	return sb


func _hud_pass_apply() -> void:
	# The owner's report: "I can't look around while walking at the same time". The camera half of the
	# pad starts at 45% of the panel width, and on the real panel the thumb cluster covers a wide
	# block bottom-right (M14c measured 1332x345 px at the old 5-pill row; M14d's four 110 px discs
	# + 3x8 + 20 px margin are 484 authored px wide, ~1113 panel px at scale 2.300), with the atlas
	# preview another block in the top-right corner. Every one of those Controls stops input, so a
	# look drag that begins under the
	# right thumb never reaches `pad` and the camera does not move while the joystick finger is held.
	# PASS keeps the tap (the button still fires on press+release inside itself) and lets the same
	# touch continue down to `pad`, so steering and tapping stop being mutually exclusive.
	# The trap the first version missed: a Button calls accept_event() on press, which ends the
	# fall-through before a SIBLING under it ever sees the touch - `pad` is a sibling of the
	# cluster, not an ancestor, so PASS alone moved nothing (measured: 2642,1575 press never
	# reached pad). The shim mirrors every event the button does receive straight into the pad
	# handler; the pad's own guards (cam_id == -1 before assigning, index match before clearing)
	# keep the double-arrivals idempotent.
	var targets: Array = [cluster, stam, preview_fog.get_parent(), talk_btn, dlg_next]
	for c in cluster.get_children():
		targets.append(c)
	for c in targets:
		c.mouse_filter = Control.MOUSE_FILTER_PASS
		c.gui_input.connect(func(ev): _on_pad_gui(ev))
	print("AB hudpass=1 controls=%d" % targets.size())


func _ui_jump_down() -> void:
	world.player.ui_jump = true
	_fu_dismiss("jump")
	if _touch_log:
		# The tap half of Phase 3 row 1: a button must fire while the walk finger is held.
		# Gated by --touchlog so the shipped path prints nothing new.
		print("TOUCHLOG tap jump")


# ------------------------------------------------------------------ M10b HUD language
# One family: journal parchment, dark-brown ink, brown keyline (constants at the top).
# Every persistent plate is translucent parchment, so the text pairs are ink-on-parchment
# and clear 4.5:1 against the plate's own worst backdrop, day and night (sampled via
# scripts/contrast_audit.py). The redraw discipline that rides along: the three canvas
# items that used to repaint every frame (joystick pad, minimap arrow, stamina ring) now
# queue_redraw only on change, proven by the --hudredraw REDRAW counter line.

func _set_cluster_focus(idle: bool) -> void:
	# M10b pad focus: idle, the discs answer to keyboard/gamepad Tab (FOCUS_ALL; a mouse or
	# finger press does not grab Godot focus, so touch never draws a ring on them - the
	# manual _pad_hi caret stays the pad path, exactly as before). When the pause panel
	# opens, its rows grab_focus() natively (M7); the cluster steps back to FOCUS_NONE so
	# nothing competes, and restores when the panel closes.
	for c in cluster.get_children():
		if c is Button:
			(c as Button).focus_mode = Control.FOCUS_ALL if idle else Control.FOCUS_NONE


func _fu_dismiss(which: String) -> void:
	# First-use labels: the four words above the discs fade on the first press of any disc
	# (or the first joystick touch), once per save. Flag-first so a second press costs
	# nothing; --hudclassic never built the row.
	if _fu_row == null or _fu_row.modulate.a <= 0.0:
		return
	SaveService.set_flag("hud_labels_seen")
	if _reduced_motion:
		_fu_row.visible = false
		return
	var tw := create_tween()
	tw.tween_property(_fu_row, "modulate:a", 0.0, 0.4)
	tw.tween_callback(func(): _fu_row.visible = false)


func _draw_minimap_arrow(ci: Control) -> void:
	# The corner map's player arrow + discovery stamps. Redraw-on-change only (the sig in
	# _process); _redraw_n[1] counts every real draw so the REDRAW line can prove it.
	_redraw_n[1] += 1
	var sz := ci.size
	if sz.x <= 0.0:
		return
	# `world` is an untyped reference, so every member chain below is a Variant at parse
	# time: the results carry explicit annotations or `:=` refuses to infer them.
	var p: Vector3 = world.player.global_position
	var c := Vector2(Island.world_to_map(p.x, p.z)) * (sz.x / float(Island.MAP_SIZE))
	# Arrow: a slim ink chevron with a cream keyline, so it reads on explored ground and on
	# parchment fog alike. Points along the body's smoothed yaw (world's +z maps to map +v).
	var yaw: float = world.player.facing_yaw()
	var dir := Vector2(sin(yaw), cos(yaw))
	var pts := PackedVector2Array([
		c + dir * 11.0,
		c + dir.rotated(2.5) * 8.0,
		c + dir * 3.5,
		c + dir.rotated(-2.5) * 8.0])
	ci.draw_colored_polygon(pts, HUD_INK)
	var off := 1.6
	var o := PackedVector2Array([
		c + dir * (11.0 + off),
		c + dir.rotated(2.5) * (8.0 + off),
		c + dir * (3.5 - off),
		c + dir.rotated(-2.5) * (8.0 + off)])
	var key := PackedVector2Array([o[0], o[1], o[2], o[2], o[3], o[0]])
	for s in key.size() - 1:
		ci.draw_line(key[s], key[s + 1], Color(0.97, 0.94, 0.86, 0.9), 2.0)


func _minimap_sig() -> String:
	var p: Vector3 = world.player.global_position
	return "%d,%d,%.2f" % [Island.world_to_map(p.x, p.z).x, Island.world_to_map(p.x, p.z).y,
		world.player.facing_yaw()]


func _build_vignette() -> void:
	# Pillar 9's gentle vignette (docs/ART-DIRECTION.md). The Mobile renderer has no vignette control
	# and the adjustment pass has no such property - adjustment_enabled/brightness/contrast/saturation/
	# color_correction is the whole set, and Phase 1 already learned the hard way that guessing a second
	# one aborts the build - so it is one screen-sized quad under the whole HUD instead of a post pass.
	# It is added BEFORE `pad` so it can neither eat a tap (every HUD coordinate in this repo is sacred)
	# nor dim the joystick, the buttons or the text, all of which draw over it.
	# The cost is fill: one blended quad at panel resolution, 2944x1840, on a GPU where the frame's worst
	# hotspot is fill at the waterline. So it is priced like a cut and not like an opinion: `--novig`
	# feeds scripts/prim_ab.sh, and the 15-minute session is the pixel-bearing half of the answer.
	# The Gradient trap: assigning `colors` resizes `offsets` to match, so a three-stop gradient written
	# colours-then-offsets quietly becomes a two-stop one. Offsets first, then colours.
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.66, 1.0])
	g.colors = PackedColorArray([
		Color(0.10, 0.06, 0.04, 0.0),
		Color(0.10, 0.06, 0.04, 0.02),
		Color(0.10, 0.06, 0.04, VIG_EDGE_A),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 1.0)
	tex.width = 256    # 1.6:1, the panel's own aspect, so the radial falloff is an ellipse that
	tex.height = 160   # matches the screen instead of a circle stretched across it
	vignette = TextureRect.new()
	vignette.texture = tex
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(vignette)
	print("VIGNETTE stops=%d offsets=%s edge_a=%.2f fill=%d" % [
		g.colors.size(), str(g.offsets), VIG_EDGE_A, int(tex.fill)])


func _build_hud() -> void:
	# Top-right: live atlas preview, parchment corner map (M10b: was a blank dark square).
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-186, 10)
	panel.custom_minimum_size = Vector2(176, 176)
	panel.add_theme_stylebox_override("panel", _hud_plate(16, true))
	root.add_child(panel)
	_corner_hud = panel   # M14c: the corner HUD helper hides it behind modals

	var prev := Control.new()
	prev.custom_minimum_size = Vector2(160, 160)
	panel.add_child(prev)
	preview_box = prev
	preview_fog = TextureRect.new()
	_preview_tex(prev, preview_fog, true)
	# M10b: the corner map is a map, not a void: a north tick, the discovery dots the fog
	# already carries, and an arrow that turns with the player (drawn in _draw_minimap_arrow,
	# redraw-on-change only). --hudclassic keeps the pre-M10b square exactly as it was.
	if not classic_hud:
		var north := Label.new()
		north.text = "N"
		north.position = Vector2(74, -2)
		north.add_theme_font_size_override("font_size", 15)
		north.add_theme_color_override("font_color", HUD_INK)
		north.mouse_filter = Control.MOUSE_FILTER_IGNORE
		prev.add_child(north)
	preview_arrow = Control.new()
	preview_arrow.set_anchors_preset(Control.PRESET_FULL_RECT)
	preview_arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_arrow.draw.connect(_draw_minimap_arrow.bind(preview_arrow))
	prev.add_child(preview_arrow)

	# Thumb cluster, bottom right (M10b): four buttons - journal, settings, pause, ascend.
	# The atlas circle folded into the journal's own ATLAS row (journal navigation carries
	# it now), and the X that meant nothing at rest is gone. Buttons are parchment discs
	# with ink icons; the first four labels ride above the discs until each has been used
	# once (persisted flag), then fade. Classic text pills stay reachable behind
	# --hudclassic for scripts/prim_ab.sh. M14d (rank 5): the shipped discs rise 96 -> 110
	# base px. 96 was 41.7 dp on the tablet (96 x 2.300 / 2.125), under the 48 dp floor the
	# spec sets at 110.4 authored px; the "20 percent smaller" brief cannot also apply to a
	# disc that is already too small, and docs/UI-SPEC-M14d.md resolves the conflict: 110 px,
	# then reclaim the gaps so the cluster footprint does not grow (18 px separation -> 8).
	cluster = HBoxContainer.new()
	cluster.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# M14d: four 110 px discs + 3x8 separation + a 20 px right margin (4*110+24+20 = 484);
	# classic keeps five 120 px pills + 30 (5*120+72+30 = 702 ~ 740). The bottom edge stays
	# at 94 px off the screen bottom as before (y = -(94 + 110)).
	cluster.position = Vector2(-740 if classic_hud else -484, -190 if classic_hud else -204)
	cluster.add_theme_constant_override("separation", 18 if classic_hud else 8)
	root.add_child(cluster)
	var book_btn := _hud_btn(tr("ui.hud.journal"), "book")
	book_btn.pressed.connect(_toggle_journal)
	cluster.add_child(book_btn)
	hud_journal = book_btn

	var gb := _hud_btn(tr("ui.hud.settings"), "gear")
	gb.pressed.connect(toggle_settings)
	cluster.add_child(gb)
	hud_settings = gb

	var pb := _hud_btn(tr("ui.hud.pause"), "pause")
	pb.pressed.connect(toggle_pause)
	cluster.add_child(pb)
	hud_pause = pb

	# "jump" keeps its action key and icon id (the gate's UPOINT word, prim_ab, and the
	# pad map all speak jump); the caption reads ASCEND because hold-in-air glides.
	var jb := _hud_btn(tr("ui.hud.jump"), "jump")
	jb.button_down.connect(_ui_jump_down)
	jb.button_up.connect(func(): world.player.ui_jump = false)
	cluster.add_child(jb)
	hud_jump = jb
	cluster_anchor_left = cluster.position
	# M10b: the shipped cluster drops the atlas circle (journal navigation carries an
	# ATLAS row now), but --hudclassic keeps the original five-pill row byte-for-byte so
	# prim_ab.sh's classic arm still measures the pre-M10b HUD. The atlas button stays a
	# member for the UPOINT line the gate greps; off-cluster it is untabbable and draws
	# nowhere, and checks [15]/[16] tap the journal's ATLAS row via ATLASPOINT instead.
	if classic_hud:
		var atlas_btn := _hud_btn(tr("ui.hud.atlas"), "map")
		atlas_btn.pressed.connect(_toggle_fullmap)
		cluster.add_child(atlas_btn)
		hud_atlas = atlas_btn
	else:
		hud_atlas = _hud_btn(tr("ui.hud.atlas"), "map")
		hud_atlas.focus_mode = Control.FOCUS_NONE
	_set_cluster_focus(true)

	# M10b first-use labels: one word above each disc until that disc has been pressed
	# once in this save (SaveService flag hud_labels_seen), then all four fade together.
	# Classic pills already caption themselves, so this row is shipped-mode only.
	if not classic_hud:
		# Each word rides its own parchment pill (same plate family as the clock and the
		# hint): the roadmap demands every HUD text pair clear 4.5:1 on its own worst
		# backdrop, and at night these labels float over dark water where bare ink dies.
		var fu_row := HBoxContainer.new()
		fu_row.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		# M14d: the row hangs from the cluster's right margin and its bottom sits 8 px above the
		# disc tops (disc top = -204, so bottom = -212). GROW_DIRECTION_BEGIN pins those two
		# edges: a locale or the LARGE text size lengthens a word leftward/upward instead of
		# shoving JUMP off the screen edge (the before-frame defect) or dropping a pill under
		# its disc. Pill pitch (own width + 18) always keeps neighbours apart. The 84 px label
		# minimum stays so a short word still centres near its disc.
		fu_row.position = Vector2(-20, -212)
		fu_row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		fu_row.grow_vertical = Control.GROW_DIRECTION_BEGIN
		fu_row.add_theme_constant_override("separation", 18)
		fu_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for k in ["ui.hud.journal", "ui.hud.settings", "ui.hud.pause", "ui.hud.jump"]:
			var pill := PanelContainer.new()
			pill.add_theme_stylebox_override("panel", _hud_plate(10, false))
			pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var l := Label.new()
			l.text = tr(k)
			l.add_theme_font_size_override("font_size", 17)
			l.add_theme_color_override("font_color", HUD_INK)
			l.custom_minimum_size = Vector2(84, 0)   # centres a short word near its disc (M14d)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pill.add_child(l)
			fu_row.add_child(pill)
		fu_row.modulate.a = 0.0 if SaveService.flag_on("hud_labels_seen") else 1.0
		root.add_child(fu_row)
		_fu_row = fu_row

	# Stamina, integrated: a ring hugging the jump button - hidden while full so the HUD
	# stays calm, warm amber as it drains (the only cue that climbing and gliding cost
	# something). --hudclassic keeps the old detached thin band over the cluster.
	if classic_hud:
		stam = ColorRect.new()
		stam.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		stam.position = Vector2(-620, -214)
		stam.size = Vector2(426, 9)
		stam.color = Color(0.96, 0.86, 0.58, 0.8)
		stam.visible = false
		root.add_child(stam)
	else:
		stam = Control.new()
		stam.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stam.position = Vector2(-14, -14)
		stam.size = Vector2(132, 132)
		stam.draw.connect(_draw_stam_ring.bind(stam))
		stam.visible = false
		jb.add_child(stam)

	# Top-left: clock + counter on a parchment plate (M10b: the dark pill became journal
	# paper; ink on parchment clears 4.5:1 against the plate's own worst backdrop). The
	# "Found 0 / 125" chore-list fraction became a discovery stamp + a count. Classic keeps
	# the dark pill and the fraction untouched.
	var info_panel := PanelContainer.new()
	info_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	info_panel.position = Vector2(16, 12)
	info_panel.add_theme_stylebox_override("panel", _hud_plate(14, true))
	root.add_child(info_panel)
	_info_panel = info_panel   # M14d: the corner HUD rule hides it behind modals as well
	var info := VBoxContainer.new()
	info_panel.add_child(info)
	clock = Label.new()
	clock.text = tr("ui.hud.day") % [1, 6, 0]
	clock.add_theme_color_override("font_color", Color(1, 1, 1) if classic_hud else HUD_INK)
	_label_shadow(clock)
	info.add_child(clock)
	var counter_row := HBoxContainer.new()
	counter_row.add_theme_constant_override("separation", 8)
	info.add_child(counter_row)
	counter_icon = TextureRect.new()
	counter_icon.custom_minimum_size = Vector2(30, 30)
	counter_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	counter_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	counter_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	counter_icon.texture = _icon_tex("count", HUD_INK)
	counter_icon.visible = not classic_hud
	counter_row.add_child(counter_icon)
	counter = Label.new()
	counter.text = tr("ui.hud.found") % [0, 18]
	counter.add_theme_color_override("font_color", Color(1.0, 0.93, 0.65) if classic_hud else HUD_INK)
	_label_shadow(counter)
	counter_row.add_child(counter)

	toast = Label.new()
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 34)
	toast.add_theme_color_override("font_color", Color(1.0, 0.97, 0.8) if classic_hud else HUD_INK)
	_label_shadow(toast)
	# M8 contrast pass: cream-on-sand measured 1.42:1 at the worst frame (toast over bright
	# midday beach). The toast now sits on the same dark pill family as the clock and the
	# hint, which measures 11.08:1 against that exact background.
	# M8 layout pass: the first pill spanned the whole viewport width (PanelContainer on
	# PRESET_TOP_WIDE) and dimmed the Found counter and the minimap behind its 0.82-alpha
	# band (measured on the desktop capture: cream 255,237,166 -> 57,59,51 under the band).
	# A CenterContainer shrinks the pill to the text, so it covers only its own line.
	var toast_panel := PanelContainer.new()
	var toast_c := CenterContainer.new()
	toast_c.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast_c.position = Vector2(0, 62)
	toast_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_c.add_child(toast_panel)
	var tsb := StyleBoxFlat.new()
	tsb.bg_color = Color(0.05, 0.08, 0.10, 0.82) if classic_hud else Color(HUD_PARCH.r, HUD_PARCH.g, HUD_PARCH.b, 0.94)
	tsb.set_corner_radius_all(14)
	tsb.set_content_margin_all(10)
	if not classic_hud:
		tsb.set_border_width_all(2)
		tsb.border_color = HUD_BORDER
	toast_panel.add_theme_stylebox_override("panel", tsb)
	toast_panel.add_child(toast)
	toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_c.modulate.a = 0.0
	root.add_child(toast_c)
	_toast_panel = toast_c

	# M8 captions: one line naming each meaningful sound cue, on the same dark family. It
	# sits below the toast so a discovery chime (which also toasts) reads both lines.
	caption = Label.new()
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 24)
	caption.add_theme_color_override("font_color", Color(1, 1, 1) if classic_hud else HUD_INK)
	_label_shadow(caption)
	var cap_panel := PanelContainer.new()
	var cap_c := CenterContainer.new()
	cap_c.set_anchors_preset(Control.PRESET_TOP_WIDE)
	cap_c.position = Vector2(0, 150)
	cap_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_c.add_child(cap_panel)
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.05, 0.08, 0.10, 0.82) if classic_hud else Color(HUD_PARCH.r, HUD_PARCH.g, HUD_PARCH.b, 0.94)
	csb.set_corner_radius_all(14)
	csb.set_content_margin_all(8)
	if not classic_hud:
		csb.set_border_width_all(2)
		csb.border_color = HUD_BORDER
	cap_panel.add_theme_stylebox_override("panel", csb)
	cap_panel.add_child(caption)
	cap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cap_c.visible = false
	root.add_child(cap_c)
	_caption_panel = cap_c

	hint = Label.new()
	hint.position = Vector2(10, -7)
	hint.text = move_hint()
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.92) if classic_hud else HUD_INK)
	_label_shadow(hint)
	var hint_panel := PanelContainer.new()
	hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	# Grow UP from a fixed bottom margin: a wrapped two-line hint (long strings at text
	# 1.3, caught on the ES device pass) must extend upward, never below the bottom edge.
	hint_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint_panel.position = Vector2(16, -12)
	hint_panel.add_theme_stylebox_override("panel", _hud_plate(14, true))
	hint_panel.add_child(hint)
	root.add_child(hint_panel)

	completion = Label.new()
	completion.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	completion.position = Vector2(-300, -240)
	completion.custom_minimum_size = Vector2(600, 60)
	completion.text = tr("ui.hud.complete")
	completion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	completion.add_theme_font_size_override("font_size", 36)
	completion.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	# The one persistent-style label that floats over the world with no plate under it, so
	# it keeps its drop shadow in both HUD families (M10b moved the shadowed-on-plate labels
	# to ink, which needs none).
	completion.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	completion.add_theme_constant_override("shadow_offset_x", 2)
	completion.add_theme_constant_override("shadow_offset_y", 2)
	completion.visible = false
	root.add_child(completion)

	# TALK only appears when a resident is in earshot, and it sits above the cluster rather
	# than joining it, so the other buttons never shift when a conversation becomes possible.
	# Anchored in pixels above the thumb cluster rather than by viewport fraction: the HUD
	# cluster itself is offset in pixels, so a fractional anchor lands on top of JOURNAL on a
	# small window. The device gate taps it, so its centre is (W-420, H-272) by construction
	# (M14c: pill x -468 + half of the 96 px disc, y -320 + 48).
	talk_btn = _hud_btn(tr("ui.hud.talk"), "talk")
	talk_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# M14d: the cluster is four 110 px discs + 3x8 + 20 px margin = 484 wide, and the prompt
	# disc sits on its left edge again. Stacking math in the authored space: cluster top is
	# -204, the first-use row occupies -244..-201, so the prompt disc's 110 px body runs
	# -356..-246, clearing the row by 2 px above and the cluster by 52 below. (M14c had -320
	# over 96 px discs, bottom -224, 34 px clear of the -190 top; the old -330 over 120 px
	# discs put the bottom at -210, 20 px INSIDE the cluster - TEND overlapped JOURNAL.)
	# Classic keeps its -620 x and 120 px pills at -340. The gate reads the tap coordinate
	# from TALKPOINT, never from these numbers.
	talk_btn.position = Vector2(-484 if not classic_hud else -620, -376 if not classic_hud else -340)
	talk_btn.visible = false
	talk_btn.pressed.connect(func() -> void:
		if world != null:
			world.on_talk_pressed())
	root.add_child(talk_btn)
	# M11: the daily-layer prompt sits on the talk pill's exact anchor, because the two
	# are mutually exclusive in practice (world suppresses it while a conversation is
	# open) and a thumb should always find "talk to the person / tend the place" in the
	# same trusted spot. Same label-pill shape, so set_ritual can write real words.
	rit_btn = _hud_btn(tr("ui.hud.tend"), "talk")
	rit_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# M14c: same anchor as talk_btn - see its position comment for the pill/cluster math.
	rit_btn.position = Vector2(-484 if not classic_hud else -620, -376 if not classic_hud else -340)
	rit_btn.visible = false
	rit_btn.pressed.connect(func() -> void:
		if world != null:
			world.on_ritual_pressed())
	_rit_btn_pass_shim()
	root.add_child(rit_btn)
	# M12b: the third prompt on the same trusted anchor (sit / lean / ring / feed / light,
	# and READ at the shelf). The world only ever raises one of talk, tend and act at a
	# time, and a dialogue or an open sheet hides the prompt pills, so they can never
	# stack on each other's pixels.
	act_btn = _hud_btn(tr("ui.hud.sit"), "talk")
	act_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# M14c: same anchor as talk_btn - see its position comment for the pill/cluster math.
	act_btn.position = Vector2(-484 if not classic_hud else -620, -376 if not classic_hud else -340)
	act_btn.visible = false
	act_btn.pressed.connect(func() -> void:
		if world != null:
			world.on_act_pressed())
	if _hud_pass:
		act_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		act_btn.gui_input.connect(func(ev): _on_pad_gui(ev))
	root.add_child(act_btn)
	_build_dialogue()


func _rit_btn_pass_shim() -> void:
	# Same look-drag fall-through the hudpass row shipped for the cluster: the prompt
	# disc is a sibling of `pad`, so PASS alone is not enough - mirror its events.
	if _hud_pass and rit_btn != null:
		rit_btn.mouse_filter = Control.MOUSE_FILTER_PASS
		rit_btn.gui_input.connect(func(ev): _on_pad_gui(ev))


## A dialogue panel is its own narrow box, not a _panel(): the journal and atlas want a tall
## sheet, a line of speech wants something that sits above the talk button and stays out of
## the world's way. Tapping anywhere on it advances, which is what a thumb actually does.
func _build_dialogue() -> void:
	dialogue = PanelContainer.new()
	dialogue.custom_minimum_size = Vector2(900, 240)
	dialogue.anchor_left = 0.5
	dialogue.anchor_right = 0.5
	dialogue.anchor_top = 0.5
	dialogue.anchor_bottom = 0.5
	# Sits in the upper band on purpose. The first version hung off the centre line and
	# covered the head of the resident you are talking to, and its right corner clipped the
	# minimap; 900 wide and above the middle keeps the speaker and the map visible.
	dialogue.offset_left = -450.0
	dialogue.offset_right = 450.0
	dialogue.offset_top = -345.0
	dialogue.offset_bottom = -105.0
	dialogue.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dialogue.grow_vertical = Control.GROW_DIRECTION_BOTH
	dialogue.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.89, 0.76, 0.97)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.42, 0.30, 0.16, 0.85)
	sb.set_content_margin_all(18)
	dialogue.add_theme_stylebox_override("panel", sb)
	# The panel advances on a tap anywhere on it, which is what a thumb does. Both event
	# flavours are accepted because Android delivers a touch and Godot synthesises a mouse
	# button from it; world.on_talk_pressed debounces, so one tap is one line.
	dialogue.gui_input.connect(func(ev: InputEvent) -> void:
		var hit: bool = (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed)
		if hit and world != null:
			world.on_talk_pressed())
	dialogue.visible = false
	root.add_child(dialogue)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	dialogue.add_child(box)
	dlg_name = Label.new()
	dlg_name.add_theme_font_size_override("font_size", 32)
	dlg_name.add_theme_color_override("font_color", Color(0.25, 0.18, 0.10))
	box.add_child(dlg_name)
	dlg_line = Label.new()
	dlg_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dlg_line.custom_minimum_size = Vector2(850, 88)
	dlg_line.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dlg_line.add_theme_font_size_override("font_size", 27)
	dlg_line.add_theme_color_override("font_color", Color(0.22, 0.18, 0.13))
	box.add_child(dlg_line)
	dlg_next = _btn(tr("ui.btn.next"))
	dlg_next.custom_minimum_size = Vector2(0, 46)
	dlg_next.pressed.connect(func() -> void:
		if world != null:
			world.on_talk_pressed())
	box.add_child(dlg_next)


func _preview_tex(parent: Control, tr: TextureRect, fog: bool) -> void:
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)


func set_base_map(img: Image) -> void:
	base_tex = ImageTexture.create_from_image(img)
	var prev_base := TextureRect.new()
	# Insert base below the fog preview in the preview CONTAINER (preview_box), by name
	# rather than through preview_fog.get_parent(): the fog rect gets re-parented when the
	# full-map view builds, and whichever run order wins, the minimap base lands where the
	# fog sits on top of it. Measured before this: with fully explored fog the minimap was a
	# dark void (the base never drew); the full map drew the same texture fine.
	# Configure BEFORE parenting (the same order _preview_tex uses): with add_child first the
	# FULL_RECT anchor resolved to a zero-size rect - measured UIBASE rect=S:(0,0) - and the
	# minimap base drew nothing at any fog state.
	prev_base.set_anchors_preset(Control.PRESET_FULL_RECT)
	prev_base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prev_base.stretch_mode = TextureRect.STRETCH_SCALE
	prev_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prev_base.texture = base_tex
	preview_box.add_child(prev_base)
	preview_box.move_child(prev_base, 0)
	fullmap_base.texture = base_tex


func set_fog(tex: Texture2D) -> void:
	preview_fog.texture = tex
	fullmap_fog.texture = tex


func set_clock(day: int, hour: float) -> void:
	var hh := int(hour)
	var mm := int(fmod(hour, 1.0) * 60.0)
	clock.text = tr("ui.hud.day") % [day, hh, mm]


func set_counter(found: int, total: int) -> void:
	# Classic keeps the "Found 0 / 125" fraction verbatim; the shipped HUD (M10b) reads the
	# discovery-stamp glyph plus a bare count - the fraction read as a chore list.
	if classic_hud:
		counter.text = tr("ui.hud.found") % [found, total]
	else:
		counter.text = str(found)


func show_toast(text: String, key: String = "") -> void:
	# M13: the optional key names the message so the onboarding engine can retire
	# its own hint when the action it asked for happens ("faded on the action they
	# ask for"). Ordinary toasts pass nothing and behave exactly as before.
	_toast_key = key
	toast.text = text
	# M8: the fade animates the pill, not the bare label, so the plate never lingers
	# opaque over the world while the text fades.
	_toast_panel.modulate.a = 1.0
	if _toast_tw != null and _toast_tw.is_valid():
		_toast_panel.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(2.2)
	if _reduced_motion:
		# Same message for the same time, but it disappears instead of fading out.
		_toast_tw.tween_callback(func() -> void: _toast_panel.modulate.a = 0.0)
	else:
		_toast_tw.tween_property(_toast_panel, "modulate:a", 0.0, 1.2)


func toast_shows_key(key: String) -> bool:
	## True while the named message is the one on the pill (mid-hold or mid-fade).
	return _toast_key != "" and _toast_key == key and _toast_panel.modulate.a > 0.0


func hide_toast() -> void:
	## Retire the current pill now: the M13 beat it carries happened on screen.
	_toast_key = ""
	if _toast_tw != null and _toast_tw.is_valid():
		_toast_tw.kill()
	_toast_panel.modulate.a = 0.0


func panel_open() -> bool:
	## Any full panel up (journal, atlas, settings, pause): the onboarding hint
	## engine waits for clear air rather than painting under a sheet.
	return journal.visible or fullmap.visible or _settings_open or _pause_open or _shelf_open


func _modal_up() -> bool:
	# M14c rank 5: the corner HUD's own view of the modals. The shelf counts (it is a
	# full sheet); a dialogue deliberately does NOT, because its NEXT rides the talk
	# disc - hiding that would swallow the one control the conversation needs.
	return journal.visible or fullmap.visible or _settings_open or _pause_open or _shelf_open


func _set_corner_hud() -> void:
	# M14c rank 5, widened by M14d: an open modal should own the screen - the discs, the
	# first-use words, the corner map, the clock/counter plate and the prompt pills all step
	# back while a sheet is up. Only
	# .visible flips; positions stay valid, so the UPOINT loop in _process keeps
	# reporting real tap coordinates (the gate reads journal= from the pre-modal line
	# and taps the journal's ATLAS row from ATLASPOINT, both with the cluster hidden).
	var up := _modal_up()
	if cluster != null:
		cluster.visible = not up
	if _info_panel != null:
		_info_panel.visible = not up
	if _fu_row != null:
		# Its own fade owns the resting state (modulate); a dismissed row stays hidden.
		_fu_row.visible = not up and _fu_row.modulate.a > 0.0
	if _corner_hud != null:
		_corner_hud.visible = not up
	# stam answers to its own stamina rule in _process; here it is only hidden, and the
	# loop re-asserts it the frame the modal drops. The prompt pills carry their cached
	# world intent, so closing a sheet brings back the one that belongs there.
	if up and stam != null:
		stam.visible = false
	if talk_btn != null:
		talk_btn.visible = _talk_want and not up
	if rit_btn != null:
		rit_btn.visible = _rit_want and not up
	if act_btn != null:
		act_btn.visible = _act_want and not up


func show_caption(key: String) -> void:
	## M8 captions: name a meaningful sound cue in text. The CAPTION line is the harness
	## contract; the panel is what a player who cannot hear the mix reads. Only the newest
	## caption shows, and only while the captions setting is on.
	if _caption_panel == null or not bool(SaveService.setting("captions")):
		return
	caption.text = tr("ui.caption." + key)
	_caption_panel.visible = true
	if _caption_tw != null and _caption_tw.is_valid():
		_caption_tw.kill()
	_caption_tw = create_tween()
	_caption_tw.tween_interval(3.0)
	_caption_tw.tween_callback(_hide_caption)
	print("CAPTION %s=1" % key)


func _hide_caption() -> void:
	if _caption_panel != null:
		_caption_panel.visible = false


func show_completion() -> void:
	completion.visible = true


func hide_hint() -> void:
	hint.visible = false


var _talk_pt_t := 0.0


func _process(delta: float) -> void:
	if map_marks != null and map_marks.visible and Atlas.rev != _marks_rev:
		# M8: the fog ImageTexture updates in place, so nothing calls set_fog per frame;
		# the atlas revision counter is what says "a stamp was added". One int compare per
		# frame, and only while SHAPES mode is on.
		_marks_rev = Atlas.rev
		map_marks.queue_redraw()
	if _settings_open:
		# M8: watch the settings scroll so the gate can re-read row coordinates after a
		# scroll (SPOTB).
		_settings_scroll_moved()
	if stam != null and world != null and world.player != null:
		var k := clampf(world.player.stamina / 100.0, 0.0, 1.0)
		var want_vis: bool = k < 0.995 or world.player.climbing or world.player.gliding
		if stam is ColorRect:
			stam.size = Vector2(426.0 * k, 9.0)
			stam.color = Color(0.96, 0.86, 0.58, 0.8).lerp(Color(0.93, 0.44, 0.28, 0.92), 1.0 - k)
		else:
			# M10b redraw-on-change: the ring repaints only when the arc visibly moves
			# (0.4% of the circle) or a climb/glide starts or ends. Standing with full
			# stamina it does not draw at all - the old every-frame queue_redraw is gone.
			var d := absf(k - _stam_k)
			_stam_k = k
			if d > 0.004 or want_vis != stam.visible:
				stam.queue_redraw()
		stam.visible = want_vis
	# M10b: the pad and the corner map no longer repaint every frame. The joystick redraws
	# from its own press/drag/release paths; the fog preview redraws when the fog revision
	# bumps; the player arrow when the fog, the map cell, or the facing changes.
	if Atlas.rev != _fog_rev:
		_fog_rev = Atlas.rev
		preview_fog.queue_redraw()
	if preview_arrow != null and world != null and world.player != null:
		var sig := "%d|%s" % [Atlas.rev, _minimap_sig()]
		if sig != _arrow_sig:
			_arrow_sig = sig
			preview_arrow.queue_redraw()
	if _redraw_dev:
		# --hudredraw: the acceptance line. Standing still every counter must read 0;
		# walking moves map= (fog + arrow) but never pad= while the stick rests.
		_redraw_t -= delta
		if _redraw_t <= 0.0:
			_redraw_t = 4.0
			print("REDRAW pad=%d map=%d stam=%d frames=%d" % [
				_redraw_n[0], _redraw_n[1], _redraw_n[2], Engine.get_frames_drawn()])
			_redraw_n = [0, 0, 0]
	# The device gate has to tap this button, and the HUD is authored in a 1280x720 base
	# space that Godot stretches (mode canvas_items, aspect expand) onto the tablet panel -
	# so arithmetic on `wm size` lands somewhere else entirely, which is exactly how the
	# first dialogue run missed. Report the centre where it actually lands, in window pixels.
	# Once, after layout settles: where every thumb-cluster control really is, in pixels the
	# gate can tap without guessing at the stretch.
	if _pt_report > 0.0:
		_pt_report -= delta
		if _pt_report <= 0.0:
			var jp := _screen_pt(hud_journal)
			var ap := _screen_pt(hud_atlas)
			var mp := _screen_pt(hud_jump)
			var sp := _screen_pt(hud_settings)
			# M7: pause appended, never inserted - every pre-M7 grep of journal=/atlas=/
			# settings= inside this line still matches byte-for-byte.
			var pp := _screen_pt(hud_pause)
			print("UPOINT journal=%d,%d atlas=%d,%d jump=%d,%d settings=%d,%d pause=%d,%d scale=%.3f" % [
				int(jp.x), int(jp.y), int(ap.x), int(ap.y), int(mp.x), int(mp.y),
				int(sp.x), int(sp.y), int(pp.x), int(pp.y), _ui_scale()])
			if _hud_fit:
				_hud_fit_report()

	if talk_btn != null and talk_btn.visible:
		_talk_pt_t -= delta
		if _talk_pt_t <= 0.0:
			_talk_pt_t = 1.0
			var pt := _screen_pt(talk_btn)
			var sc := _ui_scale()
			# size= is in the same panel-px space as the point: the gate divides by the
			# panel's 2.125 px/dp to prove the 48 dp floor on the one contextual button that
			# only exists near an NPC (the thumb cluster was measured in the polish hud pass).
			print("TALKPOINT %d %d scale=%.3f size=%dx%d" % [int(pt.x), int(pt.y), sc,
				int(talk_btn.size.x * sc), int(talk_btn.size.y * sc)])

	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			hint.visible = false
	if fullmap.visible:
		var s := 560.0 / Island.MAP_SIZE
		var c := Island.world_to_map(world.player.global_position.x, world.player.global_position.z)
		player_dot.position = Vector2(c) * s - Vector2(10, 10)
		# The travel rows change only when the feet or the found list do, but the feet move
		# under the judgement, so the question is retried a few times a second - and then
		# only the question: a cheap string signature, and a row rebuild on change.
		_travel_t -= delta
		if _travel_t <= 0.0:
			_travel_t = 0.25
			refresh_travel(false)
	_pad_update_modal()
	_pad_poll(delta)


# ---------------------------------------------------------------- input

func _on_pad_gui(ev: InputEvent) -> void:
	var half := pad.size.x * 0.45
	# Handedness decides which half drives movement; the other half always controls the view.
	var move_left := not _right_hand
	var in_move := func(x: float) -> bool:
		return x < half if move_left else x > pad.size.x - half
	if ev is InputEventScreenTouch:
		if ev.pressed:
			# M13 funnel debug (touchlog only): which prompt pills are actually on the
			# hit-test when a finger lands, and where. The mystery this answers: taps
			# at the reported TEND point that reach `pad` instead of the pill.
			if rit_btn != null:
				var rr := rit_btn.get_global_rect()
				print("TOUCHLOG pill rit=%d talk=%d act=%d mf=%d rect=%d,%d %dx%d" % [
					int(rit_btn.visible), int(talk_btn != null and talk_btn.visible),
					int(act_btn != null and act_btn.visible),
					rit_btn.mouse_filter, int(rr.position.x), int(rr.position.y),
					int(rr.size.x), int(rr.size.y)])
			if in_move.call(ev.position.x) and joy_id == -1 and not _settings_open:
				joy_id = ev.index
				joy_center = ev.position
				joy_pos = ev.position
				_joy_engaged()
				pad.queue_redraw()
			elif not _settings_open and cam_id == -1:
				cam_id = ev.index
			if _touch_log:
				print("TOUCHLOG press idx=%d x=%d y=%d joy=%d cam=%d" % [ev.index,
					int(ev.position.x), int(ev.position.y), joy_id, cam_id])
		else:
			if ev.index == joy_id:
				joy_id = -1
				world.player.ui_move = Vector2.ZERO
				_walk_logged = false
				pad.queue_redraw()
			if ev.index == cam_id:
				cam_id = -1
	elif ev is InputEventScreenDrag:
		if ev.index == joy_id:
			_set_joy(ev.position)
		elif ev.index == cam_id:
			world.rig.drag(ev.relative.x, ev.relative.y)
			if _touch_log and _drag_logged < 4:
				_drag_logged += 1
				print("TOUCHLOG camdrag idx=%d rel=%.0f yaw=%.4f" % [ev.index, ev.relative.x, world.rig.yaw])
	elif ev is InputEventMouseButton:
		if _mouse_guard and DisplayServer.is_touchscreen_available():
			return  # Godot's Android mouse-emulation doubles; the real touch owns the finger slots
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and in_move.call(ev.position.x) and joy_id == -1:
				joy_id = 0
				joy_center = ev.position
				joy_pos = ev.position
				_joy_engaged()
				pad.queue_redraw()
			elif ev.pressed and cam_id == -1:
				cam_id = 0
			elif not ev.pressed:
				if joy_id == 0:
					joy_id = -1
					world.player.ui_move = Vector2.ZERO
					pad.queue_redraw()
				if cam_id == 0:
					cam_id = -1
	elif ev is InputEventMouseMotion:
		if _mouse_guard and DisplayServer.is_touchscreen_available():
			return
		if joy_id == 0 and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_set_joy(ev.position)
		elif cam_id == 0 and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			world.rig.drag(ev.relative.x, ev.relative.y)


func _set_joy(p: Vector2) -> void:
	var off := p - joy_center
	if off.length() > joy_r:
		off = off.normalized() * joy_r
	joy_pos = joy_center + off
	world.player.ui_move = off / joy_r
	if _touch_log and not _walk_logged and world.player.ui_move.length() > 0.5:
		_walk_logged = true
		print("TOUCHLOG walk ui_move=%.2f" % world.player.ui_move.length())
	pad.queue_redraw()


func _joy_engaged() -> void:
	# One line per new joystick grab: the M10b ring only exists once the player has
	# touched it, and the first-use labels retire on that same first touch.
	_joy_seen = true
	_fu_dismiss("stick")


func stick_rest() -> Vector2:
	# The resting joystick's centre in the pad's own canvas space: one definition for the
	# draw and for the two-pointer probes, so a probe can never chase a moved constant.
	return Vector2(150.0 if not _right_hand else pad.size.x - 150.0, pad.size.y - 170.0)


func stick_rest_ev() -> Vector2:
	# stick_rest() in the space the game's real touch events arrive in (panel px on the
	# tablet, base px on desktop) - the same mapping _screen_pt does for every button.
	return stick_rest() * _ui_scale()


func _on_pad_draw() -> void:
	# M10b: the resting ring is hidden until the first move-side touch (an untouched
	# control is clutter), dims while held (the thumb covers the world less), and carries
	# a dark-brown rim so it reads on pale sand, snow and water - the old white-on-white
	# vanished on the spawn beach. _redraw_n[0] counts draws for the REDRAW line; every
	# caller is now an input event, never _process.
	_redraw_n[0] += 1
	if not _joy_seen and joy_id == -1:
		return
	var rest := stick_rest()
	var rest_a := 1.0 if joy_id == -1 else 0.55
	var rim := Color(JOY_RIM.r, JOY_RIM.g, JOY_RIM.b, JOY_RIM.a * rest_a)
	pad.draw_circle(rest, joy_r, Color(1, 1, 1, 0.13 * rest_a))
	pad.draw_circle(rest, joy_r, rim, false, 4.0)
	pad.draw_circle(rest, 30.0, Color(1, 1, 1, 0.22 * rest_a))
	if joy_id == -1:
		return
	pad.draw_circle(joy_center, joy_r, Color(1, 1, 1, 0.16))
	pad.draw_circle(joy_center, joy_r, Color(JOY_RIM.r, JOY_RIM.g, JOY_RIM.b, 0.85), false, 4.0)
	pad.draw_circle(joy_pos, 30.0, Color(1, 1, 1, 0.45))


# ---------------------------------------------------------------- panels

## M9: UI-bus sounds from the panel layer. `click` answers a tap that changes something
## (a settings choice); `ui_open` answers a panel opening or closing, the softer sibling.
## Addressed through the tree, not the autoload name, so this file still parses where
## autoload globals are absent.
func _ui_click() -> void:
	var ad := get_node_or_null("/root/AudioDir")
	if ad != null:
		ad.click()


func _ui_open_sound() -> void:
	var ad := get_node_or_null("/root/AudioDir")
	if ad != null:
		ad.ui_open()


func _btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 64)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1, 0.16, 0.18, 0.8)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	var sbp := StyleBoxFlat.new()
	sbp.bg_color = Color(0.04, 0.08, 0.09, 0.95)
	sbp.set_corner_radius_all(12)
	sbp.set_content_margin_all(12)
	b.add_theme_stylebox_override("pressed", sbp)
	# M14c rank 5: every _btn caller is a dark-fill panel button (journal/atlas/settings/
	# pause rows, CLOSE, the dialogue NEXT line), so the light parchment-cream font is
	# the one right override here - the default theme colour was a dark ink that sat on
	# the 0.1/0.16/0.18 fill at well under 2:1.
	b.add_theme_color_override("font_color", Color(0.94, 0.89, 0.76))
	return b


## Small round icon button: 110 base px disc (M10b: parchment with ink glyphs; the icon
## renders 64 px inside it). M14d (rank 5): 96 -> 110. The spec's 48 dp floor is 110.4
## authored px on the tablet (scale 2.300, 2.125 px/dp), so 96 measured 41.7 dp and was
## below it; 110 px is 47.7 dp authored, 55.6 dp panel-measured at the min axis. The old
## 120 px pill row stays untouched behind --hudclassic for scripts/prim_ab.sh.
func _hud_btn(text: String, kind: String) -> Button:
	if classic_hud:
		return _round_btn(text)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(110, 110)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(HUD_PARCH.r, HUD_PARCH.g, HUD_PARCH.b, 0.94)
	sb.set_corner_radius_all(55)
	sb.set_border_width_all(2)
	sb.border_color = HUD_BORDER
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	var sbp := StyleBoxFlat.new()
	sbp.bg_color = Color(0.86, 0.79, 0.63, 0.96)
	sbp.set_corner_radius_all(55)
	sbp.set_border_width_all(2)
	sbp.border_color = HUD_BORDER
	b.add_theme_stylebox_override("pressed", sbp)
	# TALK is the one disc that carries words in shipped mode (set_talk above); ink, because
	# the disc is parchment now. Icon-only discs never draw text, so this only matters there.
	b.add_theme_color_override("font_color", HUD_INK)
	b.icon = _icon_tex(kind, HUD_INK)
	b.expand_icon = false
	b.set_meta("hud_label", text)
	return b


## Icons are Image draws (the bundled font carries no dingbats - probed with get_string_size
## against a private-use codepoint). Drawn at 3x and box-downsampled for soft edges. One
## ink colour for every HUD glyph (M10b); "count" is the counter's discovery stamp, "map"
## survives for the classic pill arm.
func _icon_tex(kind: String, col: Color) -> ImageTexture:
	const N := 192
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var w := col
	var e := Color(0, 0, 0, 0)
	match kind:
		"book":
			# page with text lines (two bars on a base read as a bar chart)
			img.fill_rect(Rect2i(44, 36, 104, 120), w)
			img.fill_rect(Rect2i(60, 62, 72, 10), e)
			img.fill_rect(Rect2i(60, 90, 72, 10), e)
			img.fill_rect(Rect2i(60, 118, 52, 10), e)
		"map":
			# treasure map: a page with a bold X (ring+slash reads as a prohibition sign, cross as a crosshair)
			img.fill_rect(Rect2i(40, 44, 112, 104), w)
			_line(img, Vector2(66, 70), Vector2(126, 124), 14.0, e)
			_line(img, Vector2(126, 70), Vector2(66, 124), 14.0, e)
			_disc(img, Vector2(118, 62), 10.0, w)
		"gear":
			# tabs overlap the ring (centre distance ~52 = the ring radius) - detached teeth read as a glitch
			for t in [Rect2i(84, 24, 24, 30), Rect2i(84, 138, 24, 30), Rect2i(24, 84, 30, 24), Rect2i(138, 84, 30, 24), Rect2i(47, 47, 24, 24), Rect2i(121, 47, 24, 24), Rect2i(47, 121, 24, 24), Rect2i(121, 121, 24, 24)]:
				img.fill_rect(t, w)
			_disc(img, Vector2(96, 96), 52.0, w)
			_disc(img, Vector2(96, 96), 24.0, e)
		"jump":
			# double chevron: a lone caret read as "collapse/scroll-up" on review
			_line(img, Vector2(56, 92), Vector2(96, 52), 14.0, w)
			_line(img, Vector2(96, 52), Vector2(136, 92), 14.0, w)
			_line(img, Vector2(56, 138), Vector2(96, 98), 14.0, w)
			_line(img, Vector2(96, 98), Vector2(136, 138), 14.0, w)
		"talk":
			_disc(img, Vector2(96, 82), 50.0, w)
			_disc(img, Vector2(96, 82), 36.0, e)
			img.fill_rect(Rect2i(76, 112, 26, 8), w)
			img.fill_rect(Rect2i(76, 120, 18, 8), w)
			img.fill_rect(Rect2i(76, 128, 10, 8), w)
		"pause":
			# The universal two bars, as tall as the jump chevrons' span.
			img.fill_rect(Rect2i(62, 50, 24, 92), w)
			img.fill_rect(Rect2i(106, 50, 24, 92), w)
		"count":
			# The discovery stamp for the counter: a filled disc with a four-point star
			# punched out (the landmark language of the atlas, at text size).
			_disc(img, Vector2(96, 96), 58.0, w)
			var pts: Array[Vector2] = [Vector2(96, 44), Vector2(112, 80), Vector2(148, 96),
				Vector2(112, 112), Vector2(96, 148), Vector2(80, 112), Vector2(44, 96),
				Vector2(80, 80)]
			for i in 8:
				var a := pts[i]
				var b := pts[(i + 1) % 8]
				for yy in range(int(minf(a.y, b.y)), int(maxf(a.y, b.y)) + 1):
					for xx in range(int(minf(a.x, b.x)), int(maxf(a.x, b.x)) + 1):
						if _tri(Vector2(xx + 0.5, yy + 0.5), Vector2(96, 96), a, b):
							img.set_pixel(xx, yy, e)
	img.resize(64, 64, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r) - 1, int(c.y + r) + 2):
		for x in range(int(c.x - r) - 1, int(c.x + r) + 2):
			if Vector2(x + 0.5, y + 0.5).distance_to(c) <= r:
				img.set_pixel(x, y, col)


func _line(img: Image, a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var n := int(a.distance_to(b) * 2.0)
	for i in n + 1:
		_disc(img, a.lerp(b, float(i) / max(n, 1)), w / 2.0, col)


func _tri(p: Vector2, o: Vector2, a: Vector2, b: Vector2) -> bool:
	# Point-in-triangle (o,a,b) for the counter glyph's punched-out star.
	var d1 := (p - a).cross(o - a)
	var d2 := (p - b).cross(a - b)
	var d3 := (p - o).cross(b - o)
	var neg := (d1 < 0.0) or (d2 < 0.0) or (d3 < 0.0)
	var pos := (d1 > 0.0) or (d2 > 0.0) or (d3 > 0.0)
	return not (neg and pos)


## The stamina ring around the jump button - same calm-while-full, amber-to-hot semantics as
## the old band, just attached to the thing that spends it.
func _draw_player_dot(dot: Control) -> void:
	dot.draw_circle(Vector2(10, 10), 8.0, Color(0.97, 0.95, 0.90, 0.95))
	dot.draw_circle(Vector2(10, 10), 5.5, Color(0.85, 0.24, 0.14))


func _draw_stam_ring(ring: Control) -> void:
	# Measured reality over authored intent: the button renders 120 px wide (icon + button
	# internals), so the ring centre and radius come from the parent's actual size - a
	# hard-coded 104 px centre left the arc visibly detached from the rim. M10b: the empty
	# track is a whisper of ink on the parchment disc (the white track disappeared into it);
	# _redraw_n[2] counts draws for the REDRAW line.
	_redraw_n[2] += 1
	var btn := ring.get_parent() as Control
	var half := btn.size.x / 2.0
	var c := -ring.position + Vector2(half, half)
	var r := half + 1.0
	ring.draw_arc(c, r, 0.0, TAU, 64, Color(HUD_INK.r, HUD_INK.g, HUD_INK.b, 0.16), 7.0, true)
	if _stam_k > 0.001:
		var col := Color(0.96, 0.86, 0.58, 0.85).lerp(Color(0.93, 0.44, 0.28, 0.95), 1.0 - _stam_k)
		ring.draw_arc(c, r, -PI / 2.0, -PI / 2.0 + TAU * _stam_k, 64, col, 7.0, true)


func _draw_map_marks(mc: Control) -> void:
	# M8: shape-coded find marks, drawn over the fog when Map marks = SHAPES. The red stamp
	# stays underneath (the save owns it); this overlay adds a category SHAPE per mark, in
	# dark ink with a paper keyline so it reads on both parchment and open water. Shape
	# first, colour second: a player who cannot separate the reds still reads the map.
	var ink := Color(0.16, 0.11, 0.06, 0.95)
	var key := Color(0.96, 0.92, 0.82, 0.95)
	var r := 5.5
	for id in Atlas.landmarks:
		var l: Dictionary = Atlas.landmarks[id]
		var m := Vector2(Island.world_to_map(float(l.x), float(l.z))) * (MAP_BASE / float(Island.MAP_SIZE))
		var pts := PackedVector2Array()
		match String(Island.entry_by_id(String(id)).get("cat", "")):
			"Views":     # triangle
				pts = PackedVector2Array([m + Vector2(0, -r - 1), m + Vector2(r + 1, r * 0.8), m + Vector2(-r - 1, r * 0.8)])
			"Curios":    # square
				pts = PackedVector2Array([m + Vector2(-r, -r), m + Vector2(r, -r), m + Vector2(r, r), m + Vector2(-r, r)])
			"Creatures": # diamond
				pts = PackedVector2Array([m + Vector2(0, -r - 1.5), m + Vector2(r + 1.5, 0), m + Vector2(0, r + 1.5), m + Vector2(-r - 1.5, 0)])
			_:           # Places (and anything else): circle, drawn below
				pts = PackedVector2Array()
		if pts.is_empty():
			mc.draw_circle(m, r + 1, key)
			mc.draw_circle(m, r, ink)
		else:
			pts.append(pts[0])   # close the keyline stroke
			mc.draw_polyline(pts, key, 3.0)
			pts.remove_at(pts.size() - 1)
			mc.draw_colored_polygon(pts, ink)


func _round_btn(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(120, 120)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.10, 0.12, 0.80)
	sb.set_corner_radius_all(60)
	sb.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_font_size_override("font_size", 22)
	return b


func _label_shadow(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("outline_size", 6)


func _panel(title: String) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(center)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(700, 600)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.89, 0.76, 0.97)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.55, 0.44, 0.30, 0.9)
	sb.set_content_margin_all(22)
	pc.add_theme_stylebox_override("panel", sb)
	center.add_child(pc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	pc.add_child(box)
	var head := Label.new()
	head.text = tr(title)
	head.add_theme_font_size_override("font_size", 34)
	head.add_theme_color_override("font_color", Color(0.25, 0.18, 0.10))
	box.add_child(head)
	# ink rule under the header: journal and atlas are pages, not dialogs
	var rule := ColorRect.new()
	rule.color = Color(0.34, 0.24, 0.14, 0.7)
	rule.custom_minimum_size = Vector2(0, 2)
	box.add_child(rule)
	return box


func _build_fullmap() -> void:
	# M8 three-aspect layout fix: the atlas VBox (header, rule, map, readback line,
	# travel line, two-line legend, CLOSE, six 14 px separations, margins and border)
	# measures 366 px of chrome around the map area, so the authored 560 map makes the
	# panel ~926 tall and EVERY surface clipped (720 desktop/16:9 leg, 800 tablet).
	# The map area now sizes from the viewport: panel = viewport - 32 (a 16 px margin
	# each side), floor 240. The map still zooms and pans, so a smaller default area
	# costs nothing; parchment, contours and the player marker are untouched.
	var vh: float = get_viewport().get_visible_rect().size.y
	if vh > 0.0:
		MAP_BASE = clampf(vh - 398.0, 240.0, MAP_BASE_REF)
		MAP_C = Vector2(MAP_BASE / 2.0, MAP_BASE / 2.0)
		print("ATLAS fit base_height=%.0f map=%d" % [vh, int(MAP_BASE)])
	var box := _panel(tr("atlas.title"))
	_atlas_head = box.get_child(0) as Label
	fullmap = box.get_parent().get_parent()   # the CenterContainer
	fullmap.visible = false
	# The map area is one Control: zoom is its scale, pan is its position, so pinch and drag
	# are GPU-side transforms of a single texture. No image work ever runs per frame - the
	# texture itself only changes when the fog does, which walking already causes.
	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(0, MAP_BASE)
	box.add_child(center)
	fullmap_holder = Control.new()
	fullmap_holder.custom_minimum_size = Vector2(MAP_BASE, MAP_BASE)
	center.add_child(fullmap_holder)
	fullmap_view = Control.new()
	fullmap_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	fullmap_view.pivot_offset = MAP_C
	fullmap_view.mouse_filter = Control.MOUSE_FILTER_STOP
	fullmap_view.gui_input.connect(_on_map_view_gui)
	fullmap_holder.add_child(fullmap_view)
	fullmap_base = TextureRect.new()
	_preview_tex(fullmap_view, fullmap_base, false)
	fullmap_fog = TextureRect.new()
	_preview_tex(fullmap_view, fullmap_fog, true)
	player_dot = Control.new()   # round pin, white keyline - a red square vanished into the ink contours
	player_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player_dot.size = Vector2(20, 20)
	player_dot.draw.connect(_draw_player_dot.bind(player_dot))
	fullmap_view.add_child(player_dot)
	# M8 colorblind-safe marks: a shape-coded overlay over the fog, inside fullmap_view so
	# zoom and pan ride along for free. Hidden unless the Map marks row says SHAPES; the
	# fog image itself is never touched, so the save and the classic atlas look identical.
	map_marks = Control.new()
	map_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Manual-size/position instead of anchors: fullmap_view lays out nothing, and a draw
	# callback on a zero-rect Control is not guaranteed to run every queue_redraw.
	map_marks.position = Vector2.ZERO
	map_marks.size = Vector2(MAP_BASE, MAP_BASE)
	map_marks.visible = false
	map_marks.draw.connect(_draw_map_marks.bind(map_marks))
	fullmap_view.add_child(map_marks)
	# Tap a stamped mark and it reads back: name and region, in small type under the map.
	inspect_label = Label.new()
	inspect_label.add_theme_font_size_override("font_size", 22)
	inspect_label.add_theme_color_override("font_color", Color(0.30, 0.24, 0.16))
	inspect_label.text = tr("atlas.tap_hint")
	box.add_child(inspect_label)
	# Fast travel rows: built only while standing at a found table, one per other found table.
	travel_hint = Label.new()
	travel_hint.add_theme_font_size_override("font_size", 20)
	travel_hint.add_theme_color_override("font_color", Color(0.42, 0.36, 0.28))
	travel_hint.visible = false
	box.add_child(travel_hint)
	travel_box = VBoxContainer.new()
	travel_box.add_theme_constant_override("separation", 8)
	box.add_child(travel_box)
	region_legend = Label.new()
	region_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	region_legend.add_theme_font_size_override("font_size", 20)
	region_legend.add_theme_color_override("font_color", Color(0.4, 0.34, 0.27))
	box.add_child(region_legend)
	var close := _btn(tr("ui.btn.close"))
	close.pressed.connect(_toggle_fullmap)
	box.add_child(close)
	_atlas_close = close
	_make_footer(close.get_parent())
	set_region_legend("isle")
	_atlas_box = box   # re-measured against the REAL layout each time the sheet opens
	# The panel's own resized signal is the one trustworthy "layout happened" moment
	# (first draw at boot, or a text rescale with the sheet open); the fit check runs
	# from it and needs no waiting.
	(box.get_parent() as Control).resized.connect(_atlas_fit_check)


func _toggle_fullmap() -> void:
	fullmap.visible = not fullmap.visible
	journal.visible = false
	if fullmap.visible:
		refresh_travel(true)
		if map_marks != null and map_marks.visible:
			map_marks.queue_redraw()   # M8: newest finds since last open
		_atlas_fit_check()
	_ui_open_sound()
	# M10b: a panel up means the pause rows (or nothing) own focus, not the discs.
	_set_cluster_focus(not (fullmap.visible or journal.visible or _settings_open or _pause_open))


func _atlas_fit_check() -> void:
	# M8 three-aspect + large-text fit. _build_fullmap sizes the map from a fixed chrome
	# estimate, but at ES x1.18 the wrapped legend lines grow the sheet and the estimate
	# left it over tall (the first es-large frame measured 739 paper px on the rim row).
	# Everything measurable BEFORE layout is a lie: the hidden panel reports a fully-
	# wrapped-at-minimum-width fiction (2544 px for a 640 px sheet) and frame-count waits
	# exhaust before the world's first draw when the atlas opens at boot (--mapopen). So
	# this runs from the panel's OWN resized signal - the moment layout really happened,
	# at first draw or after a text rescale - and synchronously from _toggle_fullmap for
	# sheets that were already laid out. The LAST CHILD's bottom in canvas coordinates
	# is the number the renderer cannot fake once the sheet is centred (bottom <=
	# MAP_BASE means not centred yet, that is the pre-layout collapse); the panel bottom
	# is 25 px below it, and the sheet being centred, one px off the map lifts the panel
	# by half a px: over = 2 * (bottom - (vh - 41)). It feeds the map, which still zooms
	# and pans; resized re-fires on the new layout and the next pass prints `ok`.
	if fullmap == null or not fullmap.visible or _atlas_box == null:
		return
	var vh: float = get_viewport().get_visible_rect().size.y
	if vh <= 0.0 or _atlas_box.get_child_count() == 0:
		return
	var last := _atlas_box.get_child(_atlas_box.get_child_count() - 1) as Control
	if last == null:
		return
	var bottom: float = last.get_global_transform_with_canvas().origin.y + last.size.y
	if bottom <= MAP_BASE:
		return   # not centred yet; resized will call this again when it happens
	var over: float = 2.0 * (bottom - (vh - 41.0))
	if over <= 1.0:
		print("ATLAS refit ok (sheet bottom=%.0f vh=%.0f map=%d)" % [bottom, vh, int(MAP_BASE)])
		return
	var nm: float = maxf(200.0, MAP_BASE - over)
	if nm >= MAP_BASE:
		print("ATLAS refit stuck at floor (bottom=%.0f vh=%.0f map=%d)" % [bottom, vh, int(MAP_BASE)])
		return
	MAP_BASE = nm
	MAP_C = Vector2(MAP_BASE / 2.0, MAP_BASE / 2.0)
	var holder_center := fullmap_holder.get_parent() as Control
	if holder_center != null:
		holder_center.custom_minimum_size = Vector2(0, MAP_BASE)
	fullmap_holder.custom_minimum_size = Vector2(MAP_BASE, MAP_BASE)
	map_marks.size = Vector2(MAP_BASE, MAP_BASE)
	print("ATLAS refit -%.0f map=%d (sheet bottom=%.0f vh=%.0f)" % [over, int(MAP_BASE),
			bottom, vh])


func open_atlas() -> void:
	## Open the atlas from code; the travel rows build themselves on the next refresh.
	if fullmap == null or fullmap.visible:
		return
	_toggle_fullmap()


func close_atlas() -> void:
	if fullmap == null or not fullmap.visible:
		return
	_toggle_fullmap()


func atlas_travel(to_id: String) -> void:
	## The exact path the atlas's travel button follows: ask the world, which re-checks the
	## feet, the discovery and the ground on the far side before anything moves.
	if world == null:
		return
	if world.fast_travel(to_id):
		refresh_travel(true)
	else:
		show_toast(tr("atlas.travel_refused"))


func refresh_travel(force: bool) -> void:
	## Offer travel to every found table but the one underfoot. An undiscovered table offers
	## nothing - no ghost button, no greyed line: from the chart's view it is not there yet.
	if world == null or travel_box == null:
		return
	var near_id: String = world.near_table()
	var found := PackedStringArray()
	for id in world.table_ids():
		if SaveService.is_found(String(id)):
			found.append(String(id))
	var offers := PackedStringArray()
	if found.size() > 1:
		for id in found:
			if id != near_id:
				offers.append(id)
	var sig := near_id + "|" + ",".join(found)
	if not force and sig == _travel_sig:
		return
	_travel_sig = sig
	for c in travel_box.get_children():
		c.free()
	travel_hint.visible = false
	if found.is_empty():
		travel_hint.text = tr("atlas.travel_find_post")
		travel_hint.visible = true
	elif near_id == "":
		travel_hint.text = tr("atlas.travel_stand_table")
		travel_hint.visible = true
	else:
		for id in offers:
			var e := Island.entry_by_id(id)
			var b := _btn(tr("atlas.travel_go") + "  " + tr(String(e.name)))
			b.custom_minimum_size = Vector2(0, 52)
			b.pressed.connect(atlas_travel.bind(id))
			travel_box.add_child(b)
	print("ATLAS travel near=%s offered=%s found=%d of %d tables" % [
		near_id, ",".join(offers), found.size(), world.table_ids().size()])


# ------------------------------------------------------------- the atlas's touch model
## Pinch zoom (two fingers), drag to pan (one finger, or a held mouse button), and a tap that
## reads the stamped mark under it. On desktop the wheel stands in for the pinch. All three
## only touch the map view's scale and position - see _build_fullmap - so a held panel costs
## the renderer what a single texture costs while the island renders behind it.

func _on_map_view_gui(ev: InputEvent) -> void:
	if ev is InputEventScreenTouch:
		if ev.pressed:
			# ScreenTouch carries no position, so the first drag delivers the finger's spot;
			# a purely still finger never moves, and a still finger never pans either.
			_map_fingers[ev.index] = {p = Vector2(INF, INF), m = 0.0}
			if _map_fingers.size() == 2:
				var ps := _two_fingers()
				if ps[0] != Vector2(INF, INF) and ps[1] != Vector2(INF, INF):
					_map_pinch_d = ps[0].distance_to(ps[1])
					_map_pinch_mid = (ps[0] + ps[1]) * 0.5
		else:
			if _map_fingers.has(ev.index):
				var f: Dictionary = _map_fingers[ev.index]
				_map_fingers.erase(ev.index)
				if _map_fingers.is_empty():
					_map_pinch_d = 0.0
					if float(f.m) < 10.0:
						_map_tap_at(f.p)
				elif _map_fingers.size() == 1:
					_map_pinch_d = 0.0
	elif ev is InputEventScreenDrag:
		if _map_fingers.has(ev.index):
			var f: Dictionary = _map_fingers[ev.index]
			f.p = ev.position
			f.m = float(f.m) + ev.relative.length()
			_map_fingers[ev.index] = f
			if _map_fingers.size() == 2:
				var ps := _two_fingers()
				if ps[0] == Vector2(INF, INF) or ps[1] == Vector2(INF, INF):
					return
				var d: float = ps[0].distance_to(ps[1])
				var mid: Vector2 = (ps[0] + ps[1]) * 0.5
				if _map_pinch_d > 1.0:
					map_zoom_at(d / _map_pinch_d, mid)
				map_pan_by(mid - _map_pinch_mid)
				_map_pinch_d = d
				_map_pinch_mid = mid
			elif _map_fingers.size() == 1:
				map_pan_by(ev.relative)
	elif ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				# Desktop stand-in for the pinch: the same anchored zoom, one gesture short
				# of a finger, which is how the panel gets tested at a desk.
				map_zoom_at(1.18, ev.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				map_zoom_at(1.0 / 1.18, ev.position)
			MOUSE_BUTTON_LEFT:
				if ev.pressed:
					_map_mouse = {pos = ev.position, pan = _map_pan}
				else:
					if _map_mouse.has("pos"):
						var p0: Vector2 = _map_mouse["pos"]
						if p0.distance_to(ev.position) < 7.0:
							map_tap(ev.position)
					_map_mouse = {}
	elif ev is InputEventMouseMotion:
		if _map_mouse.has("pos") and (ev.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			var p0: Vector2 = _map_mouse["pos"]
			var pan0: Vector2 = _map_mouse["pan"]
			_map_pan = _clamp_pan(pan0 + (ev.position - p0))
			_apply_map_view()


func _two_fingers() -> Array:
	var ks := _map_fingers.keys()
	return [_map_fingers[ks[0]].p, _map_fingers[ks[1]].p]


func map_zoom_at(f: float, s: Vector2) -> void:
	## Zoom by f centred on point s (map-area coordinates): the mark under a finger stays
	## under the finger while the rest of the world leans in.
	var z2 := clampf(_map_zoom * f, MAP_ZMIN, MAP_ZMAX)
	if z2 == _map_zoom:
		return
	_map_pan = (s - MAP_C) - (z2 / _map_zoom) * ((s - MAP_C) - _map_pan)
	_map_zoom = z2
	_apply_map_view()


func map_pan_by(d: Vector2) -> void:
	_map_pan = _clamp_pan(_map_pan + d)
	_apply_map_view()


## Where a world point sits in map-area coordinates under the current zoom and pan - the
## same arithmetic a tap inverts, which is how the dev pass aims a tap at a stamp.
func map_screen_of_world(wx: float, wz: float) -> Vector2:
	var m := Vector2(Island.world_to_map(wx, wz)) * (MAP_BASE / float(Island.MAP_SIZE))
	return MAP_C + (m - MAP_C) * _map_zoom + _map_pan


func map_tap(s: Vector2) -> void:
	## Read what is stamped under the tap: invert zoom and pan to map pixels, then look for
	## the nearest registered landmark. A miss just clears the note; the map keeps its place.
	_map_tap_at(s)


func _map_tap_at(s: Vector2) -> void:
	if s == Vector2(INF, INF) or world == null:
		return
	var m := (s - MAP_C - _map_pan) / _map_zoom + MAP_C
	var mpx := m * (float(Island.MAP_SIZE) / MAP_BASE)
	var tol := 14.0 * (float(Island.MAP_SIZE) / MAP_BASE)
	var best := ""
	var bestd := tol
	for id in Atlas.landmarks:
		var l: Dictionary = Atlas.landmarks[id]
		var d := mpx.distance_to(Vector2(Island.world_to_map(float(l.x), float(l.z))))
		if d < bestd:
			bestd = d
			best = String(id)
	if best != "":
		# M12: residents and rituals are registered with the Atlas by their own ids, which
		# are not discoverables - entry_by_id returns {} for them, so the inspect falls
		# back to the name and region the registration carried. Discoverable taps keep
		# taking the entry path unchanged.
		var e := Island.entry_by_id(best)
		var nk := String(e.name)
		var rg := String(e.get("region", "isle"))
		if nk == "":
			var l: Dictionary = Atlas.landmarks.get(best, {})
			nk = String(l.get("name", ""))
			rg = String(l.get("region", rg))
		_inspect_name = nk
		inspect_label.text = tr("atlas.inspect") % [tr(nk), tr(Island.region_name(rg))]
		print("ATLAS inspect=\"%s\" region=%s id=%s d=%.1f" % [
			nk, rg, best, bestd])
	else:
		_inspect_name = ""
		inspect_label.text = tr("atlas.tap_hint")
		print("ATLAS inspect=none")


func _clamp_pan(p: Vector2) -> Vector2:
	# The chart may wander off the panel a little, never so far it cannot find its way home.
	var lim := MAP_C.x * (_map_zoom - 1.0) + 80.0
	return Vector2(clampf(p.x, -lim, lim), clampf(p.y, -lim, lim))


func _apply_map_view() -> void:
	if fullmap_view == null:
		return
	_map_zoom = clampf(_map_zoom, MAP_ZMIN, MAP_ZMAX)
	_map_pan = _clamp_pan(_map_pan)
	fullmap_view.scale = Vector2(_map_zoom, _map_zoom)
	fullmap_view.position = _map_pan


func map_zoom_now() -> float:
	return _map_zoom


func map_pan_now() -> Vector2:
	return _map_pan


func map_inspect_name() -> String:
	return _inspect_name


## The HUD is authored in a 1280x720 base space and stretched onto the panel by Godot, so
## any arithmetic on `wm size` lands somewhere else. Map a control through the real canvas
## transform and the stretch scale instead; this is what the device gate taps by.
func _ui_scale() -> float:
	var base := get_viewport().get_visible_rect().size
	var win := get_window().size
	if base.x > 0.0 and base.y > 0.0 and win.x > 0 and win.y > 0:
		return minf(float(win.x) / base.x, float(win.y) / base.y)
	return 1.0


func _hud_fit_report() -> void:
	# M14d acceptance instrument: "no overlapping buttons at default and LARGE text size"
	# must be measurable, not eyeballed. Reports, in window px, every visible HUD control's
	# rect, every visible pair whose rects intersect by more than 4 px^2, and any rect that
	# leaves the viewport. The frames show the same thing; this line is what a harness greps.
	var winsize := get_viewport().get_visible_rect().size   # authored base space, like the rects
	var names := ["journal", "settings", "pause", "jump"]
	var ctrls: Array = [hud_journal, hud_settings, hud_pause, hud_jump]
	for i in [talk_btn, rit_btn, act_btn]:
		if i != null and i.visible:
			names.append(String(i.get_meta("hud_label")))
			ctrls.append(i)
	if _fu_row != null and _fu_row.visible:
		for p in _fu_row.get_children():
			var lab := (p as PanelContainer).get_child(0) as Label
			names.append("word_" + String(lab.text).to_lower())
			ctrls.append(p)
	var rects: Array = []
	var parts := PackedStringArray()
	for c in ctrls:
		var r: Rect2 = (c as Control).get_global_rect()
		rects.append(r)
		parts.append("%s=%d,%d,%dx%d" % [names[rects.size() - 1], int(r.position.x), int(r.position.y),
			int(r.size.x), int(r.size.y)])
	var bad := 0
	for i in rects.size():
		for j in range(i + 1, rects.size()):
			var inter: Rect2 = (rects[i] as Rect2).intersection(rects[j] as Rect2)
			if not inter.has_area() or inter.get_area() <= 4.0:
				continue
			bad += 1
			print("HUDFIT OVERLAP %s/%s area=%.0f" % [names[i], names[j], inter.get_area()])
		var r2: Rect2 = rects[i]
		if r2.position.x < -0.5 or r2.position.y < -0.5 or r2.end.x > winsize.x + 0.5 or r2.end.y > winsize.y + 0.5:
			bad += 1
			print("HUDFIT OFFSCREEN %s win=%dx%d" % [names[i], winsize.x, winsize.y])
	print("HUDFIT rects=%d bad=%d win=%dx%d" % [rects.size(), bad, winsize.x, winsize.y])
	print(" ".join(parts))


func _screen_pt(ctl: Control) -> Vector2:
	if ctl == null or not ctl.is_inside_tree():
		# M10b: the shipped cluster has no atlas disc, and hud_atlas lives off-tree in that
		# mode; report -1,-1 rather than a lying 0,0 that a gate could try to tap.
		return Vector2(-1.0, -1.0)
	var c := ctl.get_canvas_transform() * ctl.get_global_rect().get_center()
	var sc := _ui_scale()
	return Vector2(c.x * sc, c.y * sc)


func open_journal() -> void:
	## Open the Field Journal from code (dev capture, and later any "press to read" prompt).
	if journal != null and not journal.visible:
		_toggle_journal()


func _toggle_journal() -> void:
	journal.visible = not journal.visible
	fullmap.visible = false
	if journal.visible:
		_rebuild_journal()
		journal_report()
		# First-use labels retire when the disc they caption is used, and the device gate
		# (check [15]/[16], M10b) proves the journal's ATLAS row really lands where the
		# engine says it does before it taps there.
		_fu_dismiss("journal")
		_report_atlas_row()
	if journal.visible:
		_ui_open_sound()
	_set_cluster_focus(not (fullmap.visible or journal.visible or _settings_open or _pause_open))


func _report_atlas_row() -> void:
	# ATLASPOINT: where the journal's own ATLAS row sits after layout. The cluster no
	# longer carries an atlas disc (M10b folded it into journal navigation), so the gate
	# taps this instead of the old UPOINT atlas= coordinate in checks [15]/[16].
	if _journal_atlas == null or not journal.visible:
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if _journal_atlas == null or not is_instance_valid(_journal_atlas) or not journal.visible:
		return
	var p := _screen_pt(_journal_atlas)
	print("ATLASPOINT journal_atlas=%d,%d" % [int(p.x), int(p.y)])


func _build_journal() -> void:
	var box := _panel(tr("journal.title"))
	_journal_head = box.get_child(0) as Label
	journal = box.get_parent().get_parent()
	journal.visible = false
	var scroll := ScrollContainer.new()
	scroll.clip_contents = true   # entries must not paint under the CLOSE button
	# M14c rank 5: horizontal scroll off, so the prose children get the panel width and
	# the autowrap labels actually wrap instead of running off behind an x-scrollbar.
	# Vertical stays: long region lists must still scroll, and the fit checks measure the
	# panel against the viewport height.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(640, 420)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	journal_box = VBoxContainer.new()
	journal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_box.add_theme_constant_override("separation", 10)
	scroll.add_child(journal_box)
	# M10b: the thumb cluster dropped its atlas disc, so journal navigation carries it:
	# row 0 of the book opens the same full map the L1/R1 pad keys and the old disc did.
	_journal_atlas = _btn(tr("ui.hud.atlas_page"))
	_journal_atlas.pressed.connect(func() -> void:
		_fu_dismiss("atlas")
		_toggle_fullmap())
	journal_box.add_child(_journal_atlas)
	_journal_scroll = scroll
	var close := _btn(tr("ui.btn.close"))
	close.pressed.connect(_toggle_journal)
	box.add_child(close)
	_journal_close = close
	_make_footer(close.get_parent())


func _rebuild_journal() -> void:
	for c in journal_box.get_children():
		# M10b: the ATLAS row lives in journal_box but is NOT rebuilt - it is the one
		# child the panel keeps across opens, so freeing it would break _report_atlas_row
		# and the gate's ATLASPOINT tap on every reopen after the first.
		if c == _journal_atlas:
			continue
		c.queue_free()
	# M11: "Today on the island" sits at the very top - the daily layer is the first
	# thing a returning player checks. Rows derive from SaveService.rituals + the clock
	# (the world's saved `day`, the one counter the HUD also reads), never a stored
	# availability flag.
	var today_day: int = int(world.day) if world != null else 1
	var today := Label.new()
	today.text = tr("journal.today.title")
	today.add_theme_font_size_override("font_size", 26)
	today.add_theme_color_override("font_color", Color(0.45, 0.26, 0.08))
	journal_box.add_child(today)
	for d in Rituals.all_rituals():
		var rid := String(d.id)
		var st := SaveService.ritual_state(rid, today_day)
		var row := Label.new()
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var status := tr("journal.today.done") if st == "done_today" else tr("journal.today.available")
		# M12: five rituals across five regions, so the row names its region (the
		# resident rows' suffix precedent) - the book answers "what is happening
		# where" before you have been there.
		row.text = "    %s  -  %s, %s  -  %s" % [tr(Rituals.title_key(rid)), status,
			tr(Rituals.count_key(rid)) % [SaveService.ritual_count(rid)],
			tr(Island.region_name(String(d.region)))]
		row.add_theme_font_size_override("font_size", 22)
		row.add_theme_color_override("font_color", Color(0.35, 0.30, 0.24))
		journal_box.add_child(row)
		if st == "done_today":
			# The ritual's one journal note, right under its state line.
			var note := Label.new()
			note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			note.text = "        " + tr(Rituals.note_key(rid))
			note.add_theme_font_size_override("font_size", 20)
			note.add_theme_color_override("font_color", Color(0.42, 0.36, 0.28))
			journal_box.add_child(note)
	# Greppable verdict for the device gate: the Today page really derived its row
	# from rituals + the clock (not just "the journal drew"). The harbor_soup pair
	# stays the row's PREFIX (the M11 gate greps it byte-identical); M12's four new
	# rituals append after it as " id=state:count", so the same line proves all five
	# derive from the same day.
	var extra := PackedStringArray()
	for d in Rituals.all_rituals():
		var xid := String(d.id)
		if xid == Rituals.SOUP_ID:
			continue
		extra.append("%s=%s:%d" % [xid, SaveService.ritual_state(xid, today_day),
			SaveService.ritual_count(xid)])
	print("JOURNALTODAY harbor_soup=%s count=%d%s" % [
		SaveService.ritual_state(Rituals.SOUP_ID, today_day),
		SaveService.ritual_count(Rituals.SOUP_ID),
		"" if extra.is_empty() else " " + " ".join(extra)])
	# Region by region: the journal is a record of where you have been, not just of what the
	# categories were. A region you have not set foot in still shows its empty columns.
	for r in Island.REGIONS:
		var rid := String(r.id)
		var head := Label.new()
		var rmet := 0
		var rdone := 0
		for rr in Island.RESIDENTS:
			if String(rr.get("region", "isle")) == rid and SaveService.is_met(String(rr.id)):
				rmet += 1
		for d in Rituals.all_rituals():
			if String(d.region) == rid and SaveService.ritual_count(String(d.id)) > 0:
				rdone += 1
		head.text = "%s  -  %s: %d / %d  -  %s: %d" % [
			tr("journal.region_header") % [tr(String(r.name)).to_upper(),
				region_found(rid), Island.region_count(rid)],
			tr("journal.residents_met").to_upper(), rmet,
			_resident_region_count(rid),
			tr("ritual.panel.title").to_upper(), rdone]
		head.add_theme_font_size_override("font_size", 26)
		head.add_theme_color_override("font_color", Color(0.30, 0.20, 0.08))
		journal_box.add_child(head)
		var blurb := Label.new()
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blurb.text = "    " + tr(String(r.blurb))
		blurb.add_theme_font_size_override("font_size", 20)
		blurb.add_theme_color_override("font_color", Color(0.42, 0.36, 0.28))
		journal_box.add_child(blurb)
	var cats := ["Places", "Views", "Curios", "Creatures"]
	for cat in cats:
		var h := Label.new()
		h.text = tr("journal.cat." + cat.to_lower()).to_upper()
		h.add_theme_font_size_override("font_size", 24)
		h.add_theme_color_override("font_color", Color(0.45, 0.26, 0.08))
		journal_box.add_child(h)
		for e in Island.DISCOVERABLES:
			if e.cat != cat:
				continue
			# Once there is more than one region, every entry says which one it belongs to:
			# "Lochan Grey - Greydown Moor" is somewhere to walk to, "Lochan Grey" is not.
			var reg := String(e.get("region", "isle"))
			var suffix := "" if Island.REGIONS.size() < 2 else "  -  " + tr(Island.region_name(reg))
			var row := VBoxContainer.new()
			var name_l := Label.new()
			name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if SaveService.is_found(e.id):
				name_l.text = tr(String(e.name)) + suffix
				name_l.add_theme_color_override("font_color", Color(0.16, 0.12, 0.08))
				row.add_child(name_l)
				var body := Label.new()
				body.text = "    " + tr(String(e.text))
				body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body.add_theme_font_size_override("font_size", 22)
				body.add_theme_color_override("font_color", Color(0.35, 0.30, 0.24))
				row.add_child(body)
			else:
				name_l.text = tr("journal.not_found")
				name_l.add_theme_color_override("font_color", Color(0.4, 0.36, 0.30))
				row.add_child(name_l)
			journal_box.add_child(row)

	# Residents after the four place categories, so the journal reads: what you found, then
	# who you met.
	_rebuild_residents()


func set_talk(on: bool, who: String) -> void:
	## Show or hide the contextual TALK button. While a conversation is open the same button
	## reads NEXT, so a thumb never has to move to advance a line.
	if talk_btn == null:
		return
	# M11: Pell's pot sits a few steps from his post, so TALK and the ritual prompt share
	# the anchor; while the pot's sheet is up the talk pill yields (a dialogue still wins
	# its own NEXT, which is why the guard is on _rit_open, not on dialogue state).
	# M12b: the shelf sheet holds the same claim on the anchor.
	# M14c rank 5: the intent is cached so a closing sheet can restore the pill (see
	# _set_corner_hud); a modal up hides the pill regardless of intent.
	_talk_want = (on or _dlg_open) and not _rit_open and not _shelf_open
	talk_btn.visible = _talk_want and not _modal_up()
	if _dlg_open:
		talk_btn.text = tr("ui.btn.next")
	else:
		talk_btn.text = tr("ui.hud.talk")


func open_dialogue(who: String, line: String, last: bool) -> void:
	# M9: the soft open answers the FIRST line only; every NEXT re-calls this function
	# and the line-advance blip (world.gd) owns those, so a conversation never doubles.
	# The same first-open moment starts the -6 dB music duck; close_dialogue restores it.
	# Ducking from here (not from world.on_talk_pressed) means EVERY dialogue opener,
	# including the dev _meet_all path, moves the bus through the one director function.
	if not _dlg_open:
		_ui_open_sound()
		var ad := get_node_or_null("/root/AudioDir")
		if ad != null:
			ad.dialogue_duck(true)
	_dlg_open = true
	dialogue.visible = true
	dlg_name.text = who
	dlg_line.text = line
	dlg_next.text = tr("ui.btn.finish") if last else tr("ui.btn.next")
	set_talk(true, who)


func close_dialogue() -> void:
	_dlg_open = false
	dialogue.visible = false
	var ad := get_node_or_null("/root/AudioDir")
	if ad != null:
		ad.dialogue_duck(false)
	set_talk(false, "")


func dialogue_open() -> bool:
	return _dlg_open


# ------------------------------------------------------------------- rituals (M11)
## The HUD half of Pell's soup pot (docs/SLICE-OF-LIFE.md). The world owns the state
## machine and hands this layer a snapshot; the panel's CONTENT lives in ritual_panel.gd
## and is rebuilt from that snapshot on every step, so the HUD never decides what is
## legal - it draws `available`/`done_today` and forwards presses, nothing else.

func ritual_prompt_pt() -> Vector2:
	return _screen_pt(rit_btn)


func set_ritual(on: bool, state: String) -> void:
	## The contextual TEND/LOOK prompt, same anchor and rules as set_talk above.
	if rit_btn == null:
		return
	# An open dialogue owns the anchor (NEXT); the pot's own sheet keeps its prompt up.
	# M12b: so does the shelf sheet, and both hide the warmth prompt. M14c rank 5: the
	# intent is cached (see _set_corner_hud) so a modal closing re-shows the right pill,
	# and any full modal hides it regardless of intent.
	var want: bool = (on or _rit_open) and not _dlg_open and not _shelf_open
	_rit_want = want   # M14c rank 5: cached for the modal hide/restore, see _set_corner_hud
	var vis: bool = want and not _modal_up()
	# M13 funnel debug: one line per visibility CHANGE, --touchlog only, so the
	# mystery of taps falling through a "visible" prompt says which flag hid it.
	if _touch_log and vis != rit_btn.visible:
		print("TOUCHLOG rit vis=%d on=%d dlg=%d shelf=%d ritopen=%d" % [
			int(vis), int(on), int(_dlg_open), int(_shelf_open), int(_rit_open)])
	rit_btn.visible = vis
	rit_btn.text = tr("ui.hud.look") if state == "done_today" else tr("ui.hud.tend")


func open_ritual(st: Dictionary, cbs: Dictionary) -> void:
	## Show the pot's panel for one state snapshot. `cbs` carries the world's pick/stir/
	## ladle/skip callables; every press here goes straight back into them, so there is
	## exactly one state machine whether the tap came from touch, pad or the harness.
	if _rit_open:
		return
	_rit_cbs = cbs
	_paint_ritual(st)
	_rit_open = true
	_ui_open_sound()
	_set_cluster_focus(false)
	_report_ritual_row()


func refresh_ritual(st: Dictionary) -> void:
	## Re-draw an OPEN panel after a step (stir count, phase change). A closed panel
	## repaints at its next open, so the world may call this whenever it likes.
	if _rit_open:
		_paint_ritual(st)
		_report_ritual_row()


func close_ritual() -> void:
	if not _rit_open:
		return
	_rit_open = false
	print("RITUAL panel closed")   # the device gate's proof the LOOK sheet dismissed
	if _rit_center != null and is_instance_valid(_rit_center):
		_rit_center.queue_free()   # children go with it; _rit_buttons drops with the close
	_rit_center = null
	_rit_buttons = {}
	_rit_close = null
	_rit_cbs = {}
	_set_cluster_focus(not (fullmap.visible or journal.visible or _settings_open or _pause_open))
	# The prompt stays up (the pot is still right there); set_ritual keeps it visible
	# while the panel owns focus, so re-read the truth from the world on the next frame.


func ritual_open() -> bool:
	return _rit_open


func ritual_button(name: String) -> Button:
	## The harness (and nothing shipped) presses these: the same Buttons the panel builds.
	return _rit_buttons.get(name, null) as Button


# ------------------------------------------------------------- warmth prompts + shelf (M12b)
## The small hand of the warmth pass: one contextual prompt pill for the fifteen
## micro-interactions and for the shelf (READ), plus the parchment sheet the shelf
## opens. The world owns every decision; this layer only draws and forwards.

func act_prompt_pt() -> Vector2:
	return _screen_pt(act_btn)


func set_act(on: bool, verb_key: String) -> void:
	## The third prompt at the shared anchor. A dialogue (NEXT) or any open sheet owns
	## the anchor while it lives, exactly like set_ritual.
	if act_btn == null:
		return
	_act_want = on and not _dlg_open and not _rit_open and not _shelf_open   # M14c rank 5
	act_btn.visible = _act_want and not _modal_up()
	_act_verb = verb_key
	act_btn.text = tr(verb_key)


func open_shelf(keeps: Array, letters: Array) -> void:
	## The shelf sheet: every keepsake with its provenance line, every delivered letter
	## with a READ button. `keeps` rows are {name, prov}; `letters` rows are
	## {key, header}. Rows come from the world's restored state, so the sheet can never
	## list a thing the save does not carry.
	if _shelf_open:
		return
	_shelf_rows = {"keeps": keeps, "letters": letters}
	_paint_shelf()
	_shelf_open = true
	_ui_open_sound()
	_set_cluster_focus(false)
	_report_shelf_row()


func close_shelf() -> void:
	if not _shelf_open:
		return
	_shelf_open = false
	print("SHELF panel closed")   # the device gate's proof the sheet dismissed
	if _shelf_center != null and is_instance_valid(_shelf_center):
		_shelf_center.queue_free()
	_shelf_center = null
	_shelf_buttons = {}
	_shelf_close = null
	_set_cluster_focus(not (fullmap.visible or journal.visible or _settings_open
		or _pause_open or _rit_open))


func shelf_open() -> bool:
	return _shelf_open


func shelf_button(name: String) -> Button:
	## The harness (and the gate) presses these: the same Buttons a thumb taps.
	return _shelf_buttons.get(name, null) as Button


func _paint_shelf() -> void:
	if _shelf_center != null and is_instance_valid(_shelf_center):
		_shelf_center.queue_free()
	var box := _panel("ui.shelf.title")
	_shelf_center = box.get_parent().get_parent() as CenterContainer
	_shelf_center.mouse_filter = Control.MOUSE_FILTER_STOP   # a modal sheet, like journal
	var keeps: Array = _shelf_rows.get("keeps", [])
	var letters: Array = _shelf_rows.get("letters", [])
	# A player who finishes every story has ten keepsakes and ten letters: the rows do not
	# fit a tablet sheet, and an unbounded panel pushed its title off the top and its CLOSE
	# button off the bottom. The rows live in a scroll bounded by the viewport, with CLOSE
	# pinned below it, so the sheet is closable and the title readable at any save depth.
	var sc := ScrollContainer.new()
	sc.clip_contents = true
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(660, get_viewport().get_visible_rect().size.y * 0.62)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(sc)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	sc.add_child(body)
	var head := Label.new()
	head.text = tr("ui.shelf.keepsakes")
	head.add_theme_font_size_override("font_size", 26)
	head.add_theme_color_override("font_color", Color(0.45, 0.26, 0.08))
	body.add_child(head)
	if keeps.is_empty():
		var none := Label.new()
		none.text = tr("ui.shelf.empty")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(none)
	for row in keeps:
		var k: Dictionary = row
		var nm := Label.new()
		nm.text = tr(String(k.get("name", "")))
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nm.add_theme_font_size_override("font_size", 24)
		nm.add_theme_color_override("font_color", Color(0.16, 0.12, 0.08))
		body.add_child(nm)
		var pr := Label.new()
		pr.text = "    " + tr(String(k.get("prov", "")))
		pr.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pr.add_theme_font_size_override("font_size", 21)
		pr.add_theme_color_override("font_color", Color(0.35, 0.30, 0.24))
		body.add_child(pr)
	var lhead := Label.new()
	lhead.text = tr("ui.shelf.letters")
	lhead.add_theme_font_size_override("font_size", 26)
	lhead.add_theme_color_override("font_color", Color(0.45, 0.26, 0.08))
	body.add_child(lhead)
	if letters.is_empty():
		var nlet := Label.new()
		nlet.text = tr("ui.shelf.no_letters")
		nlet.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(nlet)
	for row in letters:
		var l: Dictionary = row
		var b := _btn(tr(String(l.get("header", ""))))
		var lkey := String(l.get("key", ""))
		b.pressed.connect(func() -> void:
			if world != null:
				world.on_letter_read(lkey))
		_shelf_buttons["read_" + lkey] = b
		body.add_child(b)
	_shelf_close = _btn(tr("ui.btn.close"))
	_shelf_close.pressed.connect(close_shelf)
	box.add_child(_shelf_close)


func _report_shelf_row() -> void:
	# SHELFPOINT: live button spots after two layout frames (the ATLASPOINT precedent).
	# The device gate taps the READ rows and CLOSE at these coordinates.
	if not _shelf_open or _shelf_center == null or not is_instance_valid(_shelf_center):
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not _shelf_open or _shelf_center == null or not is_instance_valid(_shelf_center):
		return
	var parts := PackedStringArray()
	for k in _shelf_buttons.keys():
		var p := _screen_pt(_shelf_buttons[k] as Control)
		parts.append("%s=%d,%d" % [k, int(p.x), int(p.y)])
	print("SHELFPOINT %s keeps=%d letters=%d close=%d,%d" % [
		" ".join(parts), int((_shelf_rows.get("keeps", []) as Array).size()),
		int((_shelf_rows.get("letters", []) as Array).size()),
		int(_screen_pt(_shelf_close).x), int(_screen_pt(_shelf_close).y)])


func _paint_ritual(st: Dictionary) -> void:
	_rit_last_st = st
	if _rit_center != null and is_instance_valid(_rit_center):
		_rit_center.queue_free()
	var box := _panel("ritual.panel.title")
	_rit_center = box.get_parent().get_parent() as CenterContainer
	_rit_center.mouse_filter = Control.MOUSE_FILTER_STOP   # a modal sheet, like journal
	_rit_buttons = RitualPanel.build(box, Callable(self, "_btn"), st, _rit_cbs,
		Callable(self, "tr"), _rit_err)
	_rit_close = _btn(tr("ui.btn.close"))
	_rit_close.pressed.connect(close_ritual)
	box.add_child(_rit_close)


func _rit_err(msg: String) -> void:
	## The panel builder refuses to draw an impossible state instead of guessing; say so
	## loudly in the log the gates grep, rather than showing the wrong sheet.
	printerr("FAIL %s" % msg)


func _report_ritual_row() -> void:
	# RITPANEL: where the panel's live buttons sit after two layout frames (the
	# ATLASPOINT precedent - coordinates before layout lie). The device gate taps these.
	if not _rit_open or _rit_center == null or not is_instance_valid(_rit_center):
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if not _rit_open or _rit_center == null or not is_instance_valid(_rit_center):
		return
	var parts := PackedStringArray()
	for k in _rit_buttons.keys():
		var p := _screen_pt(_rit_buttons[k] as Control)
		parts.append("%s=%d,%d" % [k, int(p.x), int(p.y)])
	print("RITPANEL state=%s %s close=%d,%d" % [String(_rit_last_st.get("state", "")),
		" ".join(parts), int(_screen_pt(_rit_close).x), int(_screen_pt(_rit_close).y)])


## Residents get their own journal section rather than a fake discoverable category: the
## discovery counter and the atlas are about places, and 5 of 20 would distort both.
func _resident_region_count(rid: String) -> int:
	# How many residents CLAIM a region: the denominator the journal's region footer
	# prints next to the met count. Data-side, never save-side.
	var n := 0
	for r in Island.RESIDENTS:
		if String(r.get("region", "isle")) == rid:
			n += 1
	return n


func _rebuild_residents() -> void:
	var h := Label.new()
	h.text = tr("journal.residents_met")
	h.add_theme_font_size_override("font_size", 24)
	h.add_theme_color_override("font_color", Color(0.45, 0.26, 0.08))
	journal_box.add_child(h)
	var listed := 0
	var met_shown := 0
	for r in Island.RESIDENTS:
		listed += 1
		if SaveService.is_met(String(r.id)):
			met_shown += 1
		var row := VBoxContainer.new()
		var name_l := Label.new()
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# M12: every resident row names its region (discoverables' suffix precedent), so
		# the book answers "who lives where" even before anybody is met.
		var rsuffix := "  -  " + tr(Island.region_name(String(r.get("region", "isle"))))
		if SaveService.is_met(String(r.id)):
			name_l.text = tr(String(r.name)) + rsuffix
			name_l.add_theme_color_override("font_color", Color(0.16, 0.12, 0.08))
			row.add_child(name_l)
			var body := Label.new()
			body.text = "    " + tr(String(r.note))
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_theme_font_size_override("font_size", 22)
			body.add_theme_color_override("font_color", Color(0.35, 0.30, 0.24))
			row.add_child(body)
		else:
			name_l.text = tr("journal.not_met")
			name_l.add_theme_color_override("font_color", Color(0.4, 0.36, 0.30))
			row.add_child(name_l)
		journal_box.add_child(row)
	# M8: the rows are new Controls at their authored size, so the saved Text size has to be
	# re-applied here or a LARGE player gets normal type every time the journal opens
	# (rescale_text recomputes from each label's captured base, so this is idempotent).
	rescale_text(float(SaveService.setting("text")))
	# The device gate reads this: a screenshot proves the panel drew, this proves it drew the
	# five real residents with the saved count, not an empty section.
	print("JOURNAL residents listed=%d met=%d" % [listed, met_shown])


# ---------------------------------------------------------------- settings
## Text size, joystick size and handedness, reduced motion, and a 30 fps mode. Everything
## applies live, saves on change, and is re-applied on the next boot from the same file, so a
## player sets it once and forgets it.

func toggle_settings() -> void:
	if settings_panel == null:
		_build_settings()
	_settings_open = not _settings_open
	settings_panel.visible = _settings_open
	fullmap.visible = false
	journal.visible = false
	if _settings_open:
		_refresh_settings_ui()
		if _settings_scroll != null:
			_spot_scroll_y = _settings_scroll.scroll_vertical   # opening is not a scroll
			_spot_settle = 0.0
		_report_setting_spots()
		_ui_open_sound()
	_set_cluster_focus(not (fullmap.visible or journal.visible or _settings_open or _pause_open))


func _build_settings() -> void:
	var box := _panel(tr("settings.title"))
	_settings_head = box.get_child(0) as Label
	settings_panel = box.get_parent().get_parent()   # the CenterContainer, like the other panels
	# The shared panel frame is 700x600; this sheet has eight rows (six since M3, two since M6),
	# so it gets its own size and a layout that fits inside a 800-high base viewport instead of
	# running off the bottom. The VBox grows past this minimum on its own when content needs it.
	box.get_parent().custom_minimum_size = Vector2(850, 600)
	settings_panel.visible = false
	# M6: separation tightened 10 -> 4 after the camera rows landed. At LARGE text the two
	# tail lines ran past the bottom of the 800-high tablet viewport (the note clipped
	# mid-sentence in the M6 caret frame); the row pitch stays ~52 px, well above 48 dp.
	box.add_theme_constant_override("separation", 4)
	# M8: the sheet has eleven rows now (three accessibility rows since M7), and even the M6
	# tail trim cannot keep eleven rows plus header, CLOSE and the note inside the shortest
	# tablet viewport at LARGE text. The rows go into a ScrollContainer - the journal's own
	# pattern - so every row stays a real 48 dp target and the panel keeps its frame. CLOSE
	# and the note stay outside: a scroll can never hide the way out.
	var scroll := ScrollContainer.new()
	scroll.clip_contents = true     # rows must not paint over CLOSE
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(806, 380)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_settings_scroll = scroll
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	scroll.add_child(rows)
	_setting_row(rows, "text", "settings.text_size", ["settings.opt.small", "settings.opt.normal", "settings.opt.large"], [0.88, 1.0, 1.18])
	_setting_row(rows, "joy", "settings.joy_size", ["settings.opt.small", "settings.opt.normal", "settings.opt.large"], [0.85, 1.0, 1.2])
	_setting_row(rows, "right_hand", "settings.move_with", ["settings.opt.left_thumb", "settings.opt.right_thumb"], [false, true])
	_setting_row(rows, "reduced_motion", "settings.motion", ["settings.opt.full", "settings.opt.reduced"], [false, true])
	_setting_row(rows, "fps30", "settings.frame_rate", ["settings.opt.smooth60", "settings.opt.gentle30"], [false, true])
	# M3: language choices are named in BOTH locales (English/Español), so a player who
	# cannot read the current language still finds the row that changes it.
	_setting_row(rows, "language", "settings.language", ["settings.opt.lang_en", "settings.opt.lang_es", "settings.opt.lang_system"], ["en", "es", "system"])
	# M6: the two camera preferences a gamepad player expects, additive like the rest.
	# Look speed is the right-stick multiplier; invert Y flips its vertical axis. Both are
	# read live by _pad_poll, so a choice lands under the thumb, and defaults keep the
	# shipped feel byte-identical.
	_setting_row(rows, "cam_sens", "settings.look_speed", ["settings.opt.small", "settings.opt.normal", "settings.opt.large"], [0.6, 1.0, 1.5])
	_setting_row(rows, "invert_y", "settings.invert_y", ["settings.opt.off", "settings.opt.on"], [false, true])
	# M7: the haptics row, off/on like invert_y, read by world._vibrate at every buzz.
	_setting_row(rows, "haptics", "settings.haptics", ["settings.opt.off", "settings.opt.on"], [false, true])
	# M8: the three accessibility rows. Run switches between the shipped hold rule and a
	# latch (player.gd reads it live); captions names the sound cues in text (ui
	# show_caption + world's chime/ambience hooks); map marks gives atlas finds shapes as
	# well as colour. Defaults are the shipped behaviour byte-for-byte.
	_setting_row(rows, "run_mode", "settings.run", ["settings.opt.hold", "settings.opt.toggle"], ["hold", "toggle"])
	_setting_row(rows, "captions", "settings.captions", ["settings.opt.off", "settings.opt.on"], [false, true])
	_setting_row(rows, "markers", "settings.markers", ["settings.opt.classic", "settings.opt.shapes"], ["classic", "shapes"])
	# M9: the mix. Five buses (Master, Music, Ambience, SFX, UI) each get a row whose
	# buttons are levels, not cycle choices: OFF .. FULL in five stops, 0 / .25 / .5 /
	# .75 / 1.0. The whole row set is five _setting_row calls, so the rows inherit the
	# SPOT/SPOTB reporting, the 48 dp targets, the moss highlight and the EN/ES repaint
	# for free. Master is the row the acceptance names first, so it sits above the buses
	# it contains, and the island-wide MUTE is its neighbour.
	_setting_row(rows, "vol_master", "settings.volume_master", VOL_NAMES, VOL_VALUES)
	_setting_row(rows, "muted", "settings.mute", ["settings.opt.off", "settings.opt.on"], [false, true])
	_setting_row(rows, "vol_music", "settings.volume_music", VOL_NAMES, VOL_VALUES)
	_setting_row(rows, "vol_amb", "settings.volume_ambience", VOL_NAMES, VOL_VALUES)
	_setting_row(rows, "vol_sfx", "settings.volume_sfx", VOL_NAMES, VOL_VALUES)
	_setting_row(rows, "vol_ui", "settings.volume_ui", VOL_NAMES, VOL_VALUES)
	var close := _btn(tr("ui.btn.close"))
	close.custom_minimum_size = Vector2(0, 44)   # M6: 50 -> 44, part of the tail trim
	close.pressed.connect(toggle_settings)
	box.add_child(close)
	_settings_close = close
	_make_footer(close.get_parent())
	# The panel covers the thumb cluster, so CLOSE is the only way out by touch: report it the
	# same way as the rows, because a control the harness cannot locate is a control nobody can
	# prove works.
	_spot_rows["close"] = close
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = tr("settings.save_note")
	note.add_theme_font_size_override("font_size", 16)   # M6: 18 -> 16, part of the tail trim
	note.add_theme_color_override("font_color", Color(0.4, 0.34, 0.27))
	box.add_child(note)
	_settings_note = note
	apply_settings()


## M9: the five-stop level set shared by every bus row. Values are the persisted floats;
## OFF is 0.0, which the director maps to -60 dB so silence is silence, not a click.
const VOL_VALUES := [0.0, 0.25, 0.5, 0.75, 1.0]
const VOL_NAMES := ["settings.opt.vol_off", "settings.opt.vol_low", "settings.opt.vol_mid",
		"settings.opt.vol_high", "settings.opt.vol_full"]


func _setting_row(box: VBoxContainer, key: String, title: String, names: Array, values: Array) -> void:
	# Title and choices share a line: eight settings have to live in one screenful.
	# M9 grew the sheet to eighteen rows; a row with five choices uses the narrower
	# button below so OFF/LOW/MID/HIGH/FULL still fit the panel width.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var head := Label.new()
	head.text = tr(title)
	head.custom_minimum_size = Vector2(186, 0)
	head.add_theme_font_size_override("font_size", 22)
	head.add_theme_color_override("font_color", Color(0.45, 0.26, 0.08))
	row.add_child(head)
	_row_buttons[key] = []
	_row_values[key] = values
	_row_heads[key] = head
	_row_titles[key] = title
	_row_names[key] = names
	var bw := 118 if values.size() >= 5 else 190
	for i in values.size():
		var b := _btn(tr(String(names[i])))
		b.custom_minimum_size = Vector2(bw, 48)
		var v = values[i]
		b.pressed.connect(func() -> void:
			# Saving is not applying. Everything that reads a setting - joystick radius, which
			# half of the screen drives movement, the text sizes, the world's motion scale - is
			# re-read here, so a choice takes effect under the player's finger.
			SaveService.set_setting(key, v)
			apply_settings()
			# M9: a settings tap is an interface event, so the UI bus answers it. The
			# value is already applied when the click plays, and the director's tap
			# ignores the bus being changed, so moving MASTER to OFF still lets you
			# hear the taps that bring it back.
			_ui_click())
		row.add_child(b)
		(_row_buttons[key] as Array).append(b)
		_spot_rows["%s%d" % [key, i]] = b


func _refresh_settings_ui() -> void:
	for key in _row_buttons.keys():
		var vals: Array = _row_values[key]
		var btns: Array = _row_buttons[key]
		var cur = SaveService.setting(key)
		for i in vals.size():
			var b: Button = btns[i]
			# The chosen one is tinted moss; the others keep their normal paper colour, so
			# every label stays high contrast either way.
			b.modulate = Color(0.62, 0.88, 0.55) if vals[i] == cur else Color(0.95, 0.93, 0.88)


func _set_hud_btn_label(b: Button, key: String) -> void:
	# Classic pills localize their caption; shipped icon circles stay icon-only and
	# keep the current-language string in metadata (for tooltips/a11y) instead of
	# growing the thumb cluster off the screen.
	if b == null:
		return
	if classic_hud:
		b.text = tr(key)
	elif b.has_meta("hud_label"):
		b.set_meta("hud_label", tr(key))


func refresh_locale() -> void:
	## M3: a language change mid-run changes every tr() result. Repaint every text
	## surface that can be on screen right now. Panels that are closed repaint on their
	## next open anyway; the world re-pushes the event-driven labels it owns
	## (counter, dialogue, region toast) from its own locale_changed handler.
	if hud_journal != null:
		# Shipped HUD is icon-only circles: .text on a non-classic button draws a label
		# INSIDE the circle and grows the HBox until JUMP leaves the screen (caught on
		# device, ES pass). Repaint text only for classic pills; icons never localize.
		_set_hud_btn_label(hud_journal, "ui.hud.journal")
		_set_hud_btn_label(hud_atlas, "ui.hud.atlas")
		_set_hud_btn_label(hud_settings, "ui.hud.settings")
		_set_hud_btn_label(hud_pause, "ui.hud.pause")
		_set_hud_btn_label(hud_jump, "ui.hud.jump")
	if talk_btn != null:
		# Unlike the cluster circles, the talk button is a labeled pill in every mode
		# (set_talk above) — anchored standalone, so its width cannot push anything off.
		talk_btn.text = tr("ui.btn.next") if _dlg_open else tr("ui.hud.talk")
	if completion != null:
		completion.text = tr("ui.hud.complete")
	if hint != null:
		hint.text = move_hint()
		_fit_hint()
	if toast != null and _toast_panel.modulate.a > 0.0:
		# A toast's text was resolved at show time in the OLD locale; it would need the
		# world's key to re-resolve. It fades within ~3 s: retire it instead of showing
		# a stale sentence in a language the player just left.
		_toast_panel.modulate.a = 0.0
	if _caption_panel != null and _caption_panel.visible:
		# Same stale-locale rule as the toast: retire the caption line too.
		_hide_caption()
	_refresh_pad_footers()
	if _journal_head != null:
		_journal_head.text = tr("journal.title")
	if _journal_close != null:
		_journal_close.text = tr("ui.btn.close")
	if _journal_atlas != null:
		# M10b: the atlas row lives in journal_box, which rebuilds on every open; repaint
		# the open copy in place so a mid-run language switch cannot leave it in the old
		# tongue (a closed journal repaints at its next rebuild anyway).
		_journal_atlas.text = tr("ui.hud.atlas_page")
	if rit_btn != null:
		# M11: same labeled-pill rule as talk_btn - the prompt reads LOOK on a shared day.
		rit_btn.text = tr("ui.hud.look") if String(_rit_last_st.get("state", "")) == "done_today" \
			else tr("ui.hud.tend")
	if act_btn != null:
		# M12b: the warmth prompt is a labeled pill too (SIT/LEAN/RING/FEED/LIGHT/READ).
		act_btn.text = tr(_act_verb)
	if _shelf_open:
		# M12b: a shelf sheet left open across the switch repaints now; closed ones
		# repaint at their next open, same contract as the ritual sheet.
		_paint_shelf()
		_report_shelf_row()
	if _rit_open:
		# A sheet left open across the switch repaints now; closed ones repaint at open.
		_paint_ritual(_rit_last_st)
		_report_ritual_row()
	if journal != null and journal.visible:
		# M11: the Today page's status words are translated rows; rebuild repaints them.
		_rebuild_journal()
	if _fu_row != null:
		# M10b first-use words: one parchment pill per disc, in the same fixed order, and
		# the Label is the pill's only child (M8 contrast pass put the ink on a plate).
		var fuk := ["ui.hud.journal", "ui.hud.settings", "ui.hud.pause", "ui.hud.jump"]
		for i in mini(_fu_row.get_child_count(), fuk.size()):
			var pill := _fu_row.get_child(i) as PanelContainer
			var lab := pill.get_child(0) as Label
			lab.text = tr(fuk[i])
	if journal_box != null:
		_rebuild_journal()
	if _atlas_head != null:
		_atlas_head.text = tr("atlas.title")
	if _atlas_close != null:
		_atlas_close.text = tr("ui.btn.close")
	if inspect_label != null:
		inspect_label.text = tr("atlas.tap_hint")
	if travel_box != null:
		refresh_travel(true)
	if _legend_region != "":
		set_region_legend(_legend_region)
	if settings_panel != null:
		# Repaint the rows in place rather than rebuilding: the harness taps rows by
		# reported SPOT coordinates, and a rebuild could move them mid-check.
		_settings_head.text = tr("settings.title")
		_settings_close.text = tr("ui.btn.close")
		_settings_note.text = tr("settings.save_note")
		for key in _row_buttons.keys():
			(_row_heads[key] as Label).text = tr(String(_row_titles[key]))
			var btns: Array = _row_buttons[key]
			var names: Array = _row_names[key]
			for i in btns.size():
				(btns[i] as Button).text = tr(String(names[i]))
	_refresh_settings_ui()
	if _pause_head != null:
		# M7: same repaint-in-place rule as the settings rows; the gate taps PPOINT
		# coordinates that a rebuild could move mid-check.
		_pause_head.text = tr("pause.title")
		for key in _pause_btns.keys():
			(_pause_btns[key] as Button).text = tr(String(_pause_titles[key]))


func _spot_hittable(ctl: Control) -> bool:
	# A row the ScrollContainer has clipped is still laid out, so its own rect still has a
	# centre below the viewport. Reporting that point invites a tap on whatever happens to
	# sit there: the first M8 device run tapped the clipped camera-speed row, the tap landed
	# on CLOSE, and every later settings check failed against a closed sheet. Only rows a
	# finger can actually reach are reported.
	if ctl == null:
		return false
	if _settings_scroll == null or not _settings_scroll.is_ancestor_of(ctl):
		return true
	return _settings_scroll.get_global_rect().has_point(ctl.get_global_rect().get_center())


func _report_setting_spots() -> void:
	# The device gate taps these rows, so their real positions come from the engine - but only
	# after the container has laid out, otherwise every row reports the same unplaced corner.
	await get_tree().process_frame
	await get_tree().process_frame
	if settings_panel == null or not settings_panel.visible:
		return
	for key in _spot_rows.keys():
		if not _spot_hittable(_spot_rows[key]):
			continue
		var p := _screen_pt(_spot_rows[key])
		print("SPOT %s=%d,%d" % [key, int(p.x), int(p.y)])


func _settings_scroll_moved() -> void:
	# M8: the rows live in a ScrollContainer, so a scroll moves everything below the top
	# row. After a scroll (finger or pad caret) a tap must use fresh coordinates: the gate
	# reads SPOT at open and SPOTB once the scroll has settled. A drag changes
	# scroll_vertical every frame, so the report waits for 0.25 s of stillness instead of
	# flooding logcat; _screen_pt is honest as soon as the scroll has repositioned children.
	if _settings_scroll == null or not _settings_open:
		return
	if _settings_scroll.scroll_vertical != _spot_scroll_y:
		_spot_scroll_y = _settings_scroll.scroll_vertical
		_spot_settle = 0.25
		return
	if _spot_settle <= 0.0:
		return
	_spot_settle -= get_process_delta_time()
	if _spot_settle > 0.0:
		return
	for key in _spot_rows.keys():
		if not _spot_hittable(_spot_rows[key]):
			continue
		var p := _screen_pt(_spot_rows[key])
		print("SPOTB %s=%d,%d" % [key, int(p.x), int(p.y)])


func apply_settings() -> void:
	joy_r = JOY_BASE * float(SaveService.setting("joy"))
	_right_hand = bool(SaveService.setting("right_hand"))
	# M8 marker shapes: a Control layered over the fog inside fullmap_view, so it zooms and
	# pans with the map for free. CLASSIC leaves it hidden and the atlas is the shipped
	# pixels; SHAPES gives every found mark a category shape on top of its colour.
	var shapes := String(SaveService.setting("markers")) == "shapes"
	if shapes != _marker_shapes:
		_marker_shapes = shapes
		print("MARKERS shapes=%d" % (1 if shapes else 0))
	if map_marks != null:
		map_marks.visible = shapes
		if shapes:
			map_marks.queue_redraw()
	if _caption_panel != null and not bool(SaveService.setting("captions")):
		_hide_caption()
	elif bool(SaveService.setting("captions")) and not _captions_prev:
		# M8: name the ambient mix the moment captions come on (boot counts: the first
		# apply_settings of a run is the boot one). Waves, wind and the slow tune are the
		# island's only ambience and carry no visual tell, so "the world is alive over
		# there" is otherwise lost on a player who cannot hear them.
		show_caption("ambience")
	_captions_prev = bool(SaveService.setting("captions"))
	if cluster != null:
		# Right-handed play puts movement under the right thumb, so the action cluster has to
		# get out of that half and sit bottom-left instead.
		cluster.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if not _right_hand else Control.PRESET_BOTTOM_LEFT)
		cluster.position = cluster_anchor_left if not _right_hand else Vector2(40.0, -204.0 if not classic_hud else -190.0)
	if pad != null:
		pad.queue_redraw()
	if hint != null:
		hint.text = move_hint()
	rescale_text(float(SaveService.setting("text")))
	if world != null and world.has_method("set_reduced_motion"):
		world.set_reduced_motion(bool(SaveService.setting("reduced_motion")))
	_refresh_settings_ui()


# ---------------------------------------------------------------- pause (M7)
## A paid game that cannot be paused is not shippable, and it had never been. The panel is
## the one screen that uses Godot's NATIVE focus (the in-world panels keep their manual pad
## caret): arrow keys and d-pad both arrive as ui_up/ui_down and move the highlight, A or
## ENTER presses the focused button, and BACK/ui_cancel closes the panel through the same
## _pad_close_top chain the other panels use. Touch needs no translation: the buttons are
## buttons. Opening pauses the world clock and audio and saves on the spot (world.set_paused).

var _pause_open := false
var pause_panel: Control
var _pause_head: Label
var _pause_btns := {}        # key -> Button
var _pause_titles := {}      # key -> tr key, for the locale repaint
var _pause_pts := {}


func toggle_pause() -> void:
	if _pause_open:
		close_pause()
	else:
		open_pause()


func open_pause() -> void:
	if _pause_open:
		return
	if pause_panel == null:
		_build_pause()
	_pause_open = true
	pause_panel.visible = true
	_ui_open_sound()
	journal.visible = false
	fullmap.visible = false
	if settings_panel != null:
		settings_panel.visible = false
	_settings_open = false
	_pad_unhi()
	world.set_paused(true)
	(_pause_btns["resume"] as Button).grab_focus.call_deferred()
	_report_pause_spots()
	_set_cluster_focus(false)   # M10b: the pause rows own focus while they are up


func close_pause() -> void:
	if not _pause_open:
		return
	_pause_open = false
	pause_panel.visible = false
	world.set_paused(false)
	_set_cluster_focus(true)   # M10b: the discs answer to focus again
	# The gate's thumb-cluster check proves the pause disc closes what it opened: open is
	# already visible as PPOINT lines, so the close needs its own grammable line.
	print("PAUSE open=0")


func _build_pause() -> void:
	var box := _panel(tr("pause.title"))
	_pause_head = box.get_child(0) as Label
	pause_panel = box.get_parent().get_parent()
	pause_panel.visible = false
	box.add_theme_constant_override("separation", 10)
	var mk := func(key: String, title: String) -> Button:
		var b := _btn(tr(title))
		# _btn ships FOCUS_NONE for finger-only HUD panels; the pause rows are navigable,
		# so this screen opts back in and gets the theme's focus ring for free.
		b.focus_mode = Control.FOCUS_ALL
		b.custom_minimum_size = Vector2(340, 56)
		b.set_meta("pt", key)
		_pause_btns[key] = b
		_pause_titles[key] = title
		box.add_child(b)
		return b
	var resume: Button = mk.call("resume", "pause.resume")
	var journ: Button = mk.call("journal", "ui.hud.journal")
	var atlas: Button = mk.call("atlas", "ui.hud.atlas")
	var sett: Button = mk.call("settings", "settings.title")
	var quit: Button = mk.call("quit", "pause.quit")
	resume.pressed.connect(close_pause)
	journ.pressed.connect(func() -> void:
		close_pause()
		if not journal.visible:
			_toggle_journal())
	atlas.pressed.connect(func() -> void:
		close_pause()
		open_atlas())
	sett.pressed.connect(func() -> void:
		close_pause()
		if not _settings_open:
			toggle_settings())
	quit.pressed.connect(func() -> void:
		# close_pause first so the mute lifts before the scene switch tears this layer
		# away; quit_to_title re-proves the save and names the position it left behind.
		close_pause()
		world.quit_to_title())


func _report_pause_spots() -> void:
	# The gate taps these, so the engine reports where the rows really land after layout -
	# the same discipline as SPOT for the settings rows.
	await get_tree().process_frame
	await get_tree().process_frame
	if pause_panel == null or not pause_panel.visible:
		return
	for key in _pause_btns.keys():
		var p := _screen_pt(_pause_btns[key])
		_pause_pts[key] = p
		print("PPOINT %s=%d,%d" % [key, int(p.x), int(p.y)])


# Focus-walk state for the M7 padtest rows (the native-focus twin of the caret walker).
var _pw_n := 0
var _pw_seen := ""
var _pw_held := false
var _pw_hn := 0
var _pw_landed := false


func _pt_focus_key() -> String:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.has_meta("pt"):
		return String(f.get_meta("pt"))
	return ""


## Text size means real text size here, not a whole-UI zoom: every label keeps its own
## override, so walk the HUD and scale the overrides, remembering each one's authored size so
## the setting can be lowered again without drift.
func rescale_text(scale: float) -> void:
	if root == null:
		return
	_scale_labels(root, scale)
	_fit_hint()
	# M8 ordering trap handled by the panel's resized signal: world.gd's --mapopen opens
	# the atlas BEFORE --textscale applies (harness), and a player can change Text size
	# with the sheet open. The rescale re-layouts the sheet, resized fires, and
	# _atlas_fit_check measures the FINAL metrics - the `ATLAS refit` line is the proof.


func _fit_hint() -> void:
	# The hint is the widest sentence the UI shows, and some locales only exceed the
	# design width above the shipped text-size maximum (es at 1.3 ran off the right edge
	# on the tablet). Above the safe width, wrap on words; below it, leave the label
	# exactly as authored so the common look is byte-for-byte unchanged.
	if hint == null:
		return
	var maxw := 1232.0
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint.custom_minimum_size = Vector2.ZERO
	if hint.get_minimum_size().x > maxw:
		hint.custom_minimum_size = Vector2(maxw, 0)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _scale_labels(n: Node, scale: float) -> void:
	for c in n.get_children():
		if c is Label:
			var l := c as Label
			# The authored size is captured once, before any scaling, and remembered on the
			# node: scaling always recomputes from that base, so going Large then Small cannot
			# drift the size a little smaller each time.
			if not l.has_meta("fs0"):
				l.set_meta("fs0", float(l.get_theme_font_size("font_size")))
			var base := float(l.get_meta("fs0"))
			l.add_theme_font_size_override("font_size", int(round(base * scale)))
		_scale_labels(c, scale)


func set_reduced_motion(on: bool) -> void:
	_reduced_motion = on

## The hint has to describe the controls the player actually chose, not the default layout.
func move_hint() -> String:
	if _prompt_mode == "pad":
		# The pad layout does not mirror; left stick always walks.
		return tr("ui.hint.pad") % _g("A")
	if bool(SaveService.setting("right_hand")):
		return tr("ui.hint.touch_rh")
	return tr("ui.hint.touch_lh")


## The atlas footer names the region you are standing in and how much of it the journal knows.
func set_region_legend(reg: String) -> void:
	if region_legend == null:
		return
	# Printed as well as drawn: the device gate reads the footer text rather than trusting that
	# a label it cannot see was filled in.
	var txt := tr("atlas.footer") % [
		tr(Island.region_name(reg)), region_found(reg), Island.region_count(reg),
		tr(Island.region_blurb(reg))]
	_legend_region = reg
	region_legend.text = txt
	print('ATLAS footer="%s"' % txt)


## The journal prints what it actually listed, so the device gate can prove the second region is
## in the book and not merely in an array nobody reads.
func journal_report() -> void:
	var parts := PackedStringArray()
	for r in Island.REGIONS:
		var rid := String(r.id)
		parts.append("%s=%d/%d" % [rid, region_found(rid), Island.region_count(rid)])
	print("JOURNAL regions %s rows=%d" % [" ".join(parts), Island.DISCOVERABLES.size()])
	Callable(self, "_report_journal_fit").call_deferred()   # string guard: a method name, not prose


func _report_journal_fit() -> void:
	# M14c rank 5, one greppable acceptance line: with wrapping on, the journal must show
	# no horizontal scrollbar and no prose row wider than the panel. Runs deferred from
	# journal_report so the layout pass has sized everything. over counts the wrapped
	# labels whose own minimum width still exceeds the visible box (the exact condition
	# that used to force the x-scrollbar and clip the tail of the line).
	if journal == null or not journal.visible or _journal_scroll == null:
		return
	var box_w := _journal_scroll.size.x
	var over := 0
	var rows := 0
	var stack: Array = [journal_box]
	while not stack.is_empty():
		var nd: Node = stack.pop_back()
		for ch in nd.get_children():
			if ch is Label and (ch as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
				rows += 1
				if (ch as Control).get_combined_minimum_size().x > box_w + 1.0:
					over += 1
			stack.append(ch)
	var hs := _journal_scroll.get_h_scroll_bar()
	var hs_vis := hs != null and hs.visible
	print("JOURNALFIT panel=%.0f rows=%d over=%d hscroll=%d" % [box_w, rows, over, int(hs_vis)])


## How many of a region's discoveries this save already knows. Counted here rather than in
## Island, because Island is a data class that a headless tool also compiles, and autoloads do
## not exist there.
func region_found(region: String) -> int:
	var n := 0
	for e in Island.DISCOVERABLES:
		if String(e.get("region", "isle")) == region and SaveService.is_found(String(e.id)):
			n += 1
	return n


# ---------------------------------------------------------------- gamepad (phase 3 row 3)
# Mapping lives in world._register_pad_maps() and docs/STATUS.md; this is the consumption side:
# right-stick look, panel shortcuts, Y-talk, B-back, and a MANUAL focus model. Manual because
# every HUD button is FOCUS_NONE on purpose (click-focus rings must never appear for touch), and
# FOCUS_NONE refuses even programmatic focus - so the highlight is a stylebox we move ourselves.
# --nopad leaves none of this running: every poll starts at world.pad_enabled.
var PAD_LOOK_RATE := 2.3   # rad/s at full right-stick deflection
var _journal_scroll: ScrollContainer
var _journal_close: Button = null
var _atlas_close: Button
var _settings_close: Button
var _pad_fi := -1            # flattened focus index into _pad_nav_rows()
var _pad_last_fi := -1
var _pad_hi: Button
var _pt_t := 0.0
var _pt_vy := 0.0
var _pt_yaw0 := 0.0
var _pt_dyaw_n := 0.0        # M6: default-sensitivity dyaw from row 1, the look-speed yardstick
var _pt_nav_target := -1     # M6: press-walk destination row for the shared walker phase
var _pt_nav_next := -1       # M6: phase the walker hands control to when the caret arrives
var _pt_nav_n := 0           # M6: walker tick counter (bails after 60, honestly failing)
var _pt_dn_held := false     # M6: walker DPAD_DOWN state, so release always follows press
var _pt_nav_seen := -1       # M6: caret row observed when the in-flight press was injected
var _pt_held_n := 0          # M6: ticks the current press has been in flight (drop retry)
var _pt_pitch0 := 0.0        # M6: pitch before a look_up hold, so invert Y is sign-checked
var _pt_dlg0 := ""           # M6: dialogue line text before the second Y press

# --- phase 3 row 4: the prompts follow the last device used ------------------------------
# `glyphs` is the opt-out back-arm (--noglyph): every prompt pinned to the touch wording the
# game shipped with before pads existed. `_prompt_mode` is touch / keyboard / pad, and on a pad
# it also tracks WHICH family - a PlayStation player must not be told "A".
var glyphs := true
var _prompt_mode := "touch"
var _pad_family := "xbox"
var _pad_families := {}        # device id -> family, resolved once per pad
var _footers: Array = []       # the one-line gamepad hints inside journal / atlas / settings

## Which glyph set a pad name implies. Pure on purpose: the padtest harness asserts both
## branches without a pad plugged in - a wrong name match is the only way this can fail.
static func glyph_family(joy_name: String) -> String:
	var n := joy_name.to_lower()
	for key in ["sony", "dualsense", "dualshock", "wireless controller", "playstation", "ds4", "ds5"]:
		if n.contains(key):
			return "ps"
	return "xbox"

## The glyph for a logical button in the family the player is actually holding.
func _g(b: String) -> String:
	if _pad_family == "ps":
		return {"A": "✕", "B": "○", "X": "□", "Y": "△", "LB": "L1", "RB": "R1"}.get(b, b)
	return b

func _set_prompt_mode(m: String) -> void:
	if not glyphs or m == _prompt_mode:
		return
	_prompt_mode = m
	print("PROMPT mode=%s family=%s" % [m, _pad_family])
	if hint != null:
		hint.text = move_hint()
	_refresh_pad_footers()

func note_pad(device: int) -> void:
	if not _pad_families.has(device):
		_pad_families[device] = glyph_family(Input.get_joy_name(device))
	_pad_family = _pad_families[device]
	_set_prompt_mode("pad")

func _pad_footer_text() -> String:
	if not glyphs or _prompt_mode != "pad":
		return ""
	return tr("ui.hint.pad_footer") % [_g("A"), _g("B")]

func _refresh_pad_footers() -> void:
	var t := _pad_footer_text()
	for l in _footers:
		l.text = t
		l.visible = t != ""

## One footer hint per panel; invisible and empty in touch mode, so the touch layout is
## byte-for-byte what it was before pads existed.
func _make_footer(parent: Node) -> void:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.4, 0.34, 0.27))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.visible = false
	parent.add_child(l)
	_footers.append(l)

func _input(ev: InputEvent) -> void:
	# M8: a ScrollContainer scrolls on a wheel or its own bar, not on a finger drag, and the
	# drag fell through to the pad's camera handler, so the sheet's lower rows were
	# unreachable on the tablet. Handle it at the viewport, before any GUI or unhandled
	# consumer, and consume it so the view never swings while the sheet is open.
	if _settings_open and _settings_scroll != null and ev is InputEventScreenDrag:
		_settings_scroll.scroll_vertical -= int(round(ev.relative.y))
		if _touch_log:
			print("TOUCHLOG sheet rel=%.0f v=%d max=%.0f" % [ev.relative.y, _settings_scroll.scroll_vertical,
				_settings_scroll.get_v_scroll_bar().max_value - _settings_scroll.get_v_scroll_bar().page])
		get_viewport().set_input_as_handled()
		return
	# Device detection for the prompt switch, in one place. A resting stick is not input.
	if not glyphs:
		return
	if ev is InputEventJoypadButton:
		note_pad(ev.device)
	elif ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.2:
		note_pad(ev.device)
	elif ev is InputEventScreenTouch and ev.pressed:
		_set_prompt_mode("touch")
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		_set_prompt_mode("keyboard")

func _pad_update_modal() -> void:
	if world != null and world.player != null:
		world.player.ui_modal = _dlg_open or journal.visible or fullmap.visible or _settings_open or _pause_open or _shelf_open
	# M14c rank 5: the corner HUD steps back behind modals on the same per-frame beat
	# that already recomputes ui_modal, so no open/close path can be forgotten.
	_set_corner_hud()

func _pad_poll(delta: float) -> void:
	if world == null or not world.pad_enabled:
		return
	var lv := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if lv.length() > 0.01:
		# M6: the two camera settings. Multiplying by exactly 1.0/1.0 is a no-op in IEEE754,
		# so the shipped defaults keep the drag arithmetic byte-identical to pre-M6 builds.
		var cs := float(SaveService.setting("cam_sens"))
		var iy := -1.0 if bool(SaveService.setting("invert_y")) else 1.0
		world.rig.drag(lv.x * cs * PAD_LOOK_RATE * delta / 0.0032, lv.y * iy * cs * PAD_LOOK_RATE * delta / 0.0034)
	if Input.is_action_just_pressed("journal"):
		_toggle_journal()
	if Input.is_action_just_pressed("atlas"):
		_toggle_fullmap()
	if Input.is_action_just_pressed("pad_settings"):
		toggle_settings()
	if talk_btn != null and talk_btn.visible and not _pause_open and Input.is_action_just_pressed("talk"):
		world.on_talk_pressed()  # the exact thing the TALK button's pressed signal calls
	if Input.is_action_just_pressed("ui_cancel"):
		# M7: with nothing open, B/BACK/ESC is the pause - the convention every paid tablet
		# game teaches, and the reason the pause button is reachable by every input path
		# without stealing a key any existing panel already owned. A dialogue is untouched:
		# BACK never talks you out of a line.
		if _pause_open or journal.visible or fullmap.visible or _settings_open:
			_pad_close_top()
		elif not _dlg_open:
			open_pause()
	_pad_nav()

func _pad_close_top() -> void:
	# B closes the topmost thing, innermost first - the same order touch CLOSE buttons sit in.
	if _pause_open:
		close_pause()
	elif _rit_open:
		close_ritual()   # M11: the pot's sheet sits above the journal, like a dialogue
	elif _settings_open:
		toggle_settings()
	elif fullmap.visible:
		_toggle_fullmap()
	elif journal.visible:
		_toggle_journal()
	# A dialogue is advanced by Y/TALK and ended by NEXT; B never talks you out of a line mid-way.

func _pad_nav_rows() -> Array:
	# Rows of focusable buttons for the panel on screen. Settings rows ARE the choices (the
	# segmented pickers apply on press, like under a finger); atlas lists travel rows + CLOSE;
	# the journal is a scroll of prose, so its only button is CLOSE.
	var rows := []
	if _settings_open:
		for key in _row_buttons.keys():
			var btns: Array = _row_buttons[key]
			if not btns.is_empty():
				rows.append([btns[0]])   # choices expand the row itself via left/right below
		rows.append([(_panel_close(settings_panel))])
	elif fullmap.visible:
		for c in travel_box.get_children():
			if c is Button:
				rows.append([c])
		rows.append([(_panel_close(fullmap))])
	elif _rit_open:
		# M11: every live button of the pot's panel is a row (choose offers three at
		# once), then CLOSE - the same manual-focus model the journal's rows use.
		for k in _rit_buttons.keys():
			rows.append([_rit_buttons[k]])
		if _rit_close != null:
			rows.append([_rit_close])
	elif journal.visible:
		# M10b: the ATLAS row (row 0) joined CLOSE so the book is navigable by pad, not
		# just closable; the walker phases that count rows see the extra row.
		rows.append([_journal_atlas])
		rows.append([(_panel_close(journal))])
	elif _dlg_open:
		rows.append([dlg_next])
	return rows

func _panel_close(p: Control) -> Button:
	# Registered explicitly when each panel was built; no tree search, so no find_children
	# semantics (exact_match/visible_only defaults) can silently change the answer.
	if p == journal:
		return _journal_close
	if p == fullmap:
		return _atlas_close
	if p == settings_panel:
		return _settings_close
	return null

func _pad_hi_set(idx: int, rows: Array) -> void:
	idx = clampi(idx, 0, rows.size() - 1)
	var b := (rows[idx] as Array)[0] as Button
	if _settings_open and _pad_fi < _row_buttons.size():
		# A settings row IS a segmented picker: anchor the caret on the current value, not
		# on the first choice - that is where a thumb already is after touching the panel.
		var key: Variant = _row_buttons.keys()[idx] if idx < _row_buttons.size() else null
		if key != null and key in _row_buttons:
			var btns: Array = _row_buttons[key]
			var vals: Array = _row_values[key]
			var curv = SaveService.setting(String(key))
			for i in vals.size():
				if vals[i] == curv:
					b = btns[i]
	if b == _pad_hi:
		_pad_fi = idx
		return
	if _pad_hi != null and is_instance_valid(_pad_hi):
		var back = _pad_hi.get_meta("pad_sb0")
		if back is StyleBox:
			_pad_hi.add_theme_stylebox_override("normal", back)
	if not b.has_meta("pad_sb0"):
		b.set_meta("pad_sb0", b.get_theme_stylebox("normal"))
	var hl := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	hl.bg_color = Color(0.24, 0.36, 0.30, 0.95)
	hl.border_width_left = 3
	hl.border_width_right = 3
	hl.border_width_top = 3
	hl.border_width_bottom = 3
	hl.border_color = Color(0.96, 0.82, 0.36, 0.95)
	b.add_theme_stylebox_override("normal", hl)
	_pad_hi = b
	_pad_fi = idx

func _pad_nav() -> void:
	# Manual caret: a fresh panel starts at row 0; up/down move rows; on the settings panel
	# left/right move between that row's choices (they apply on press, exactly like a finger).
	var fresh := Input.is_action_just_pressed("pad_settings") \
		or Input.is_action_just_pressed("journal") or Input.is_action_just_pressed("atlas")
	var rows := _pad_nav_rows()
	if rows.is_empty():
		_pad_unhi()
		_pad_fi = -1
		return
	if fresh or _pad_fi < 0:
		_pad_fi = 0
	if Input.is_action_just_pressed("ui_down"):
		_pad_fi += 1
	if Input.is_action_just_pressed("ui_up"):
		_pad_fi -= 1
	_pad_fi = clampi(_pad_fi, 0, rows.size() - 1)
	var choice_moved := false
	if _settings_open and (Input.is_action_just_pressed("ui_left") \
			or Input.is_action_just_pressed("ui_right")):
		var keys := _row_buttons.keys()
		if _pad_fi < keys.size():
			var btns: Array = _row_buttons[keys[_pad_fi]]
			var cur := btns.find(_pad_hi)
			if cur < 0:
				cur = 0
			cur = clampi(cur + (-1 if Input.is_action_just_pressed("ui_left") else 1), 0, btns.size() - 1)
			if btns[cur] != _pad_hi:
				_pad_hi_set_row_col(btns, cur)
				choice_moved = true
	if not choice_moved:
		# On the settings panel re-anchoring every frame would undo in-row (left/right) moves
		# back to the saved value; re-anchor only when the caret actually changed rows. The
		# other panels have one control per row, so re-anchoring is idempotent there.
		if not _settings_open or _pad_fi != _pad_last_fi or _pad_hi == null:
			_pad_hi_set(_pad_fi, rows)
	var caret_moved := _pad_fi != _pad_last_fi
	_pad_last_fi = _pad_fi
	if Input.is_action_just_pressed("ui_accept"):
		if _pad_hi != null and is_instance_valid(_pad_hi):
			_pad_hi.pressed.emit()
	if _settings_open and caret_moved and _pad_hi != null and is_instance_valid(_pad_hi):
		# M8: the rows scroll now, so a caret that walked below the fold would fire
		# invisible buttons. Keep the highlighted row inside the viewport - but only when the
		# caret actually moved: running this every frame dragged the sheet back to whichever
		# row was last highlighted, so a finger drag could not scroll it at all.
		var br := _pad_hi.get_global_rect()
		var sr := _settings_scroll.get_global_rect()
		if br.end.y > sr.end.y:
			_settings_scroll.scroll_vertical += int(br.end.y - sr.end.y) + 4
		elif br.position.y < sr.position.y:
			_settings_scroll.scroll_vertical -= int(sr.position.y - br.position.y) + 4
	if journal.visible:
		if Input.is_action_just_pressed("ui_down") and _journal_scroll != null:
			_journal_scroll.scroll_vertical += 160
		if Input.is_action_just_pressed("ui_up") and _journal_scroll != null:
			_journal_scroll.scroll_vertical -= 160

func _pad_unhi() -> void:
	if _pad_hi != null and is_instance_valid(_pad_hi):
		var back = _pad_hi.get_meta("pad_sb0")
		if back is StyleBox:
			_pad_hi.add_theme_stylebox_override("normal", back)
	_pad_hi = null

func _pad_hi_set_row_col(btns: Array, idx: int) -> void:
	# Highlight one choice inside the current settings row without changing _pad_fi.
	var b := btns[clampi(idx, 0, btns.size() - 1)] as Button
	if b == _pad_hi:
		return
	if _pad_hi != null and is_instance_valid(_pad_hi):
		var back = _pad_hi.get_meta("pad_sb0")
		if back is StyleBox:
			_pad_hi.add_theme_stylebox_override("normal", back)
	if not b.has_meta("pad_sb0"):
		b.set_meta("pad_sb0", b.get_theme_stylebox("normal"))
	var hl := (b.get_theme_stylebox("normal") as StyleBoxFlat).duplicate() as StyleBoxFlat
	hl.bg_color = Color(0.24, 0.36, 0.30, 0.95)
	hl.set_border_width_all(3)
	hl.border_color = Color(0.96, 0.82, 0.36, 0.95)
	b.add_theme_stylebox_override("normal", hl)
	_pad_hi = b

func _padtest_step(delta: float) -> void:
	if world == null or not world._padtest_on:
		return
	_pt_t += delta
	var p = world.player
	match world._pt_phase:
		0:
			world._pt_axis(1, 1.0)   # LS up, full deflection
			world._pt_phase = 1
			_pt_t = 0.0
		1:
			if _pt_t > 0.7:
				var sp := Vector2(p.velocity.x, p.velocity.z).length()
				print("PADTEST move=%d speed=%.2f" % [1 if sp > 1.0 else 0, sp])
				world._pt_jb(JOY_BUTTON_X, true)   # X for run, stick stays up
				world._pt_phase = 2
				_pt_t = 0.0
		2:
			if _pt_t > 0.7:
				print("PADTEST run=%d speed=%.2f" % [1 if p.running else 0,
					Vector2(p.velocity.x, p.velocity.z).length()])
				world._pt_axis(1, 0.0)
				world._pt_jb(JOY_BUTTON_X, false)
				world._pt_phase = 3
				_pt_t = 0.0
		3:
			_pt_yaw0 = world.rig.get_yaw()
			world._pt_axis(2, 1.0)      # RS right (axis 2)
			world._pt_phase = 4
			_pt_t = 0.0
		4:
			if _pt_t > 0.7:
				var dyaw := absf(wrapf(world.rig.get_yaw() - _pt_yaw0, -PI, PI))
				print("PADTEST look=%d dyaw=%.2f" % [1 if dyaw > 0.15 else 0, dyaw])
				_pt_dyaw_n = dyaw   # M6: the default-sensitivity look distance the cam row must scale
				world._pt_axis(2, 0.0)
				world._pt_phase = 5
				_pt_t = 0.0
		5:
			world._pt_jb(JOY_BUTTON_A, true)
			world._pt_phase = 6
			_pt_t = 0.0
		6:
			world._pt_jb(JOY_BUTTON_A, false)
			world._pt_phase = 7
			_pt_t = 0.0
		7:
			if _pt_t > 0.05:
				_pt_vy = maxf(_pt_vy, p.velocity.y)
				if _pt_t > 0.35:
					print("PADTEST jump=%d vy_peak=%.1f" % [1 if _pt_vy > 1.0 else 0, _pt_vy])
					world._pt_phase = 8
					_pt_t = 0.0
		8:
			var y_mapped := false
			for e in InputMap.action_get_events("talk"):
				if e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_Y:
					y_mapped = true
			print("PADTEST talk_mapped=%d" % (1 if y_mapped else 0))
			world._pt_jb(JOY_BUTTON_LEFT_SHOULDER, true)   # journal
			world._pt_phase = 9
			_pt_t = 0.0
		9:
			world._pt_jb(JOY_BUTTON_LEFT_SHOULDER, false)
			world._pt_phase = 10
			_pt_t = 0.0
		10:
			if _pt_t > 0.3:
				print("PADTEST journal_open=%d rows=%d" % [1 if journal.visible else 0,
					_pad_nav_rows().size()])
				world._pt_jb(JOY_BUTTON_DPAD_DOWN, true)
				world._pt_phase = 11
				_pt_t = 0.0
		11:
			world._pt_jb(JOY_BUTTON_DPAD_DOWN, false)
			world._pt_phase = 12
			_pt_t = 0.0
		12:
			if _pt_t > 0.3:
				print("PADTEST journal_focus=%d hi=%s" % [1 if _pad_hi != null else 0,
					"null" if _pad_hi == null else _pad_hi.text])
				world._pt_jb(JOY_BUTTON_B, true)   # back
				world._pt_phase = 13
				_pt_t = 0.0
		13:
			world._pt_jb(JOY_BUTTON_B, false)
			world._pt_phase = 14
			_pt_t = 0.0
		14:
			if _pt_t > 0.3:
				print("PADTEST back=%d closed_journal=%d" % [
					1 if not journal.visible else 0, 1 if not journal.visible else 0])
				world._pt_jb(JOY_BUTTON_RIGHT_SHOULDER, true)  # atlas
				world._pt_phase = 15
				_pt_t = 0.0
		15:
			world._pt_jb(JOY_BUTTON_RIGHT_SHOULDER, false)
			world._pt_phase = 16
			_pt_t = 0.0
		16:
			if _pt_t > 0.3:
				var n := _pad_nav_rows().size()
				print("PADTEST atlas_open=%d rows=%d focus=%d" % [
					1 if fullmap.visible else 0, n, 1 if _pad_hi != null else 0])
				world._pt_jb(JOY_BUTTON_A, true)   # accept the highlighted (CLOSE) row
				world._pt_phase = 17
				_pt_t = 0.0
		17:
			world._pt_jb(JOY_BUTTON_A, false)
			world._pt_phase = 18
			_pt_t = 0.0
		18:
			if _pt_t > 0.35:
				print("PADTEST accept=%d closed_atlas=%d nojump_while_modal=%d" % [
					1 if not fullmap.visible else 0, 1 if not fullmap.visible else 0,
					1 if p.velocity.y < 1.0 else 0])
				world._pt_jb(JOY_BUTTON_START, true)  # settings
				world._pt_phase = 19
				_pt_t = 0.0
		19:
			world._pt_jb(JOY_BUTTON_START, false)
			world._pt_phase = 20
			_pt_t = 0.0
		20:
			if _pt_t > 0.3:
				print("PADTEST settings_open=%d rows=%d" % [
					1 if _settings_open else 0, _pad_nav_rows().size()])
				world._pt_jb(JOY_BUTTON_DPAD_RIGHT, true)
				world._pt_phase = 21
				_pt_t = 0.0
		21:
			world._pt_jb(JOY_BUTTON_DPAD_RIGHT, false)
			world._pt_phase = 22
			_pt_t = 0.0
		22:
			world._pt_jb(JOY_BUTTON_DPAD_RIGHT, true)
			world._pt_phase = 23
			_pt_t = 0.0
		23:
			world._pt_jb(JOY_BUTTON_DPAD_RIGHT, false)
			world._pt_phase = 24
			_pt_t = 0.0
		24:
			if _pt_t > 0.2:
				world._pt_jb(JOY_BUTTON_A, true)    # accept LARGE on the Text-size row
				world._pt_phase = 25
				_pt_t = 0.0
		25:
			world._pt_jb(JOY_BUTTON_A, false)
			world._pt_phase = 26
			_pt_t = 0.0
		26:
			if _pt_t > 0.3:
				var v = SaveService.setting("text")
				print("PADTEST nav_settings=%d applied=%.2f" % [
					1 if (v is float and absf(v - 1.18) < 0.001) else 0,
					v if v is float else -1.0])
				world._pt_jb(JOY_BUTTON_B, true)    # back out of settings
				world._pt_phase = 27
				_pt_t = 0.0
		27:
			world._pt_jb(JOY_BUTTON_B, false)
			world._pt_phase = 28
			_pt_t = 0.0
		28:
			if _pt_t > 0.3:
				print("PADTEST settings_close=%d" % (1 if not _settings_open else 0))
				world._pt_phase = 29
				_pt_t = 0.0
		29:
			# Row 4: glyph family is a pure name->family decision; both branches assertible
			# without hardware. Then the live prompt must show PAD wording with the Xbox-family
			# glyph (an unnamed injected pad), and a finger must pin it back to touch.
			var fam_ps := 1 if (glyph_family("Wireless Controller") == "ps"
					and glyph_family("Sony Interactive Entertainment DualSense Wireless Controller") == "ps") else 0
			var fam_xbo := 1 if (glyph_family("Xbox 360 Wired Controller") == "xbox"
					and glyph_family("") == "xbox") else 0
			print("PADTEST fam_ps=%d fam_xbox=%d" % [fam_ps, fam_xbo])
			world._pt_jb(JOY_BUTTON_A, true)
			world._pt_phase = 30
			_pt_t = 0.0
		30:
			world._pt_jb(JOY_BUTTON_A, false)
			world._pt_phase = 31
			_pt_t = 0.0
		31:
			if _pt_t > 0.2:
				# A presses while a panel is open never jump, so this press changed nothing but
				# the prompt mode. Footer must be lit in the journal... nothing is open now, so
				# open it and check the footer there.
				print("PADTEST prompt_pad=%d footer=%d" % [
					1 if hint.text.contains("Left stick") else 0,
					1 if (_footers.size() == 3 and _footers[0].visible) else 0])
				_toggle_journal()
				world._pt_phase = 32
				_pt_t = 0.0
		32:
			if _pt_t > 0.2:
				var st := InputEventScreenTouch.new()
				st.pressed = true
				st.index = 5
				st.position = Vector2(50, 900)   # left half, off any button
				Input.parse_input_event(st)
				world._pt_phase = 33
				_pt_t = 0.0
		33:
			if _pt_t > 0.3:
				var up := InputEventScreenTouch.new()
				up.pressed = false
				up.index = 5
				Input.parse_input_event(up)
				print("PADTEST prompt_touch=%d footer_off=%d" % [
					1 if hint.text.contains("Drag the") else 0,
					1 if not _footers[0].visible else 0])
				_toggle_journal()
				world._pt_phase = 34
				_pt_t = 0.0
		# --- M6 rows: the camera settings reached BY PAD, the camera behaviour they actually
		# change, and Talk through Y against a staged resident. Rows 0-33 above are untouched
		# except for the `_pt_dyaw_n` capture, so an older padtest log still diff-matches its
		# prefix; `PADTEST done` only ever printed at the true end, as before.
		34:
			world._pt_jb(JOY_BUTTON_START, true)   # settings, second time: the camera rows
			world._pt_phase = 35
			_pt_t = 0.0
		35:
			world._pt_jb(JOY_BUTTON_START, false)
			world._pt_phase = 36
			_pt_t = 0.0
		36:
			if _pt_t > 0.3:
				print("PADTEST settings2=%d rows=%d" % [1 if _settings_open else 0,
					_pad_nav_rows().size()])
				_pt_nav_target = 6   # cam_sens row
				_pt_nav_next = 48
				_pt_nav_n = 0
				_pt_dn_held = false
				_pt_held_n = 0
				_pt_nav_seen = -1
				world._pt_phase = 100
				_pt_t = 0.0
		48:
			if _pt_t > 0.3:
				# Six downs from row 0 land on row 6: look speed. The caret anchors on the
				# CURRENT value (NORMAL), where a thumb already is.
				print("PADTEST cam_row=%d fi=%d hi=%s" % [
					1 if _pad_fi == 6 and _pad_hi != null else 0, _pad_fi,
					"null" if _pad_hi == null else _pad_hi.text])
				# M6 evidence frame: with --shot this is the one moment that proves focus,
				# the pad footer glyph and the eight-row panel fit in a single capture -
				# the caret is proven to be HERE right now, so no timed screencap races it.
				if world._dev_shot:
					world._take_shot()
				world._pt_jb(JOY_BUTTON_DPAD_RIGHT, true)
				world._pt_phase = 49
				_pt_t = 0.0
		49:
			world._pt_jb(JOY_BUTTON_DPAD_RIGHT, false)
			world._pt_phase = 50
			_pt_t = 0.0
		50:
			if _pt_t > 0.3:
				var cam_btns2: Array = _row_buttons["cam_sens"]
				print("PADTEST cam_move=%d" % (1 if _pad_hi == cam_btns2[2] else 0))
				world._pt_jb(JOY_BUTTON_A, true)    # accept LARGE (1.5x)
				world._pt_phase = 51
				_pt_t = 0.0
		51:
			world._pt_jb(JOY_BUTTON_A, false)
			world._pt_phase = 52
			_pt_t = 0.0
		52:
			if _pt_t > 0.4:
				var cv = SaveService.setting("cam_sens")
				print("PADTEST cam_applied=%d v=%.2f" % [
					1 if (cv is float and absf(cv - 1.5) < 0.001) else 0, cv if cv is float else -1.0])
				world._pt_jb(JOY_BUTTON_B, true)    # back out to measure the camera, pad only
				world._pt_phase = 53
				_pt_t = 0.0
		53:
			world._pt_jb(JOY_BUTTON_B, false)
			world._pt_phase = 54
			_pt_t = 0.0
		54:
			if _pt_t > 0.3:
				print("PADTEST settings3=%d" % (1 if not _settings_open else 0))
				_pt_yaw0 = world.rig.get_yaw()
				world._pt_axis(2, 1.0)              # same hold as row 1, at 1.5x now
				world._pt_phase = 55
				_pt_t = 0.0
		55:
			if _pt_t > 0.7:
				var dyaw_big := absf(wrapf(world.rig.get_yaw() - _pt_yaw0, -PI, PI))
				print("PADTEST look_sens=%d dyaw=%.2f scaled=%d" % [
					1 if dyaw_big > 0.15 else 0, dyaw_big,
					1 if dyaw_big >= _pt_dyaw_n * 1.25 else 0])
				world._pt_axis(2, 0.0)
				_pt_pitch0 = world.rig.pitch
				world._pt_axis(3, -1.0)             # look_up at default (un-inverted) Y
				world._pt_phase = 56
				_pt_t = 0.0
		56:
			if _pt_t > 0.7:
				var dpn: float = world.rig.pitch - _pt_pitch0
				print("PADTEST look_pitch_norm=%d dpitch=%.3f" % [1 if dpn < -0.05 else 0, dpn])
				world._pt_axis(3, 0.0)
				world._pt_phase = 57
				_pt_t = 0.0
		57:
			world._pt_jb(JOY_BUTTON_START, true)    # settings, third time: invert Y
			world._pt_phase = 58
			_pt_t = 0.0
		58:
			world._pt_jb(JOY_BUTTON_START, false)
			world._pt_phase = 59
			_pt_t = 0.0
		59:
			if _pt_t > 0.3:
				# Fresh settings panel: the walker starts at row 0 again, seven rows down.
				_pt_nav_target = 7   # invert_y row
				_pt_nav_next = 73
				_pt_nav_n = 0
				_pt_dn_held = false
				_pt_held_n = 0
				_pt_nav_seen = -1
				world._pt_phase = 100
				_pt_t = 0.0
		73:
			if _pt_t > 0.3:
				var inv_btns: Array = _row_buttons["invert_y"]
				print("PADTEST inv_row=%d on_off=%d" % [
					1 if _pad_fi == 7 and _pad_hi != null else 0,
					1 if _pad_hi == inv_btns[0] else 0])
				world._pt_jb(JOY_BUTTON_DPAD_RIGHT, true)
				world._pt_phase = 74
				_pt_t = 0.0
		74:
			world._pt_jb(JOY_BUTTON_DPAD_RIGHT, false)
			world._pt_phase = 75
			_pt_t = 0.0
		75:
			if _pt_t > 0.3:
				var inv_btns2: Array = _row_buttons["invert_y"]
				print("PADTEST inv_move=%d" % (1 if _pad_hi == inv_btns2[1] else 0))
				world._pt_jb(JOY_BUTTON_A, true)    # accept ON
				world._pt_phase = 76
				_pt_t = 0.0
		76:
			world._pt_jb(JOY_BUTTON_A, false)
			world._pt_phase = 77
			_pt_t = 0.0
		77:
			if _pt_t > 0.4:
				print("PADTEST inv_applied=%d" % (1 if bool(SaveService.setting("invert_y")) else 0))
				world._pt_jb(JOY_BUTTON_B, true)
				world._pt_phase = 78
				_pt_t = 0.0
		78:
			world._pt_jb(JOY_BUTTON_B, false)
			world._pt_phase = 79
			_pt_t = 0.0
		79:
			if _pt_t > 0.3:
				print("PADTEST settings4=%d" % (1 if not _settings_open else 0))
				# The previous look_up parked pitch near its bottom clamp; pin it against a
				# clamp FIRST (look_down with invert ON drives pitch down to the floor) so
				# the look_up hold below can only move one way: up if invert really flipped
				# the axis, back down if it did not.
				world._pt_axis(3, 1.0)              # look_down hold
				world._pt_phase = 80
				_pt_t = 0.0
		80:
			if _pt_t > 0.9:
				_pt_pitch0 = world.rig.pitch
				world._pt_axis(3, -1.0)             # look_up again - inverted now
				world._pt_phase = 81
				_pt_t = 0.0
		81:
			if _pt_t > 0.9:
				var dpi: float = world.rig.pitch - _pt_pitch0
				print("PADTEST look_invert=%d dpitch=%.3f" % [1 if dpi > 0.05 else 0, dpi])
				world._pt_axis(3, 0.0)
				world._pt_phase = 82
				_pt_t = 0.0
		82:
			# Talk through the shipped pad path: Y -> the same on_talk_pressed() a finger
			# on the TALK pill calls. Needs the --npc staging; without it the row records a
			# skip rather than pretending, and only --padtest --npc 0 proves the dialogue.
			# Rows 1-2 walked the player away from the staged resident, so re-stage first:
			# the shipped proximity gate still decides whether TALK exists at all.
			if world._dev_npc >= 0 and world._dev_npc < world.residents.size():
				world.player.global_position = \
					world.residents[world._dev_npc].node.global_position + Vector3(0.0, 0.0, 2.4)
				world._pt_phase = 83
			else:
				print("PADTEST dialogue=skip")
				world._pt_phase = 200
			_pt_t = 0.0
		83:
			if _pt_t > 0.35:
				print("PADTEST dialogue_stage=%d" % (1 if talk_btn != null and talk_btn.visible else 0))
				world._pt_jb(JOY_BUTTON_Y, true)
				world._pt_phase = 84
				_pt_t = 0.0
		84:
			if _pt_t > 0.15:
				world._pt_jb(JOY_BUTTON_Y, false)
				world._pt_phase = 85
				_pt_t = 0.0
		85:
			if _pt_t > 0.6:
				print("PADTEST dialogue_open=%d" % (1 if _dlg_open else 0))
				_pt_dlg0 = dlg_line.text
				world._pt_jb(JOY_BUTTON_Y, true)    # advance a line with the same button
				world._pt_phase = 86
				_pt_t = 0.0
		86:
			if _pt_t > 0.15:
				world._pt_jb(JOY_BUTTON_Y, false)
				world._pt_phase = 87
				_pt_t = 0.0
		87:
			if _pt_t > 0.6:
				print("PADTEST dialogue_adv=%d" % (
					1 if (_dlg_open and dlg_line.text != _pt_dlg0) else 0))
				world._pt_phase = 200
				_pt_t = 0.0
		# --- M7 rows: the pause panel through the shipped pad path. B (BACK/ui_cancel)
		# with nothing open opens it; the rows use Godot's NATIVE focus, so the walk below
		# reads the real focus owner as its authority (the same serialized one-press-in-
		# flight discipline M6 learned from the dropped-DPAD measurements).
		200:
			world._pt_jb(JOY_BUTTON_B, true)
			world._pt_phase = 201
			_pt_t = 0.0
		201:
			world._pt_jb(JOY_BUTTON_B, false)
			world._pt_phase = 202
			_pt_t = 0.0
		202:
			if _pt_t > 0.45:
				print("PAUSETEST open=%d saved=%d focus=%s" % [
					1 if _pause_open else 0, world._pause_saves, _pt_focus_key()])
				_pw_n = 0
				_pw_seen = _pt_focus_key()
				_pw_held = false
				_pw_hn = 0
				world._pt_phase = 203
				_pt_t = 0.0
		203:
			# Walk the native focus down to the JOURNAL row, caret-as-authority style.
			if _pt_t >= 0.12:
				_pt_t = 0.0
				_pw_n += 1
				var fk := _pt_focus_key()
				if _pw_held:
					world._pt_jb(JOY_BUTTON_DPAD_DOWN, false)
					_pw_held = false
					_pw_hn += 1
				elif fk == "journal":
					print("PAUSETEST walk=%d" % _pw_n)
					world._pt_phase = 204
					_pt_t = 0.0
				elif _pw_n > 60:
					print("PAUSETEST bail=1 focus=%s" % fk)
					world._pt_phase = 211
					_pt_t = 0.0
				elif _pw_hn == 0 or fk != _pw_seen or _pw_hn >= 3:
					_pw_seen = fk
					world._pt_jb(JOY_BUTTON_DPAD_DOWN, true)
					_pw_held = true
					_pw_hn = 0
				else:
					_pw_hn += 1
		204:
			_pw_landed = _pt_focus_key() == "journal"
			world._pt_jb(JOY_BUTTON_A, true)
			world._pt_phase = 205
			_pt_t = 0.0
		205:
			world._pt_jb(JOY_BUTTON_A, false)
			world._pt_phase = 206
			_pt_t = 0.0
		206:
			if _pt_t > 0.5:
				print("PAUSETEST nav_journal=%d journal_open=%d paused0=%d pause_closed=%d" % [
					1 if _pw_landed else 0, 1 if journal.visible else 0,
					1 if not world._paused else 0, 1 if not _pause_open else 0])
				world._pt_jb(JOY_BUTTON_B, true)
				world._pt_phase = 207
				_pt_t = 0.0
		207:
			world._pt_jb(JOY_BUTTON_B, false)
			world._pt_phase = 208
			_pt_t = 0.0
		208:
			if _pt_t > 0.3:
				world._pt_jb(JOY_BUTTON_B, true)   # reopen: the pause is a place, not a one-way door
				world._pt_phase = 209
				_pt_t = 0.0
		209:
			world._pt_jb(JOY_BUTTON_B, false)
			world._pt_phase = 210
			_pt_t = 0.0
		210:
			if _pt_t > 0.45:
				print("PAUSETEST journal_closed=%d reopen=%d" % [
					1 if not journal.visible else 0, 1 if _pause_open else 0])
				world._pt_jb(JOY_BUTTON_B, true)
				world._pt_phase = 211
				_pt_t = 0.0
		211:
			world._pt_jb(JOY_BUTTON_B, false)
			world._pt_phase = 212
			_pt_t = 0.0
		212:
			if _pt_t > 0.45:
				print("PAUSETEST closed=%d paused0=%d quit_reported=%d" % [
					1 if not _pause_open else 0, 1 if not world._paused else 0,
					1 if _pause_pts.has("quit") else 0])
				print("PAUSETEST done")
				world._pt_phase = 90
				_pt_t = 0.0
		90:
			print("PADTEST done")
			world._padtest_on = false
		100:
			if _pt_t > 0.12:
				# Press-walk the focus down one row at a time until the CARET itself reports
				# the target row (or the bail counter fires and the next print tells the truth
				# about it). The single-frame press/release rhythm the older rows used dropped
				# roughly one DPAD_DOWN press in six on this machine - measured, not
				# theorised - and a harness that assumes its own events landed is a harness
				# that can lie. The caret is the authority; the events are a request.
				#
				# STRICT SERIALIZATION (M6): the old loop re-checked `_pad_fi >= target` on a
				# fixed 0.12 s tick, which is ~1 frame when the tablet/desktop is loaded (a
				# concurrent gate run dropped this build to 9 fps and the walker walked past
				# row 6 to row 7, failing cam_row). So a new press is only injected after the
				# PREVIOUS one visibly moved the caret: one press in flight, never two, and
				# the loop is framerate-independent by construction. Overshoot is impossible
				# and a bail still reports the real caret row.
				_pt_nav_n += 1
				if _pt_dn_held:
					# A press is in flight: release it, then wait for the caret to move.
					world._pt_jb(JOY_BUTTON_DPAD_DOWN, false)
					_pt_dn_held = false
					_pt_held_n += 1
					_pt_t = 0.0
				elif _pad_fi == _pt_nav_target:
					# Landed on the target row. Give one settle tick with no press so the
					# input queue drains, then hand over.
					_pt_nav_n = 0
					_pt_held_n = 0
					world._pt_phase = _pt_nav_next
					_pt_t = 0.0
				elif _pad_fi > _pt_nav_target or _pt_nav_n > 60:
					# Overshoot (cannot happen with serialization) or bail: fail honestly.
					_pt_nav_n = 0
					_pt_held_n = 0
					world._pt_phase = _pt_nav_next
					_pt_t = 0.0
				elif _pt_held_n == 0 or _pad_fi != _pt_nav_seen or _pt_held_n >= 3:
					# Caret settled at a non-target row (or the last press went deaf for 3
					# ticks - the measured ~1-in-6 drop): inject exactly one press and mark
					# the row it was injected from. _pt_held_n==0 covers the first press.
					_pt_nav_seen = _pad_fi
					world._pt_jb(JOY_BUTTON_DPAD_DOWN, true)
					_pt_dn_held = true
					_pt_held_n = 0
					_pt_t = 0.0
				else:
					# Press still being consumed by the engine: wait, do not re-press.
					_pt_held_n += 1
					_pt_t = 0.0
