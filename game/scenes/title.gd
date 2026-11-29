extends Control
## M7 title shell (docs/ROADMAP-1.0.md M7). The game boots HERE, not into the island.
## Continue reads the current lane's save, New over an existing save must be confirmed
## first (declining asks nothing but a question: no code path here opens the save for
## writing, and the gate proves the lane's md5 across a decline), and Settings/Credits
## work before any island is assembled.
##
## Dev channel (debug builds only, the same dev_args.txt the world reads):
##   --skip-title   straight to the world, so every existing probe and the device gate
##                  keep their old boot shape. The M7 gate also runs a real title boot.
##   --titletest    walk every panel under keyboard, touch and pad with injected events,
##                  print TITLETEST assertions, and take the M7 title frames.
##   --fresh        pretend no save exists (title hides Continue, New skips confirming).
##
## Native Godot focus drives navigation: the arrow keys, the d-pad (both arrive as the
## built-in ui_up/ui_down actions) and a finger on a button all reach the same handlers,
## A/ui_accept presses the focused button, and BACK/ui_cancel declines/closes the topmost
## panel - the safe direction is the one BACK takes.

const MAIN_SCENE := "res://scenes/main.tscn"

var _ua := PackedStringArray()

var btn_continue: Button
var btn_new: Button
var btn_settings: Button
var btn_credits: Button
var btn_quit: Button

var confirm_panel: Control
var credits_panel: Control
var settings_sheet: Control
var _head: Label
var _tagline: Label
var _confirm_labels: Array = []     # [Control, tr-key] pairs the locale repaint re-reads
var _credits_labels: Array = []
var _settings_heads := {}           # row key -> head Label
var _settings_names := {}           # row key -> [name keys]
var _settings_btns := {}            # row key -> [Button]
var _settings_vals := {}            # row key -> [value]

var _pts := {}                      # button key -> touch point, reported as TPOINT

# --- titletest state -------------------------------------------------------------------
var _tt := -1
var _shot_name := ""
var _shot_t := 0.0
var _t2 := 0.0
var _tw_target := ""
var _tw_mode := "kbd"
var _tw_dir := "down"      # rows above the focus need UP; decided by the caller, not guessed
var _tt_loc := true        # --tt-noloc clears it: the md5-invariant decline-only variant
var _tt_touch := true      # --tt-notouch clears it on Android: in-engine touch injection
						   # has only ever worked on desktop (M5 lesson), so the device
						   # gate drives taps with `adb input tap` at these reported points
var _tt_essave := false    # --tt-essave: stay in Spanish after the round-trip so the next
						   # frame (harness screencap) shows every repaint label in ES
var _tw_next := -1
var _tw_n := 0
var _tw_seen := ""
var _tw_held := false
var _tw_hn := 0


