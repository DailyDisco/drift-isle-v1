extends RefCounted
## The ritual panel's CONTENT, as one function (docs/SLICE-OF-LIFE.md). ui_layer.gd has
## grown long enough that a 200-line panel builder would hide in it; this file keeps the
## whole layout addressable at once. It is not a node and not a scene: it receives the
## real panel VBox and the real `_btn` factory from the HUD, so every button here is
## built, themed and laid out by the same code the journal's CLOSE row uses. That is why
## RITPANEL's coordinates are reported AFTER two layout frames - the engine has already
## placed these controls the way a thumb will find them (the ATLASPOINT precedent).
##
## Callbacks go back into world.gd, which owns the state machine: this file never touches
## SaveService and never decides what is legal, only what is drawn for the state the
## world is in.


## Returns the named buttons it built ("pick_kelp", "stir", "ladle", "skip", ...), so the
## HUD can report their on-screen centres (RITPANEL) and the desktop harness can press
## the very controls a thumb would press.
static func build(box: VBoxContainer, btn: Callable, st: Dictionary, cbs: Dictionary,
		trc: Callable, err: Callable) -> Dictionary:
	var key := String(st.get("id", ""))
	var status := Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 24)
	status.add_theme_color_override("font_color", Color(0.34, 0.24, 0.14))
	box.add_child(status)
	var btns := {}
	match key:
		"harbor_soup":
			_soup(box, btn, st, cbs, trc, err, status, btns)
		_:
			# M12: the four regional rituals share one grammar (docs/SLICE-OF-LIFE.md):
			# a state, a label, one press callback. "peat" counts its stack; "once" and
			# "log" ask for a single press. The world owns the machine; this only draws.
			_press(box, btn, st, cbs, trc, err, status, btns)
	return btns


## The generic panel for a counted-or-single ritual: one button, one status line, and a
## done_today sheet that says so. Button name is "press" for every one of them, so the
## harness and the gate address them by one name across four ids.
static func _press(box: VBoxContainer, btn: Callable, st: Dictionary, cbs: Dictionary,
		trc: Callable, err: Callable, status: Label, btns: Dictionary) -> void:
	var key := String(st.get("id", ""))
	var state := String(st.get("state", "available"))
	match state:
		"available":
			status.text = trc.call(Rituals.ask_key(key))
			var n := int(st.get("press", 0)) + 1
			var b: Button = btn.call(trc.call(Rituals.btn_key(key)) % [n])
			b.pressed.connect(func() -> void:
				if cbs.has("press"):
					cbs.press.call())
			box.add_child(b)
			btns["press"] = b
		"done_today":
			status.text = trc.call(Rituals.done_key(key))
		_:
			err.call("RITPANEL unknown press state=%s" % state)


## The soup pot's three steps: choose (three buttons), stir, ladle - plus skip once the
## pot is a habit, and a look-only sheet for a day already shared.
static func _soup(box: VBoxContainer, btn: Callable, st: Dictionary, cbs: Dictionary,
		trc: Callable, err: Callable, status: Label, btns: Dictionary) -> void:
	# `btns` is filled in place and returned by build(); every entry is a real Button the
	# panel added, at its final themed size.
	var state := String(st.get("state", "available"))
	var want := String(st.get("want", "kelp"))
	var stir := int(st.get("stir", 0))
	match state:
		"available":
			match String(st.get("phase", "choose")):
				"choose":
					status.text = trc.call("ritual.harbor_soup.ask") % [trc.call("ritual.harbor_soup.ing." + want)]
					var row := HBoxContainer.new()
					row.add_theme_constant_override("separation", 12)
					box.add_child(row)
					for ing in Rituals.SOUP_INGREDIENTS:
						var b: Button = btn.call(trc.call("ritual.harbor_soup.ing." + String(ing)))
						b.pressed.connect(func() -> void:
							if cbs.has("pick"):
								cbs.pick.call(String(ing)))
						row.add_child(b)
						btns["pick_" + String(ing)] = b
				"stir":
					status.text = trc.call("ritual.harbor_soup.stir") % [stir]
					var b1: Button = btn.call(trc.call("ritual.harbor_soup.stir.btn") % [stir])
					b1.pressed.connect(func() -> void:
						if cbs.has("stir"):
							cbs.stir.call())
					box.add_child(b1)
					btns["stir"] = b1
				"ladle":
					status.text = trc.call("ritual.harbor_soup.ladle")
					var b2: Button = btn.call(trc.call("ritual.harbor_soup.ladle.btn"))
					b2.pressed.connect(func() -> void:
						if cbs.has("ladle"):
							cbs.ladle.call())
					box.add_child(b2)
					btns["ladle"] = b2
			# The courtesy, not the gate: once the pot has been learned, one press runs
			# the whole day. The three-step path above stays reachable forever.
			if int(st.get("count", 0)) > 0:
				var sk: Button = btn.call(trc.call("ritual.harbor_soup.skip"))
				sk.pressed.connect(func() -> void:
					if cbs.has("skip"):
						cbs.skip.call())
				box.add_child(sk)
				btns["skip"] = sk
		"done_today":
			status.text = trc.call("ritual.harbor_soup.done")
		_:
			err.call("RITPANEL unknown soup state=%s" % state)