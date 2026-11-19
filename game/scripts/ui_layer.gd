extends CanvasLayer
## Touch-first HUD: floating joystick (left half), camera drag (right half), JUMP,
## live atlas preview + full map, journal, clock, toasts. Built entirely in code.

const JOY_BASE := 78.0
var joy_r := JOY_BASE        # JOY_BASE scaled by the joystick size setting
var _right_hand := false     # move-side flip from Settings
var _reduced_motion := false

var world
var pad: Control
var root: Control
var joy_center := Vector2.ZERO
var joy_pos := Vector2.ZERO
var joy_id := -1
var cam_id := -1
var base_tex: ImageTexture
var preview_fog: TextureRect
var fullmap: Control
var fullmap_holder: Control
var fullmap_fog: TextureRect
var fullmap_base: TextureRect
var player_dot: ColorRect
var journal: Control
var journal_box: VBoxContainer
var toast: Label
var clock: Label
var counter: Label
var hint: Label
var stam: ColorRect
var completion: Label
var _toast_tw: Tween
var _hint_timer := 18.0


# Harbor residents (item 3): one contextual touch button plus a dialogue panel.
var talk_btn: Button
var dialogue: PanelContainer
var dlg_name: Label
var dlg_line: Label
var dlg_next: Button
var _dlg_open := false
var hud_settings: Button
var settings_panel: Control
var region_legend: Label            # atlas footer: where you are, and how much of it you know
var cluster: HBoxContainer      # thumb cluster; settings moves it for handedness
var cluster_anchor_left := Vector2(-620, -190)
var _settings_open := false
var _spot_rows := {}
var _row_buttons := {}
var _row_values := {}
# Where the HUD buttons actually land on the real panel, reported once for the device gate.
var hud_journal: Button
var hud_atlas: Button
var hud_jump: Button
var _pt_report := 2.5

func setup(w) -> void:
	world = w
	layer = 10
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font_size = 26
	root.theme = th
	add_child(root)

	pad = Control.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_STOP
	pad.gui_input.connect(_on_pad_gui)
	pad.draw.connect(_on_pad_draw)
	root.add_child(pad)

	_build_hud()
	_build_fullmap()
	_build_journal()