func _ready() -> void:
	_ua = _dev_args()
	var li := _ua.find("--lane")
	if li >= 0 and li + 1 < _ua.size():
		SaveService.lane_override = String(_ua[li + 1]).strip_edges()
	# The save's language, read without loading the save: a Spanish player must not meet an
	# English title first. Read-only: this must never move the save's bytes.
	var peeked := SaveService.peek_save_settings()
	var lang := String(peeked.get("language", ""))
	if lang != "":
		SaveService.settings["language"] = lang
		Strings.apply_language()
	_build()
	# M8: the title scales its text too. Before this the Text size row only reached the
	# island, so a LARGE-text player met a normal-size title (the roadmap's "maximum text
	# scale in all selected locales, including on the M7 panels" check found it). Read the
	# same read-only peek: a scale the player chose must be on screen from the first frame
	# without the title ever writing the save.
	var tscale := float(peeked.get("text", 1.0))
	if tscale != 1.0:
		_scale_labels(self, tscale)
		print("TITLE textscale=%.2f from save" % tscale)
	var has := SaveService.has_save()
	if _ua.has("--fresh"):
		# Same contract as the world's --fresh: this run may not read the player's progress,
		# so the title must not offer a Continue it would not honour.
		SaveService.fresh_from_title = true
		has = false
		print("TITLE fresh=1")
	btn_continue.visible = has
	if has:
		btn_continue.grab_focus()
	else:
		btn_new.grab_focus()
	print("TITLE boot lane=%s continue=%d locale=%s" % [
		SaveService.lane(), 1 if has else 0, TranslationServer.get_locale()])
	if _ua.has("--skip-title"):
		print("TITLE skip=1 lane=%s" % SaveService.lane())
		get_tree().change_scene_to_file.call_deferred(MAIN_SCENE)
		return
	if _ua.has("--ttcontinue"):
		# M7 resume proof: the harness cannot finger-poke CONTINUE on desktop, and this
		# presses the very button handler (not a shortcut around it).
		print("TITLE continue=1 lane=%s" % SaveService.lane())
		_enter_world(false)
		return
	var tsi := _ua.find("--ttshot")
	if tsi >= 0 and tsi + 1 < _ua.size():
		# M8: photograph the shell screens (title, or one sheet: --ttshot credits), so the
		# three-aspect and max-text-scale checks cover them too, not only the island HUD.
		# Runs after the save's text scale was applied, on whatever lane the harness seeded.
		_shot_name = String(_ua[tsi + 1])
		_shot_t = 2.5
		if _shot_name == "credits":
			_open_credits()
	_report_points()
	if _ua.has("--titletest"):
		_tt_loc = not _ua.has("--tt-noloc")
		_tt_touch = not _ua.has("--tt-notouch")
		_tt_essave = _ua.has("--tt-essave")
		_tt = 0
		_t2 = 0.0
		print("AB titletest noloc=%d touch=%d" % [0 if _tt_loc else 1, 1 if _tt_touch else 0])


func _dev_args() -> PackedStringArray:
	# Same debug-only channel as world._dev_args(): user args on desktop, dev_args.txt on
	# Android (Android 16 refuses anything else before the first run creates files/).
	var args := PackedStringArray(OS.get_cmdline_user_args())
	if OS.is_debug_build() and FileAccess.file_exists("user://dev_args.txt"):
		var f := FileAccess.open("user://dev_args.txt", FileAccess.READ)
		if f != null:
			var txt := f.get_as_text().replace("\n", " ").replace("\t", " ")
			for tok in txt.split(" "):
				if String(tok).strip_edges() != "":
					args.append(String(tok).strip_edges())
	return args


# --- build -------------------------------------------------------------------------------