func _build_hud() -> void:
	# Top-right: live atlas preview + buttons.
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	panel.position = Vector2(-186, 10)
	panel.custom_minimum_size = Vector2(176, 176)
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.05, 0.08, 0.10, 0.72)
	psb.set_corner_radius_all(16)
	psb.set_content_margin_all(8)
	panel.add_theme_stylebox_override("panel", psb)
	root.add_child(panel)

	var prev := Control.new()
	prev.custom_minimum_size = Vector2(160, 160)
	panel.add_child(prev)
	preview_fog = TextureRect.new()
	_preview_tex(prev, preview_fog, true)

	# Thumb cluster, bottom right: journal, atlas, jump.
	cluster = HBoxContainer.new()
	cluster.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	cluster.position = Vector2(-620, -190)
	cluster.add_theme_constant_override("separation", 18)
	root.add_child(cluster)
	var book_btn := _round_btn("JOURNAL")
	book_btn.pressed.connect(_toggle_journal)
	cluster.add_child(book_btn)
	hud_journal = book_btn
	var atlas_btn := _round_btn("ATLAS")
	atlas_btn.pressed.connect(_toggle_fullmap)
	cluster.add_child(atlas_btn)
	hud_atlas = atlas_btn

	# Jump button, in the thumb cluster.
	var gb := _round_btn("SET")
	gb.pressed.connect(toggle_settings)
	cluster.add_child(gb)
	hud_settings = gb

	var jb := Button.new()
	jb.text = "JUMP"
	jb.focus_mode = Control.FOCUS_NONE
	jb.custom_minimum_size = Vector2(150, 150)
	var jsb := StyleBoxFlat.new()
	jsb.bg_color = Color(0.10, 0.14, 0.16, 0.55)
	jsb.set_corner_radius_all(75)
	jb.add_theme_stylebox_override("normal", jsb)
	jb.add_theme_stylebox_override("hover", jsb)
	jb.add_theme_stylebox_override("pressed", jsb)
	jb.add_theme_font_size_override("font_size", 30)
	jb.button_down.connect(func(): world.player.ui_jump = true)
	jb.button_up.connect(func(): world.player.ui_jump = false)
	cluster.add_child(jb)
	hud_jump = jb
	cluster_anchor_left = cluster.position

	# Stamina: a thin band over the thumb cluster. Hidden while full so the HUD stays calm,
	# warm amber as it drains, which is the only cue that climbing and gliding cost something.
	stam = ColorRect.new()
	stam.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	stam.position = Vector2(-620, -214)
	stam.size = Vector2(426, 9)
	stam.color = Color(0.96, 0.86, 0.58, 0.8)
	stam.visible = false
	root.add_child(stam)

	# Top-left: clock + counter.
	var info := VBoxContainer.new()
	info.set_anchors_preset(Control.PRESET_TOP_LEFT)
	info.position = Vector2(16, 12)
	root.add_child(info)
	clock = Label.new()
	clock.text = "Day 1   06:00"
	_label_shadow(clock)
	info.add_child(clock)
	counter = Label.new()
	counter.text = "Found 0 / 18"
	counter.add_theme_color_override("font_color", Color(1.0, 0.93, 0.65))
	_label_shadow(counter)
	info.add_child(counter)

	toast = Label.new()
	toast.set_anchors_preset(Control.PRESET_TOP_WIDE)
	toast.position = Vector2(0, 70)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_font_size_override("font_size", 34)
	toast.add_theme_color_override("font_color", Color(1.0, 0.97, 0.8))
	_label_shadow(toast)
	toast.modulate.a = 0.0
	root.add_child(toast)

	hint = Label.new()
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position = Vector2(16, -64)
	hint.text = move_hint()
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	_label_shadow(hint)
	root.add_child(hint)

	completion = Label.new()
	completion.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	completion.position = Vector2(-300, -240)
	completion.custom_minimum_size = Vector2(600, 60)
	completion.text = "Every corner of Drift Isle is on your map."
	completion.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	completion.add_theme_font_size_override("font_size", 36)
	completion.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	_label_shadow(completion)
	completion.visible = false
	root.add_child(completion)

	# TALK only appears when a resident is in earshot, and it sits above the cluster rather
	# than joining it, so the other buttons never shift when a conversation becomes possible.
	# Anchored in pixels above the thumb cluster rather than by viewport fraction: the HUD
	# cluster itself is offset in pixels, so a fractional anchor lands on top of JOURNAL on a
	# small window. The device gate taps it, so its centre is (W-560, H-270) by construction.
	talk_btn = _round_btn("TALK")
	talk_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	talk_btn.position = Vector2(-620, -330)
	talk_btn.visible = false
	talk_btn.pressed.connect(func() -> void:
		if world != null:
			world.on_talk_pressed())
	root.add_child(talk_btn)
	_build_dialogue()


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
	dlg_next = _btn("NEXT")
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
	# Insert base below the fog preview: rebuild the preview child order.
	preview_fog.get_parent().add_child(prev_base)
	preview_fog.get_parent().move_child(prev_base, 0)
	prev_base.set_anchors_preset(Control.PRESET_FULL_RECT)
	prev_base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prev_base.stretch_mode = TextureRect.STRETCH_SCALE
	prev_base.texture = base_tex
	fullmap_base.texture = base_tex


func set_fog(tex: Texture2D) -> void:
	preview_fog.texture = tex
	fullmap_fog.texture = tex


func set_clock(day: int, hour: float) -> void:
	var hh := int(hour)
	var mm := int(fmod(hour, 1.0) * 60.0)
	clock.text = "Day %d   %02d:%02d" % [day, hh, mm]


func set_counter(found: int, total: int) -> void:
	counter.text = "Found %d / %d" % [found, total]


func show_toast(text: String) -> void:
	toast.text = text
	toast.modulate.a = 1.0
	if _toast_tw != null and _toast_tw.is_valid():
		toast.modulate.a = 1.0
	_toast_tw = create_tween()
	_toast_tw.tween_interval(2.2)
	if _reduced_motion:
		# Same message for the same time, but it disappears instead of fading out.
		_toast_tw.tween_callback(func() -> void: toast.modulate.a = 0.0)
	else:
		_toast_tw.tween_property(toast, "modulate:a", 0.0, 1.2)


func show_completion() -> void:
	completion.visible = true


func hide_hint() -> void:
	hint.visible = false


var _talk_pt_t := 0.0


func _process(delta: float) -> void:
	if stam != null and world != null and world.player != null:
		var k := clampf(world.player.stamina / 100.0, 0.0, 1.0)
		stam.size = Vector2(426.0 * k, 9.0)
		stam.color = Color(0.96, 0.86, 0.58, 0.8).lerp(Color(0.93, 0.44, 0.28, 0.92), 1.0 - k)
		stam.visible = k < 0.995 or world.player.climbing or world.player.gliding
	pad.queue_redraw()
	preview_fog.queue_redraw()   # fog ImageTexture updates in place; force a repaint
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
			print("UPOINT journal=%d,%d atlas=%d,%d jump=%d,%d settings=%d,%d scale=%.3f" % [
				int(jp.x), int(jp.y), int(ap.x), int(ap.y), int(mp.x), int(mp.y),
				int(sp.x), int(sp.y), _ui_scale()])

	if talk_btn != null and talk_btn.visible:
		_talk_pt_t -= delta
		if _talk_pt_t <= 0.0:
			_talk_pt_t = 1.0
			var pt := _screen_pt(talk_btn)
			print("TALKPOINT %d %d scale=%.3f" % [int(pt.x), int(pt.y), _ui_scale()])

	if _hint_timer > 0.0:
		_hint_timer -= delta
		if _hint_timer <= 0.0:
			hint.visible = false
	if fullmap.visible:
		var s := 560.0 / Island.MAP_SIZE
		var c := Island.world_to_map(world.player.global_position.x, world.player.global_position.z)
		player_dot.position = Vector2(c) * s - Vector2(6, 6)


# ---------------------------------------------------------------- input

func _on_pad_gui(ev: InputEvent) -> void:
	var half := pad.size.x * 0.45
	# Handedness decides which half drives movement; the other half always controls the view.
	var move_left := not _right_hand
	var in_move := func(x: float) -> bool:
		return x < half if move_left else x > pad.size.x - half
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if in_move.call(ev.position.x) and joy_id == -1:
				joy_id = ev.index
				joy_center = ev.position
				joy_pos = ev.position
				pad.queue_redraw()
			elif cam_id == -1:
				cam_id = ev.index
		else:
			if ev.index == joy_id:
				joy_id = -1
				world.player.ui_move = Vector2.ZERO
				pad.queue_redraw()
			if ev.index == cam_id:
				cam_id = -1
	elif ev is InputEventScreenDrag:
		if ev.index == joy_id:
			_set_joy(ev.position)
		elif ev.index == cam_id:
			world.rig.drag(ev.relative.x, ev.relative.y)
	elif ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and in_move.call(ev.position.x) and joy_id == -1:
				joy_id = 0
				joy_center = ev.position
				joy_pos = ev.position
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
	pad.queue_redraw()


func _on_pad_draw() -> void:
	# The resting joystick belongs on the move side, wherever the player put it.
	var rest := Vector2(150.0 if not _right_hand else pad.size.x - 150.0, pad.size.y - 170.0)
	pad.draw_circle(rest, joy_r, Color(1, 1, 1, 0.13))
	pad.draw_circle(rest, joy_r, Color(1, 1, 1, 0.30), false, 3.0)
	pad.draw_circle(rest, 30.0, Color(1, 1, 1, 0.22))
	if joy_id == -1:
		return
	pad.draw_circle(joy_center, joy_r, Color(1, 1, 1, 0.16))
	pad.draw_circle(joy_center, joy_r, Color(1, 1, 1, 0.35), false, 3.0)
	pad.draw_circle(joy_pos, 30.0, Color(1, 1, 1, 0.45))