func _build() -> void:
	var sky := ColorRect.new()
	sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	sky.color = Color(0.07, 0.13, 0.15)
	sky.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(sky)
	# A calm two-band horizon: the same dark teal family as the HUD pills, warm sand below.
	var sea := ColorRect.new()
	sea.set_anchors_preset(Control.PRESET_FULL_RECT)
	sea.anchor_top = 0.62
	sea.color = Color(0.13, 0.22, 0.23)
	sea.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sea)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(620, 560)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.89, 0.76, 0.97)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.55, 0.44, 0.30, 0.9)
	sb.set_content_margin_all(26)
	pc.add_theme_stylebox_override("panel", sb)
	center.add_child(pc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	pc.add_child(box)
	_head = Label.new()
	_head.text = tr("title.game")
	_head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_head.add_theme_font_size_override("font_size", 58)
	_head.add_theme_color_override("font_color", Color(0.25, 0.18, 0.10))
	box.add_child(_head)
	_tagline = Label.new()
	_tagline.text = tr("title.tagline")
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tagline.add_theme_font_size_override("font_size", 19)
	_tagline.add_theme_color_override("font_color", Color(0.45, 0.34, 0.22))
	box.add_child(_tagline)
	box.add_child(_spacer(14))
	btn_continue = _mkbtn("title.continue", "continue")
	btn_new = _mkbtn("title.new", "new")
	btn_settings = _mkbtn("title.settings", "settings")
	btn_credits = _mkbtn("title.credits", "credits")
	btn_quit = _mkbtn("title.quit", "quit")
	box.add_child(btn_continue)
	box.add_child(btn_new)
	box.add_child(btn_settings)
	box.add_child(btn_credits)
	box.add_child(btn_quit)
	btn_continue.pressed.connect(_enter_world)
	btn_new.pressed.connect(_on_new)
	btn_settings.pressed.connect(_open_settings)
	btn_credits.pressed.connect(_open_credits)
	btn_quit.pressed.connect(func() -> void:
		print("TITLE quit=1")
		get_tree().quit())
	_build_confirm()
	_build_credits()
	_build_settings()


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _scale_labels(n: Node, scale: float) -> void:
	# M8: same authored-base rule as the world's rescale_text: the authored size is captured
	# once on the node and every scale recomputes from it, so repeat choices cannot drift.
	for c in n.get_children():
		if c is Label:
			var l := c as Label
			if not l.has_meta("fs0"):
				l.set_meta("fs0", float(l.get_theme_font_size("font_size")))
			var base := float(l.get_meta("fs0"))
			l.add_theme_font_size_override("font_size", int(round(base * scale)))
		_scale_labels(c, scale)


func _mkbtn(key: String, pt: String) -> Button:
	# The world's _btn minus FOCUS_NONE: the title is the one screen that uses Godot's
	# native focus, so arrows and d-pad (both ui_up/ui_down) move the highlight for free.
	var b := Button.new()
	b.text = tr(key)
	b.set_meta("pt", pt)
	b.set_meta("i18n", key)
	b.custom_minimum_size = Vector2(340, 56)
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.1, 0.16, 0.18, 0.8)
	s.set_corner_radius_all(12)
	s.set_content_margin_all(12)
	b.add_theme_stylebox_override("normal", s)
	b.add_theme_stylebox_override("hover", s)
	var sp := StyleBoxFlat.new()
	sp.bg_color = Color(0.04, 0.08, 0.09, 0.95)
	sp.set_corner_radius_all(12)
	sp.set_content_margin_all(12)
	b.add_theme_stylebox_override("pressed", sp)
	return b


func _sheet(title_key: String) -> VBoxContainer:
	# The same paper panel family as the in-world panels, on top of everything here.
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(center)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(680, 460)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.94, 0.89, 0.76, 0.97)
	sb.set_corner_radius_all(18)
	sb.set_border_width_all(3)
	sb.border_color = Color(0.55, 0.44, 0.30, 0.9)
	sb.set_content_margin_all(22)
	pc.add_theme_stylebox_override("panel", sb)
	center.add_child(pc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	pc.add_child(box)
	var head := Label.new()
	head.text = tr(title_key)
	head.set_meta("i18n", title_key)   # _repaint re-translates every meta-tagged surface
	head.add_theme_font_size_override("font_size", 32)
	head.add_theme_color_override("font_color", Color(0.25, 0.18, 0.10))
	box.add_child(head)
	var rule := ColorRect.new()
	rule.color = Color(0.34, 0.24, 0.14, 0.7)
	rule.custom_minimum_size = Vector2(0, 2)
	box.add_child(rule)
	return box


func _panel_of(sheet: VBoxContainer) -> Control:
	return sheet.get_parent().get_parent()   # CenterContainer, like the in-world panels


func _build_confirm() -> void:
	var box := _sheet("confirm.title")
	confirm_panel = _panel_of(box)
	confirm_panel.visible = false
	var body := Label.new()
	body.text = tr("confirm.body")
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 21)
	box.add_child(body)
	_confirm_labels = [[box.get_child(0), "confirm.title"], [body, "confirm.body"]]
	var keep := _mkbtn("confirm.keep", "keep")
	keep.custom_minimum_size = Vector2(340, 56)
	var go := _mkbtn("confirm.go", "go")
	go.custom_minimum_size = Vector2(340, 56)
	box.add_child(keep)
	box.add_child(go)
	keep.pressed.connect(_on_decline)
	go.pressed.connect(_on_accept_new)