# ---------------------------------------------------------------- panels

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
	return b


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
	sb.set_content_margin_all(22)
	pc.add_theme_stylebox_override("panel", sb)
	center.add_child(pc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	pc.add_child(box)
	var head := Label.new()
	head.text = title
	head.add_theme_font_size_override("font_size", 34)
	head.add_theme_color_override("font_color", Color(0.25, 0.18, 0.10))
	box.add_child(head)
	return box


func _build_fullmap() -> void:
	var box := _panel("Atlas of Drift Isle")
	fullmap = box.get_parent().get_parent()   # the CenterContainer
	fullmap.visible = false
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(560, 560)
	box.add_child(holder)
	fullmap_holder = holder
	fullmap_base = TextureRect.new()
	_preview_tex(holder, fullmap_base, false)
	fullmap_fog = TextureRect.new()
	_preview_tex(holder, fullmap_fog, true)
	player_dot = ColorRect.new()
	player_dot.color = Color(0.95, 0.35, 0.2)
	player_dot.size = Vector2(12, 12)
	holder.add_child(player_dot)
	region_legend = Label.new()
	region_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	region_legend.add_theme_font_size_override("font_size", 20)
	region_legend.add_theme_color_override("font_color", Color(0.4, 0.34, 0.27))
	box.add_child(region_legend)
	var close := _btn("CLOSE")
	close.pressed.connect(_toggle_fullmap)
	box.add_child(close)
	set_region_legend("isle")


func _toggle_fullmap() -> void:
	fullmap.visible = not fullmap.visible
	journal.visible = false


## The HUD is authored in a 1280x720 base space and stretched onto the panel by Godot, so
## any arithmetic on `wm size` lands somewhere else. Map a control through the real canvas
## transform and the stretch scale instead; this is what the device gate taps by.
func _ui_scale() -> float:
	var base := get_viewport().get_visible_rect().size
	var win := get_window().size
	if base.x > 0.0 and base.y > 0.0 and win.x > 0 and win.y > 0:
		return minf(float(win.x) / base.x, float(win.y) / base.y)
	return 1.0


func _screen_pt(ctl: Control) -> Vector2:
	if ctl == null:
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


func _build_journal() -> void:
	var box := _panel("Field Journal")
	journal = box.get_parent().get_parent()
	journal.visible = false
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 420)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	journal_box = VBoxContainer.new()
	journal_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	journal_box.add_theme_constant_override("separation", 10)
	scroll.add_child(journal_box)
	var close := _btn("CLOSE")
	close.pressed.connect(_toggle_journal)
	box.add_child(close)


func _rebuild_journal() -> void:
	for c in journal_box.get_children():
		c.queue_free()
	# Region by region: the journal is a record of where you have been, not just of what the
	# categories were. A region you have not set foot in still shows its empty columns.
	for r in Island.REGIONS:
		var rid := String(r.id)
		var head := Label.new()
		head.text = "%s  -  %d / %d found" % [
			String(r.name).to_upper(), region_found(rid), Island.region_count(rid)]
		head.add_theme_font_size_override("font_size", 26)
		head.add_theme_color_override("font_color", Color(0.30, 0.20, 0.08))
		journal_box.add_child(head)
		var blurb := Label.new()
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blurb.text = "    " + String(r.blurb)
		blurb.add_theme_font_size_override("font_size", 20)
		blurb.add_theme_color_override("font_color", Color(0.42, 0.36, 0.28))
		journal_box.add_child(blurb)
	var cats := ["Places", "Views", "Curios", "Creatures"]
	for cat in cats:
		var h := Label.new()
		h.text = cat.to_upper()
		h.add_theme_font_size_override("font_size", 24)
		h.add_theme_color_override("font_color", Color(0.55, 0.35, 0.15))
		journal_box.add_child(h)
		for e in Island.DISCOVERABLES:
			if e.cat != cat:
				continue
			# Once there is more than one region, every entry says which one it belongs to:
			# "Lochan Grey - Greydown Moor" is somewhere to walk to, "Lochan Grey" is not.
			var reg := String(e.get("region", "isle"))
			var suffix := "" if Island.REGIONS.size() < 2 else "  -  " + Island.region_name(reg)
			var row := VBoxContainer.new()
			var name_l := Label.new()
			name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if SaveService.is_found(e.id):
				name_l.text = String(e.name) + suffix
				name_l.add_theme_color_override("font_color", Color(0.16, 0.12, 0.08))
				row.add_child(name_l)
				var body := Label.new()
				body.text = "    " + String(e.text)
				body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				body.add_theme_font_size_override("font_size", 22)
				body.add_theme_color_override("font_color", Color(0.35, 0.30, 0.24))
				row.add_child(body)
			else:
				name_l.text = "???  -  not found yet"
				name_l.add_theme_color_override("font_color", Color(0.5, 0.46, 0.38))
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
	talk_btn.visible = on or _dlg_open
	if _dlg_open:
		talk_btn.text = "NEXT"
	else:
		talk_btn.text = "TALK"


func open_dialogue(who: String, line: String, last: bool) -> void:
	_dlg_open = true
	dialogue.visible = true
	dlg_name.text = who
	dlg_line.text = line
	dlg_next.text = "FINISH" if last else "NEXT"
	set_talk(true, who)


func close_dialogue() -> void:
	_dlg_open = false
	dialogue.visible = false
	set_talk(false, "")


func dialogue_open() -> bool:
	return _dlg_open


## Residents get their own journal section rather than a fake discoverable category: the
## discovery counter and the atlas are about places, and 5 of 20 would distort both.
func _rebuild_residents() -> void:
	var h := Label.new()
	h.text = "RESIDENTS MET"
	h.add_theme_font_size_override("font_size", 24)
	h.add_theme_color_override("font_color", Color(0.55, 0.35, 0.15))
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
		if SaveService.is_met(String(r.id)):
			name_l.text = String(r.name)
			name_l.add_theme_color_override("font_color", Color(0.16, 0.12, 0.08))
			row.add_child(name_l)
			var body := Label.new()
			body.text = "    " + String(r.note)
			body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			body.add_theme_font_size_override("font_size", 22)
			body.add_theme_color_override("font_color", Color(0.35, 0.30, 0.24))
			row.add_child(body)
		else:
			name_l.text = "???  -  not met yet"
			name_l.add_theme_color_override("font_color", Color(0.5, 0.46, 0.38))
			row.add_child(name_l)
		journal_box.add_child(row)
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
		_report_setting_spots()


func _build_settings() -> void:
	var box := _panel("SETTINGS")
	settings_panel = box.get_parent().get_parent()   # the CenterContainer, like the other panels
	# The shared panel frame is 700x600; this sheet has five rows, so it gets its own size and a
	# layout that fits inside a 800-high base viewport instead of running off the bottom.
	box.get_parent().custom_minimum_size = Vector2(830, 600)
	settings_panel.visible = false
	box.add_theme_constant_override("separation", 10)
	_setting_row(box, "text", "Text size", ["SMALL", "NORMAL", "LARGE"], [0.88, 1.0, 1.18])
	_setting_row(box, "joy", "Joystick size", ["SMALL", "NORMAL", "LARGE"], [0.85, 1.0, 1.2])
	_setting_row(box, "right_hand", "Move with", ["LEFT THUMB", "RIGHT THUMB"], [false, true])
	_setting_row(box, "reduced_motion", "Motion", ["FULL", "REDUCED"], [false, true])
	_setting_row(box, "fps30", "Frame rate", ["SMOOTH 60", "GENTLE 30"], [false, true])
	var close := _btn("CLOSE")
	close.custom_minimum_size = Vector2(0, 50)
	close.pressed.connect(toggle_settings)
	box.add_child(close)
	# The panel covers the thumb cluster, so CLOSE is the only way out by touch: report it the
	# same way as the rows, because a control the harness cannot locate is a control nobody can
	# prove works.
	_spot_rows["close"] = close
	var note := Label.new()
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Saved right away, and back next time you open the game. Reduced motion stills the bobbing markers, the birds, the lighthouse beam and the camera's drift back to level."
	note.add_theme_font_size_override("font_size", 18)
	note.add_theme_color_override("font_color", Color(0.4, 0.34, 0.27))
	box.add_child(note)
	apply_settings()