func _build_credits() -> void:
	var box := _sheet("title.credits")
	credits_panel = _panel_of(box)
	credits_panel.visible = false
	for key in ["credits.engine", "credits.world", "credits.sound", "credits.type", "credits.thanks"]:
		var l := Label.new()
		l.text = tr(key)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", 20)
		l.add_theme_color_override("font_color", Color(0.32, 0.24, 0.14))
		box.add_child(l)
		_credits_labels.append([l, key])
	var close := _mkbtn("ui.btn.close", "close")
	close.custom_minimum_size = Vector2(340, 52)
	box.add_child(close)
	close.pressed.connect(_close_credits)


func _build_settings() -> void:
	var box := _sheet("title.settings")
	settings_sheet = _panel_of(box)
	settings_sheet.visible = false
	# Three rows the player may want BEFORE committing to an island: how big the words are,
	# which language, whether the tablet buzzes. Same SaveService keys as the in-world
	# settings panel, same live-apply-and-save behaviour, and the change also merges into
	# the save that already exists on disk (persist_title_settings) so quitting from here
	# keeps it too.
	_srow(box, "text", "settings.text_size",
		["settings.opt.small", "settings.opt.normal", "settings.opt.large"], [0.88, 1.0, 1.18])
	_srow(box, "language", "settings.language",
		["settings.opt.lang_en", "settings.opt.lang_es", "settings.opt.lang_system"], ["en", "es", "system"])
	_srow(box, "haptics", "settings.haptics", ["settings.opt.off", "settings.opt.on"], [false, true])
	var close := _mkbtn("ui.btn.close", "close")
	close.custom_minimum_size = Vector2(340, 52)
	box.add_child(close)
	close.pressed.connect(_close_settings)