func _setting_row(box: VBoxContainer, key: String, title: String, names: Array, values: Array) -> void:
	# Title and choices share a line: five settings have to live in one screenful.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var head := Label.new()
	head.text = title
	head.custom_minimum_size = Vector2(186, 0)
	head.add_theme_font_size_override("font_size", 22)
	head.add_theme_color_override("font_color", Color(0.55, 0.35, 0.15))
	row.add_child(head)
	_row_buttons[key] = []
	_row_values[key] = values
	for i in values.size():
		var b := _btn(String(names[i]))
		b.custom_minimum_size = Vector2(190, 48)
		var v = values[i]
		b.pressed.connect(func() -> void:
			# Saving is not applying. Everything that reads a setting - joystick radius, which
			# half of the screen drives movement, the text sizes, the world's motion scale - is
			# re-read here, so a choice takes effect under the player's finger.
			SaveService.set_setting(key, v)
			apply_settings())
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


func _report_setting_spots() -> void:
	# The device gate taps these rows, so their real positions come from the engine - but only
	# after the container has laid out, otherwise every row reports the same unplaced corner.
	await get_tree().process_frame
	await get_tree().process_frame
	if settings_panel == null or not settings_panel.visible:
		return
	for key in _spot_rows.keys():
		var p := _screen_pt(_spot_rows[key])
		print("SPOT %s=%d,%d" % [key, int(p.x), int(p.y)])


func apply_settings() -> void:
	joy_r = JOY_BASE * float(SaveService.setting("joy"))
	_right_hand = bool(SaveService.setting("right_hand"))
	if cluster != null:
		# Right-handed play puts movement under the right thumb, so the action cluster has to
		# get out of that half and sit bottom-left instead.
		cluster.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT if not _right_hand else Control.PRESET_BOTTOM_LEFT)
		cluster.position = cluster_anchor_left if not _right_hand else Vector2(40.0, -190.0)
	if pad != null:
		pad.queue_redraw()
	if hint != null:
		hint.text = move_hint()
	rescale_text(float(SaveService.setting("text")))
	if world != null and world.has_method("set_reduced_motion"):
		world.set_reduced_motion(bool(SaveService.setting("reduced_motion")))
	_refresh_settings_ui()


## Text size means real text size here, not a whole-UI zoom: every label keeps its own
## override, so walk the HUD and scale the overrides, remembering each one's authored size so
## the setting can be lowered again without drift.
func rescale_text(scale: float) -> void:
	if root == null:
		return
	_scale_labels(root, scale)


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
	if bool(SaveService.setting("right_hand")):
		return "Drag the RIGHT side to walk. Drag the LEFT side to look around."
	return "Drag the LEFT side to walk. Drag the RIGHT side to look around."


## The atlas footer names the region you are standing in and how much of it the journal knows.
func set_region_legend(reg: String) -> void:
	if region_legend == null:
		return
	# Printed as well as drawn: the device gate reads the footer text rather than trusting that
	# a label it cannot see was filled in.
	var txt := "%s  -  %d of %d found.  %s" % [
		Island.region_name(reg), region_found(reg), Island.region_count(reg),
		String(Island.REGIONS[0].blurb) if reg == "isle" else String(Island.REGIONS[1].blurb)]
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


## How many of a region's discoveries this save already knows. Counted here rather than in
## Island, because Island is a data class that a headless tool also compiles, and autoloads do
## not exist there.
func region_found(region: String) -> int:
	var n := 0
	for e in Island.DISCOVERABLES:
		if String(e.get("region", "isle")) == region and SaveService.is_found(String(e.id)):
			n += 1
	return n