func _srow(box: VBoxContainer, key: String, title: String, names: Array, values: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var head := Label.new()
	head.text = tr(title)
	head.custom_minimum_size = Vector2(170, 0)
	head.add_theme_font_size_override("font_size", 22)
	head.add_theme_color_override("font_color", Color(0.45, 0.26, 0.08))
	row.add_child(head)
	_settings_btns[key] = []
	_settings_vals[key] = values
	_settings_heads[key] = head
	_settings_names[key] = names
	for i in values.size():
		var b := _mkbtn(String(names[i]), "%s%d" % [key, i])
		b.custom_minimum_size = Vector2(150, 48)
		var v = values[i]
		b.pressed.connect(func() -> void:
			SaveService.set_setting(key, v)
			SaveService.persist_title_settings()
			if key == "language":
				_repaint()
			if key == "text":
				# M8: the Text size row has to repaint the title too, not only the island
				# the player has not entered yet. Recomputed from the authored base every
				# time (same meta-fs0 rule as the world's rescale_text), so SMALL→LARGE→SMALL
				# cannot drift.
				_scale_labels(self, float(v))
			_refresh_rows()
			print("TITLE locale=%s after %s" % [TranslationServer.get_locale(), key]))
		row.add_child(b)
		(_settings_btns[key] as Array).append(b)
	_refresh_rows()


func _refresh_rows() -> void:
	for key in _settings_btns.keys():
		var vals: Array = _settings_vals[key]
		var btns: Array = _settings_btns[key]
		var cur = SaveService.setting(key)
		for i in vals.size():
			var b: Button = btns[i]
			b.modulate = Color(0.62, 0.88, 0.55) if vals[i] == cur else Color(0.95, 0.93, 0.88)


func _repaint() -> void:
	# A language change while the title is on screen repaints every text surface here.
	_head.text = tr("title.game")
	_tagline.text = tr("title.tagline")
	for b in [btn_continue, btn_new, btn_settings, btn_credits, btn_quit]:
		b.text = tr(String(b.get_meta("i18n")))
	# Every remaining button made by _mkbtn (sheet closes, confirm pair) carries its key
	# in meta too, so no static label survives a language switch in English.
	for panel in [confirm_panel, credits_panel, settings_sheet]:
		for c in panel.find_children("*", "CanvasItem", true, false):
			if c.has_meta("i18n"):
				if c is Button:
					(c as Button).text = tr(String(c.get_meta("i18n")))
				elif c is Label:
					(c as Label).text = tr(String(c.get_meta("i18n")))
	for pair in _confirm_labels + _credits_labels:
		(pair[0] as Label).text = tr(String(pair[1]))
	for key in _settings_names.keys():
		var head: Label = _settings_heads[key]
		var names: Array = _settings_names[key]
		var btns: Array = _settings_btns[key]
		head.text = tr(_settings_title_keys[key])
		for i in names.size():
			(btns[i] as Button).text = tr(String(names[i]))
	_refresh_rows()


var _settings_title_keys := {"text": "settings.text_size", "language": "settings.language",
	"haptics": "settings.haptics"}


# --- flows -------------------------------------------------------------------------------

func _on_new() -> void:
	if SaveService.has_save():
		# The acceptance line the gate greps beside an md5 before/after pair: asking is the
		# only thing this path does. KEEP returns here with no write anywhere.
		print("CONFIRM open=1 save_exists=1")
		confirm_panel.visible = true
		_report_points_panel(confirm_panel, "CONFIRMPOINT")
		(_find_pt(confirm_panel, "keep") as Button).grab_focus()
	else:
		_enter_world(true)


func _on_decline() -> void:
	confirm_panel.visible = false
	btn_new.grab_focus()
	print("TITLE new_declined=1")


func _on_accept_new() -> void:
	confirm_panel.visible = false
	print("CONFIRM accept=1")
	_enter_world(true)


func _open_credits() -> void:
	credits_panel.visible = true
	_report_points_panel(credits_panel, "CREDITSPOINT")
	(_find_pt(credits_panel, "close") as Button).grab_focus()
	print("CREDITS open=1")


func _close_credits() -> void:
	credits_panel.visible = false
	btn_credits.grab_focus()
	print("CREDITS open=0")


func _open_settings() -> void:
	settings_sheet.visible = true
	_refresh_rows()
	_report_points_panel(settings_sheet, "SETPOINT")
	(_find_pt(settings_sheet, "close") as Button).grab_focus()
	print("TITLE settings_open=1")


func _close_settings() -> void:
	settings_sheet.visible = false
	btn_settings.grab_focus()
	print("TITLE settings_open=0")


func _enter_world(_fresh_via_button: bool = false) -> void:
	if _fresh_via_button:
		SaveService.fresh_from_title = true
	get_tree().change_scene_to_file(MAIN_SCENE)


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventJoypadButton and ev.pressed and (
			ev.button_index == JOY_BUTTON_A or ev.button_index == JOY_BUTTON_B):
		if ev.button_index == JOY_BUTTON_A:
			# Godot's BUILT-IN ui_accept has no gamepad button (Enter/Space only), so on the
			# title's native-focus screens pad A must accept the focused button explicitly -
			# otherwise a real controller is dead on every panel here.
			var f := get_viewport().gui_get_focus_owner()
			if f is Button and (f as Button).is_visible_in_tree() and not (f as Button).disabled:
				(f as Button).emit_signal("pressed")
				accept_event()
		else:
			# Built-in ui_cancel is Escape-only too (Android BACK arrives as Escape, but a
			# controller's B must reach the same safe-exit chain).
			_back()
	elif ev.is_action_pressed("ui_cancel"):
		_back()


func _back() -> void:
	# BACK always points at the safe exit: decline the New question, else close the
	# topmost sheet. It never quits from the base title (that is QUIT's or the OS's).
	if confirm_panel.visible:
		_on_decline()
	elif credits_panel.visible:
		_close_credits()
	elif settings_sheet.visible:
		_close_settings()


# --- self-reporting -----------------------------------------------------------------------

func _pt(c: Control) -> Vector2:
	if c == null:
		return Vector2(-1.0, -1.0)
	var cen := get_canvas_transform() * c.get_global_rect().get_center()
	# The adb tap space is PHYSICAL pixels while this Control lays out in the 1280-wide
	# base space; content_scale_factor reads 1.0 on the tablet even though window/base is
	# 2.3, so use the same window/base ratio the proven in-world _ui_scale reports (M6).
	var sc := _pt_scale()
	return Vector2(cen.x * sc, cen.y * sc)


func _report_points() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	# M13: two layout frames past _ready the title is provably on screen (the same
	# settle rule TPOINT reports under), so TITLE frame timestamps the first
	# rendered title frame for the boot measurement; the harness greps it.
	print("TITLE frame t=%.2f" % (float(Time.get_ticks_msec()) / 1000.0))
	var parts: Array[String] = []
	for b in [btn_continue, btn_new, btn_settings, btn_credits, btn_quit]:
		var p := _pt(b)
		_pts[String(b.get_meta("pt"))] = p
		parts.append("%s=%d,%d" % [String(b.get_meta("pt")), int(p.x), int(p.y)])
	print("TPOINT %s scale=%.3f" % [" ".join(parts), _pt_scale()])


func _pt_scale() -> float:
	var base := get_viewport().get_visible_rect().size
	var win := get_window().size
	if base.x > 0.0 and base.y > 0.0 and win.x > 0 and win.y > 0:
		return minf(float(win.x) / base.x, float(win.y) / base.y)
	return 1.0


func _report_points_panel(panel: Control, tag: String) -> void:
	# Wait for the visible panel to settle (fresh lane: the first layout pass is the
	# slowest) instead of reporting positions whose parent is still resizing.
	var stable_frames := 0
	var last_size := Vector2(-1, -1)
	for i in 12:
		await get_tree().process_frame
		if not panel.visible:
			return
		if panel.size == last_size:
			stable_frames += 1
			if stable_frames >= 2:
				break
		else:
			stable_frames = 0
			last_size = panel.size
	var parts: Array[String] = []
	for c in panel.find_children("*", "Button", true, false):
		var p := _pt(c)
		_pts["%s:%s" % [tag, String(c.get_meta("pt"))]] = p
		parts.append("%s=%d,%d" % [String(c.get_meta("pt")), int(p.x), int(p.y)])
	print("%s %s" % [tag, " ".join(parts)])


func _find_pt(panel: Control, pt: String) -> Control:
	for c in panel.find_children("*", "Button", true, false):
		if String((c as Button).get_meta("pt")) == pt:
			return c
	return null


# --- titletest (dev-only UI walker) --------------------------------------------------------

func _process(delta: float) -> void:
	if _shot_t > 0.0:
		# M8: the --ttshot timer runs independently of the titletest walk machine.
		_shot_t -= delta
		if _shot_t <= 0.0:
			_shot(_shot_name)
	if _tt < 0:
		return
	_t2 += delta
	if _tt == 3:
		_walk_step(delta)
		return
	match _tt:
		0:
			if _t2 > 0.9:
				print("TITLETEST boot focus=%s locale=%s" % [_focus_key(), TranslationServer.get_locale()])
				_shot("m7_title.png")
				_tw_target = "credits"
				_tw_mode = "kbd"
				_tw_next = 4
				_walk_reset()
				_tt = 3
		4:
			_key(KEY_ENTER, true)
			_tt = 5
		5:
			_key(KEY_ENTER, false)
			_tt = 6
			_t2 = 0.0
		6:
			if _t2 > 0.4:
				print("TITLETEST kbd_credits=%d" % (1 if credits_panel.visible else 0))
				_shot("m7_credits.png")
				_key(KEY_ENTER, true)
				_tt = 7
		7:
			_key(KEY_ENTER, false)
			_tt = 8
			_t2 = 0.0
		8:
			if _t2 > 0.4:
				print("TITLETEST kbd_close=%d" % (0 if credits_panel.visible else 1))
				if not _tt_touch:
					print("TITLETEST touch_skipped=1 (adb taps the gate's way)")
					btn_settings.grab_focus()
					_tw_target = "settings"
					_tw_mode = "pad"
					_tw_dir = "up"
					_tw_next = 13
					_walk_reset()
					_tt = 3
					return
				_touch(_pt(btn_credits), true)
				_tt = 9
		9:
			_touch(_pt(btn_credits), false)
			_tt = 10
			_t2 = 0.0
		10:
			if _t2 > 0.4:
				print("TITLETEST touch_credits=%d" % (1 if credits_panel.visible else 0))
				_touch(_pts.get("CREDITSPOINT:close", Vector2(-1, -1)), true)
				_tt = 11
		11:
			_touch(_pts.get("CREDITSPOINT:close", Vector2(-1, -1)), false)
			_tt = 12
			_t2 = 0.0
		12:
			if _t2 > 0.4:
				print("TITLETEST touch_close=%d" % (0 if credits_panel.visible else 1))
				# A real device tap focuses the button it hits (the input stack does it);
				# parse_input_event injection does not, so the pad walk starts nowhere
				# unless the harness re-anchors focus like a finger would have left it.
				btn_settings.grab_focus()
				_tw_target = "settings"
				_tw_mode = "pad"
				_tw_dir = "up"
				_tw_next = 13
				_walk_reset()
				_tt = 3
		13:
			_joy(JOY_BUTTON_A, true)
			_tt = 14
		14:
			_joy(JOY_BUTTON_A, false)
			_tt = 15
			_t2 = 0.0
		15:
			if _t2 > 0.4:
				print("TITLETEST pad_settings=%d" % (1 if settings_sheet.visible else 0))
				if not _tt_touch:
					_close_settings()   # pad B in phase 21 still runs; row taps are the
					_tt = 21           # gate's adb job at the SETPOINT coordinates
					_t2 = 0.0
					return
				if not _tt_loc:
					# --tt-noloc: skip the locale taps (they legitimately persist settings and
					# rewrite the save); this variant leaves every byte untouched so the
					# md5 taken around the whole run proves the DECLINE path writes nothing.
					_touch(_pts.get("SETPOINT:close", Vector2(-1, -1)), true)
					_tt = 171
					return
				if _tt_essave:
					# ES-frame proof mode: tap Spanish and HOLD this state (sheet open) so
					# the harness screencap catches every repainted label, then exit.
					_touch(_pts.get("SETPOINT:language1", Vector2(-1, -1)), true)
					_tt = 152
					return
				# The sheet's rows are proven by TOUCH at engine-reported coordinates
				# (the SETPOINT discipline the device gate uses for the in-world settings
				# rows); pad has already proven the panel walk on the main screen, and a
				# geometric d-pad walk through row buttons could overshoot its target.
				_touch(_pts.get("SETPOINT:language1", Vector2(-1, -1)), true)
				_tt = 151
		152:
			_touch(_pts.get("SETPOINT:language1", Vector2(-1, -1)), false)
			_tt = 153
			_t2 = 0.0
		153:
			if _t2 > 0.4:
				print("TITLETEST es_hold=%d locale=%s" % [
					1 if TranslationServer.get_locale() == "es" else 0,
					TranslationServer.get_locale()])
				_shot("m7_title_es.png")
				print("TITLETEST done")
				_tt = -1
		151:
			_touch(_pts.get("SETPOINT:language1", Vector2(-1, -1)), false)
			_tt = 16
			_t2 = 0.0
		16:
			if _t2 > 0.4:
				print("TITLETEST touch_locale_es=%d locale=%s" % [
					1 if TranslationServer.get_locale() == "es" else 0,
					TranslationServer.get_locale()])
				_shot("m7_title_es.png")
				_touch(_pts.get("SETPOINT:language0", Vector2(-1, -1)), true)
				_tt = 161
		161:
			_touch(_pts.get("SETPOINT:language0", Vector2(-1, -1)), false)
			_tt = 17
			_t2 = 0.0
		17:
			if _t2 > 0.4:
				print("TITLETEST touch_locale_en=%d" % (1 if TranslationServer.get_locale() == "en" else 0))
				_touch(_pts.get("SETPOINT:close", Vector2(-1, -1)), true)
				_tt = 171
		171:
			_touch(_pts.get("SETPOINT:close", Vector2(-1, -1)), false)
			_tt = 21
			_t2 = 0.0
		21:
			if _t2 > 0.4:
				print("TITLETEST touch_settings_close=%d" % (0 if settings_sheet.visible else 1))
				_joy(JOY_BUTTON_B, true)
				_tt = 22
		22:
			_joy(JOY_BUTTON_B, false)
			_tt = 23
			_t2 = 0.0
		23:
			if _t2 > 0.3:
				print("TITLETEST pad_close=%d" % (0 if settings_sheet.visible else 1))
				_tw_target = "new"
				_tw_mode = "pad"
				_tw_next = 24
				_walk_reset()
				_tt = 3
		24:
			_joy(JOY_BUTTON_A, true)
			_tt = 25
		25:
			_joy(JOY_BUTTON_A, false)
			_tt = 26
			_t2 = 0.0
		26:
			if _t2 > 0.4:
				print("TITLETEST confirm=%d" % (1 if confirm_panel.visible else 0))
				_shot("m7_confirm.png")
				_joy(JOY_BUTTON_B, true)   # BACK declines: A on this panel can wipe, never auto-press it
				_tt = 27
		27:
			_joy(JOY_BUTTON_B, false)
			_tt = 28
			_t2 = 0.0
		28:
			if _t2 > 0.4:
				print("TITLETEST decline=%d" % (0 if confirm_panel.visible else 1))
				print("TITLETEST done")
				_tt = -1


func _focus_key() -> String:
	var f := get_viewport().gui_get_focus_owner()
	if f != null and f.has_meta("pt"):
		return String(f.get_meta("pt"))
	return ""


func _walk_reset() -> void:
	_tw_n = 0
	_tw_seen = _focus_key()
	_tw_held = false
	_tw_hn = 0


func _walk_step(delta: float) -> void:
	# M6's lesson, applied: one press in flight, injected only after the previous one
	# visibly moved the focus, retry after dead ticks, bail honest. Framerate-independent.
	if _t2 < 0.12:
		return
	_t2 = 0.0
	_tw_n += 1
	var key := _focus_key()
	if _tw_held:
		_press(_tw_mode, false)
		_tw_held = false
		_tw_hn += 1
	elif key == _tw_target:
		_tw_n = 0
		_tw_hn = 0
		_tt = _tw_next
	elif _tw_n > 60:
		print("TITLETEST bail=1 want=%s focus=%s" % [_tw_target, key])
		_tt = -1
	elif _tw_hn == 0 or key != _tw_seen or _tw_hn >= 3:
		_tw_seen = key
		_press(_tw_mode, true)
		_tw_held = true
		_tw_hn = 0
	else:
		_tw_hn += 1


func _press(mode: String, down: bool) -> void:
	var kbd := KEY_DOWN
	var padb := JOY_BUTTON_DPAD_DOWN
	match _tw_dir:
		"up":
			kbd = KEY_UP
			padb = JOY_BUTTON_DPAD_UP
		"left":
			kbd = KEY_LEFT
			padb = JOY_BUTTON_DPAD_LEFT
	if mode == "kbd":
		_key(kbd, down)
	else:
		_joy(padb, down)


func _key(code: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _joy(btn: int, down: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = btn
	e.pressed = down
	Input.parse_input_event(e)


func _touch(p: Vector2, down: bool) -> void:
	# InputEventScreenTouch carries .position only (no global_position in 4.7 - probed the
	# hard way: assigning it is a runtime error that silently kills the event dispatch).
	var e := InputEventScreenTouch.new()
	e.index = 7
	e.pressed = down
	e.position = p
	Input.parse_input_event(e)


func _shot(nm: String) -> void:
	var img := get_viewport().get_texture().get_image()
	var p := OS.get_user_data_dir() + "/" + nm
	var err := img.save_png(p)
	print("SHOTSAVED %s err=%d" % [p, err])