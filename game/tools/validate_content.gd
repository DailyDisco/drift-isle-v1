extends SceneTree
## Headless content validator: godot --headless --path game --script res://tools/validate_content.gd
## Fails on: duplicate ids, bad categories, content that can never stand on ground.

const Island := preload("res://scripts/island.gd")
const NEEDS := ["none", "swim", "lantern", "climb", "glide", "night", "survey"]
const GIFTS := ["snorkel", "lantern", "map_piece", "keepsake_only"]


static func _dry_land_near(x: float, z: float, reach: float) -> bool:
	## A swimming find has to be escapable: if there is no dry ground in any direction within reach,
	## the player is in the water forever with nowhere to read their discovery.
	for k in range(12):
		var a := TAU * float(k) / 12.0
		for rr in [6.0, 12.0, reach]:
			if Island.height(x + cos(a) * rr, z + sin(a) * rr) > 0.4:
				return true
	return false

## What a story step may ask for. Every form here has to be implemented in play, so the list stays
## short: having found one thing, having found N things in one region, having earned an ability,
## standing somewhere at night, and `at_start`. Anything else fails the build rather than shipping
## a step that can never complete.
static func _check_condition(rid: String, sid: String, cond: String, disc_ids: Dictionary, region_ids: PackedStringArray) -> void:
	var bad := ""
	if cond == "at_start":
		return
	if cond.begins_with("found_discovery:") or cond.begins_with("night_and_at:"):
		var target := cond.substr(cond.find(":") + 1)
		if not disc_ids.has(target):
			bad = "names a discovery that does not exist: %s" % target
	elif cond.begins_with("ability:"):
		var ab := cond.substr(len("ability:"))
		if not ["climb", "glide", "swim", "lantern"].has(ab):
			bad = "names an ability the player cannot have: %s" % ab
	elif cond.begins_with("found_count_in_region:"):
		var rest := cond.substr(len("found_count_in_region:"))
		var at := rest.find(">=")
		var reg := rest if at < 0 else rest.substr(0, at)
		var num := "" if at < 0 else rest.substr(at + 2)
		if not region_ids.has(reg):
			bad = "names a region that does not exist: %s" % reg
		elif at < 0 or int(num) < 1 or int(num) > Island.region_count(reg):
			bad = "asks for %s found in %s, which holds %s" % [num, reg, Island.region_count(reg)]
	else:
		bad = "unknown condition form: %s" % cond
	if bad != "":
		printerr("FAIL %s/%s condition '%s': %s" % [rid, sid, cond, bad])



# ------------------------------------------------------------------ M2 string guard
# Half 1: the catalog is well formed and every key the content holds exists in it.
# Half 2: no raw player prose remains in the player-facing sources. Every string literal
# must be a catalog key, a structural token (ids, paths, shaders, formats, dev flags and
# log lines) or an explicit allowlist entry. A pure "has a space" heuristic would miss
# one-word labels, so this is a complete enumeration: anything unclassified fails.
const CATALOG := "res://content/i18n/strings.csv"
var catalog_errors := 0
const GUARDED := [
	"res://scripts/island.gd", "res://scripts/ui_layer.gd", "res://scenes/world.gd",
	"res://scenes/title.gd",
]
const KEY_ROOTS := ["disc.", "res.", "region.", "ui.", "hint.", "journal.", "atlas.", "settings.",
	"title.", "pause.", "credits.", "confirm.", "ritual.",   # M7 adds the shell screens' roots; M11 the daily layer
	"warmth.", "letter."]   # M12b: the warmth pass and the letters it posts
const STRUCTURAL_EXACT := [
	"wireless controller", "Wireless Controller",
	"Sony Interactive Entertainment DualSense Wireless Controller",
	"Xbox 360 Wired Controller",
	"Left stick", "Drag the", "Survey Cairn", "KeepsakeShelf", "SAVED",
	"\\n", "\\t",
	"harbour lamp has no ground at %s; skipped", "resident %s has no ground; skipped",
	"keepsake with no shelf; skipped", "missing audio: ",
	"Master",   # M7: AudioServer's default bus name (set_bus_mute on pause), an engine token
	# M9: the four added bus names are engine tokens, same contract as "Master".
	"Music", "Ambience", "SFX", "UI",
	"ritual pot has no ground; the daily layer stays silent this run",
	# M12b: skip-and-skip warnings and node names (engine tokens, same contract as the
	# other push_warning strings), and the flag suffix that turns a delivered letter
	# into a read one (a key fragment, not prose).
	"warmth kind unknown; spot skipped", "act prompt with no spot; skipped",
	"HarbourGull", ".read",
	"_btn",   # M11: a method name handed to Callable, not a label
	"Button",   # M7: Godot class name for find_children filters, not player text
	"PASS", "FAIL",   # M12: schedule-harness verdict tokens, same contract as "SAVED"
	"CanvasItem",   # M7: same — class filter for the locale repaint sweep
	"Places", "Views", "Curios", "Creatures",
]
const STRUCTURAL_PREFIX := [
	"--", "AB ", "PERF ", "SAVE ", "WORLD READY", "FRESH ", "NPC ", "ATLAS ", "ATLASACT",
	"TRAVEL ", "TRAVELDEV ", "REGION ", "PROGRESS ", "GATE ", "UPOINT ", "TALKPOINT ",
	"TALK press", "TOUCHLOG ", "PADTEST ", "DEMO", "SHOT", "VRAM ", "MM ", "TREES ",
	"MOOR ", "LAKE ", "PEAK ", "HOLLOW ", "CLOCK ", "STARS ", "MARK ", "AIM ", "FACE ",
	"DEVAT ", "DEVDEEP ", "DEVFOUND ", "DEBUG ", "SURVEY ", "SCALING ", "TERRAIN ",
	"NPCS ", "STORIES ", "KEEPSAKE ", "ENDING ", "AURORA ", "FEELTEST ", "FT ", "TWOTALK ",
	"ATPOS ", "MOTION ", "SPOT ", "PROMPT ", "JOURNAL ", "VIGNETTE ", "ABILITIES ",
	"GLOW ", "FOUND ", "HARBOURLAMP ", "DEVARGS ", "VIEWPORT ", " | ", "HUDFIT ",
	# M10: pose evidence rig lines (POSE covers POSE armed and POSEFRAME).
	"POSE",
	"found_discovery:", "night_and_at:", "ability:", "found_count_in_region:",
	"REGIONS ", "%s@",
	# M7: title/pause/credits shell + haptics harness lines (no trailing space where the
	# prefix also heads a longer tag: PAUSE covers PAUSETEST, TITLE covers TITLETEST).
	"PAUSE", "VIBRATE", "NEW ", "TITLE", "TPOINT", "PPOINT", "CONFIRM", "CREDITS", "SETPOINT",
	# M8: accessibility harness lines.
	"CAPTION ", "RUNTOGGLE", "RUNNING ", "RUNWALK", "MARKERS ", "SPOTB", "SETTINGS ",
	# M10b: HUD harness lines (REDRAW counter, journal ATLAS row coordinate report).
	"REDRAW ", "ATLASPOINT ",
	# M9: audio harness lines (AUDMUS crossfade, AUDSELF scripted run, FOOT footfalls)
	# and the autoload node path, which is a scene-tree address, not text.
	"AUDMUS ", "AUDSELF ", "FOOT ", "/root/AudioDir",
	# M11: daily-layer harness lines. RIT covers "RIT near"; RITUAL covers the state,
	# open/pick/stir/skip/done/dawn lines; FAIL heads a gate-visible verdict print.
	"RITUAL ", "RITPROMPT ", "RITPANEL ", "RIT ", "RITTEST ", "DAYJUMP ",
	"JOURNALTODAY ", "RITPROP ", "FAIL ",
	# M12: schedule harness lines (SCHEDULE covers SCHEDULE and SCHEDULEDTEST).
	"SCHEDULE", "ATLASCENSUS",
	# M12b: warmth-pass harness lines. ACT covers ACTPROMPT; LETTER covers LETTERS and
	# the delivered/read/restore rows; SHELF covers SHELFPOINT; WARMTH covers WARMTHTEST.
	"ACT", "LETTER", "SHELF", "WARMTH", "GULL ",
	# M13: onboarding funnel lines. ONBOARD heads the three first_* rows; OBNOTE names
	# each diegetic beat as it fades up; OBDEMO carries the headless demo verdict.
	"ONBOARD ", "OBNOTE ", "OBDEMO ",
	# M14b: graphics harness lines. PATH reports the path-mask build; WAVENOISE the water
	# noise tile; CONTACT the batched contact layer; COVER the ground-cover counts.
	"PATH ", "WAVENOISE ", "CONTACT ", "COVER ",
	# M14c: the carried-save coordinate probe's verdict line, and the journal wrap-fit
	# line (plus the deferred method-name literal that schedules it).
	"FOOTPRINT ", "JOURNALFIT ", "_report_journal_fit",
]

static func _chars_in(s: String, allowed: String) -> bool:
	for c in s:
		if not allowed.contains(c):
			return false
	return true


func _catalog() -> Dictionary:
	var out := {}
	var f := FileAccess.open(CATALOG, FileAccess.READ)
	if f == null:
		printerr("FAIL string guard: cannot open %s" % CATALOG)
		return out
	var head := f.get_csv_line()
	if head.size() != 3 or String(head[0]) != "keys" or String(head[1]) != "en" or String(head[2]) != "es":
		printerr("FAIL string guard: catalog header is %s, want keys,en,es" % str(head))
		catalog_errors += 1
	f.close()
	f = FileAccess.open(CATALOG, FileAccess.READ)
	f.get_csv_line()
	var line := 1
	while not f.eof_reached():
		line += 1
		var row := f.get_csv_line()
		if row.size() == 1 and String(row[0]).is_empty():
			continue
		var key := String(row[0]) if row.size() > 0 else ""
		var val := String(row[1]) if row.size() > 1 else ""
		var esval := String(row[2]) if row.size() > 2 else ""
		if row.size() != 3 or key.is_empty():
			printerr("FAIL string guard: catalog line %d is malformed: %s" % [line, str(row)])
			catalog_errors += 1
			continue
		if out.has(key):
			printerr("FAIL string guard: duplicate catalog key %s at line %d" % [key, line])
			catalog_errors += 1
			continue
		if val.strip_edges().is_empty():
			printerr("FAIL string guard: blank en value for %s at line %d" % [key, line])
			catalog_errors += 1
			continue
		if esval.strip_edges().is_empty():
			printerr("FAIL string guard: blank es value for %s at line %d" % [key, line])
			catalog_errors += 1
			continue
		var known := false
		for root in KEY_ROOTS:
			if key.begins_with(root):
				known = true
		if not known or key.length() <= root_len(key) or not _chars_in(key, "abcdefghijklmnopqrstuvwxyz0123456789_."):
			printerr("FAIL string guard: key '%s' is outside the M2 key scheme" % key)
			catalog_errors += 1
			continue
		out[key] = val
	f.close()
	return out


static func root_len(key: String) -> int:
	## Longest matching scheme root, so `ui.x` needs a name after the dot.
	var best := 0
	for root in KEY_ROOTS:
		if key.begins_with(root):
			best = maxi(best, root.length())
	return best


static func text_of(catalog: Dictionary, key: String, where: String) -> String:
	if key.is_empty() or not catalog.has(key):
		printerr("FAIL %s: unknown string key '%s'" % [where, key])
		return ""
	return String(catalog[key])


static func _literals(path: String) -> Array:
	## All quoted literal spans in a .gd source, with # comments skipped and multiline
	## strings kept whole. Returns [line, text] pairs.
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		printerr("FAIL string guard: cannot read %s" % path)
		return []
	var src := f.get_as_text()
	f.close()
	var out := []
	var i := 0
	var line := 1
	var begin := 1
	var inside := false
	var buf := ""
	while i < src.length():
		var c := src[i]
		if inside:
			if c == "\\":
				buf += src.substr(i, 2)
				i += 2
				continue
			if c == '"':
				out.append([begin, buf])
				inside = false
			else:
				if c == "\n":
					line += 1
				buf += c
			i += 1
			continue
		if c == '"':
			inside = true
			begin = line
			buf = ""
			i += 1
		elif c == "#":
			while i < src.length() and src[i] != "\n":
				i += 1
		elif c == "\n":
			line += 1
			i += 1
		else:
			i += 1
	return out


static func _structural(s: String) -> bool:
	if s.is_empty():
		return true
	if STRUCTURAL_EXACT.has(s):
		return true
	for pfx in STRUCTURAL_PREFIX:
		if s.begins_with(pfx):
			return true
	if s.contains("shader_type") or s.begins_with("res://") or s.begins_with("user://"):
		return true
	# punctuation, format padding and glyphs carry no player-facing language.
	var has_letter := false
	for c in s:
		if ("a" <= c and c <= "z") or ("A" <= c and c <= "Z"):
			has_letter = true
	if not has_letter:
		return true
	# A key prefix used to build a key at runtime, e.g. "journal.cat." + cat.to_lower().
	if s.ends_with(".") and _chars_in(s.substr(0, s.length() - 1), "abcdefghijklmnopqrstuvwxyz0123456789_."):
		for root in KEY_ROOTS:
			if s.begins_with(root):
				return true
	# lowercase ids, action names, theme tokens, dev flags with values, condition tokens.
	if s.length() > 0 and "a" <= s[0] and s[0] <= "z" and _chars_in(s, "abcdefghijklmnopqrstuvwxyz0123456789_:./-"):
		return true
	# pure format/punctuation strings such as "%s  -  %d / %d" and "\\n".
	if s.contains("%") and _chars_in(s, "0123456789.%abcdefsdixX+ -=/|@[],:"):
		return true
	# one- or two-character button identifiers and glyphs ("A", "LB", "✕").
	if s.length() <= 2 and s.length() > 0 and "A" <= s[0] and s[0] <= "Z":
		if s.length() == 1 or ("A" <= s[1] and s[1] <= "Z") or ("0" <= s[1] and s[1] <= "9"):
			return true
	return false


static func _need(catalog: Dictionary, key: String, where: String) -> String:
	if key.is_empty() or not catalog.has(key):
		printerr("FAIL string guard: %s has unknown key '%s'" % [where, key])
		return ""
	if String(catalog[key]).strip_edges().is_empty():
		printerr("FAIL string guard: %s points at a blank en value (%s)" % [where, key])
		return ""
	return String(catalog[key])


static func _string_guard(catalog: Dictionary, shape_errors: int) -> int:
	var errors := shape_errors
	# Content data holds keys, not prose. Every one must resolve in the required locale.
	for e in Island.DISCOVERABLES:
		var id := String(e.id)
		for field in ["name", "text", "soft"]:
			if e.has(field):
				if _need(catalog, String(e[field]), "disc.%s.%s" % [id, field]).is_empty():
					errors += 1
	for r in Island.REGIONS:
		var rid := String(r.id)
		for field in ["name", "blurb"]:
			if _need(catalog, String(r[field]), "region.%s.%s" % [rid, field]).is_empty():
				errors += 1
	for r in Island.RESIDENTS:
		var rid := String(r.id)
		for field in ["name", "note", "role"]:
			if r.has(field) and _need(catalog, String(r[field]), "res.%s.%s" % [rid, field]).is_empty():
				errors += 1
		for i in (r.get("lines", []) as Array).size():
			if _need(catalog, String(r["lines"][i]), "%s/line.%d" % [rid, i + 1]).is_empty():
				errors += 1
		for st in r.get("steps", []):
			var sid := String(st.get("id", ""))
			for slot in ["ask", "reply"]:
				for line in (st.get(slot, []) as Array):
					if _need(catalog, String(line), "%s/%s/%s" % [rid, sid, slot]).is_empty():
						errors += 1
			if st.has("keepsake") and _need(catalog, String(st.keepsake), "%s/%s/keepsake" % [rid, sid]).is_empty():
				errors += 1
	# Every literal in the player-facing sources is a key, a structural token or allowlisted.
	for path in GUARDED:
		for lit in _literals(path):
			var s := String(lit[1])
			if s.contains("."):
				var root_found := false
				for root in KEY_ROOTS:
					if s.begins_with(root):
						root_found = true
				if root_found and not s.ends_with(".") and not catalog.has(s):
					printerr("FAIL string guard: %s:%d references unknown key '%s'" % [path, lit[0], s])
					errors += 1
					continue
			if not _structural(s):
				printerr("FAIL string guard: raw player text in %s:%d: '%s'" % [path, lit[0], s])
				errors += 1
	return errors

func _init() -> void:
	var catalog := _catalog()
	var seen := {}
	var errors := _string_guard(catalog, catalog_errors)
	var min_h := {"Places": 1.6, "Views": 1.6, "Curios": 1.6, "Creatures": 1.6}
	var per_region := {}
	for e in Island.DISCOVERABLES:
		var id := String(e.id)
		# Content belongs to a region that exists, and its anchor has to actually be inside it:
		# an entry that drifts into the next region would be counted in the wrong column.
		var reg := String(e.get("region", "isle"))
		var known := false
		for r in Island.REGIONS:
			if String(r.id) == reg:
				known = true
		if not known:
			printerr("FAIL %s names unknown region %s" % [id, reg])
			errors += 1
		per_region[reg] = int(per_region.get(reg, 0)) + 1
		if Island.region_at(float(e.x), float(e.z)) != reg:
			printerr("FAIL %s is labelled %s but its anchor lies in %s" % [
				id, reg, Island.region_at(float(e.x), float(e.z))])
			errors += 1

		# A find may require an ability or the dark. Two things are checked: the word is one the
		# game understands (an unknown word would quietly always pass in play, which is a gate that
		# is not a gate), and the ground agrees with it - a swimming find has to be over water deep
		# enough to need the snorkel, and a dry find must not be standing in it.
		var need := String(e.get("needs", "none"))
		if not NEEDS.has(need):
			printerr("FAIL %s needs '%s'; the game only knows %s" % [id, need, ", ".join(NEEDS)])
			errors += 1
		var dep := Island.depth(float(e.x), float(e.z))
		if need == "swim" and dep < 1.5:
			printerr("FAIL %s asks for swimming but its anchor is only %.1fm deep" % [id, dep])
			errors += 1
		if need == "swim" and not _dry_land_near(float(e.x), float(e.z), 20.0):
			printerr("FAIL %s is open water with no shore within 20m; nobody can get out" % id)
			errors += 1

		if seen.has(id):
			printerr("FAIL duplicate id: %s" % id)
			errors += 1
		seen[id] = true
		var cat := String(e.cat)
		if not min_h.has(cat):
			printerr("FAIL bad category %s on %s" % [cat, id])
			errors += 1
			continue
		var p := Island.snap_to_land(float(e.x), float(e.z), float(min_h[cat]), 24.0)
		if is_inf(p.x):
			printerr("FAIL no valid ground near %s (%.0f, %.0f)" % [id, e.x, e.z])
			errors += 1
			continue
		var drift := Vector2(p.x - float(e.x), p.z - float(e.z)).length()
		if drift > 34.0:
			printerr("FAIL %s snapped %.0fm from anchor; move the anchor" % [id, drift])
			errors += 1
		# A find that does not ask for swimming must end up dry where the game actually puts it,
		# which is the snapped point - content anchors are allowed to sit a little off the ground,
		# a bottle on a beach or a wreck on a sandbar, and the snap is what the player walks to.
		if need != "swim" and Island.depth(p.x, p.z) > 0.05:
			printerr("FAIL %s is a dry find but lands %.1fm under water where it snaps" % [
				id, Island.depth(p.x, p.z)])
			errors += 1
	var n := Island.DISCOVERABLES.size()
	if n < 15:
		printerr("FAIL only %d discoverables; the loop needs 15+" % n)
		errors += 1
	## Residents are content too. A resident with two lines, no journal note, or no ground underfoot
	## is a stub, so it fails the build instead of shipping quietly. The harbor still has to have its
	## dock - the story starts by walking off a boat - and that is measured against the dock entry in
	## the content itself rather than a coordinate hard-coded here.
	var dock := Vector2.INF
	for e in Island.DISCOVERABLES:
		if String(e.id) == "dock":
			dock = Vector2(float(e.x), float(e.z))
			break
	if is_inf(dock.x):
		printerr("FAIL no harbor dock discoverable; the arrival point of the island is gone")
		errors += 1
	elif Island.region_at(dock.x, dock.y) != "isle":
		printerr("FAIL the dock sits in %s; the harbor is where the boats come in" % Island.region_at(dock.x, dock.y))
		errors += 1
	var rc := 0
	var rids := {}
	var res_regions := {}
	var region_ids := PackedStringArray()
	for rg in Island.REGIONS:
		region_ids.append(String(rg.id))
	var disc_ids := {}
	for de in Island.DISCOVERABLES:
		disc_ids[String(de.id)] = true
	for r in Island.RESIDENTS:
		rc += 1
		var rid := String(r.id)
		if rid == "" or rids.has(rid):
			printerr("FAIL resident #%d: id '%s' empty or duplicated" % [rc, rid])
			errors += 1
		rids[rid] = true
		if text_of(catalog, String(r.name), "%s/name" % rid).strip_edges() == "":
			printerr("FAIL %s: has no name" % rid)
			errors += 1
		if text_of(catalog, String(r.note), "%s/note" % rid).strip_edges() == "":
			printerr("FAIL %s: has no journal note" % rid)
			errors += 1
		var lines: Array = r.get("lines", [])
		# The greeting itself has to be a conversation and not a signpost; for the five harbour
		# regulars that bar is three lines, and for a resident with a story the story is what has to
		# clear the higher bar checked below, so a two-line hello is enough to walk them into it.
		if lines.size() < 2:
			printerr("FAIL %s: only %d greeting lines" % [rid, lines.size()])
			errors += 1
		elif lines.size() < 3 and r.get("steps", []).size() == 0:
			printerr("FAIL %s: %d lines and no story; a resident without a story needs 3 lines" % [rid, lines.size()])
			errors += 1
		for k in lines.size():
			var t := text_of(catalog, String(lines[k]), "%s/line.%d" % [rid, k + 1])
			if t.strip_edges() == "":
				printerr("FAIL %s: line %d is empty" % [rid, k + 1])
				errors += 1
			elif t.length() > 240:
				printerr("FAIL %s: line %d is %d chars and will overflow the dialogue panel" % [rid, k + 1, t.length()])
				errors += 1
		for key in ["shirt", "hat"]:
			if typeof(r.get(key)) != TYPE_ARRAY or (r[key] as Array).size() != 3:
				printerr("FAIL %s: '%s' must be an [r, g, b] array" % [rid, key])
				errors += 1
		var rp := Island.snap_to_land(float(r.x), float(r.z), 1.4, 22.0)
		if is_inf(rp.x):
			printerr("FAIL %s: no standable ground near (%.0f, %.0f)" % [rid, float(r.x), float(r.z)])
			errors += 1
			continue
		var rdrift := Vector2(rp.x - float(r.x), rp.z - float(r.z)).length()
		if rdrift > 34.0:
			printerr("FAIL %s snapped %.0fm from anchor; move the anchor" % [rid, rdrift])
			errors += 1
		# Residents belong where their own entry says they belong, and the ground has to agree.
		# This replaces the old "within 70 m of the dock" rule, written when the harbour was the
		# only place anybody lived: it is stricter, not looser, because it checks region membership
		# and, below, the story each resident actually carries.
		var rreg := String(r.get("region", "isle"))
		if Island.region_at(rp.x, rp.z) != rreg:
			printerr("FAIL %s claims %s but stands in %s" % [
				rid, rreg, Island.region_at(rp.x, rp.z)])
			errors += 1
		res_regions[rreg] = int(res_regions.get(rreg, 0)) + 1

		## M12: a resident's day is content too. Every schedule slot has to be ground
		## the resident can actually stand on, inside their own region (the same bars as
		## the home anchor), and the dusk/night dialogue sets have to resolve to text:
		## a bucket line that renders as its own key is worse than no bucket line.
		var sched: Dictionary = r.get("sched", {})
		if sched.size() < 2:
			printerr("FAIL %s: %d schedule slots; a day needs at least 2 posts" % [rid, sched.size()])
			errors += 1
		for slot in sched.keys():
			var sp2: Array = sched[slot]
			var spt := Island.snap_to_land(float(sp2[0]), float(sp2[1]), 1.4, 22.0)
			if is_inf(spt.x):
				printerr("FAIL %s: schedule slot %s has no standable ground near (%.0f, %.0f)" % [
					rid, slot, float(sp2[0]), float(sp2[1])])
				errors += 1
				continue
			var sdrift := Vector2(spt.x - float(sp2[0]), spt.z - float(sp2[1])).length()
			if sdrift > 34.0:
				printerr("FAIL %s: schedule slot %s snapped %.0fm from anchor" % [rid, slot, sdrift])
				errors += 1
			if Island.region_at(spt.x, spt.z) != rreg:
				printerr("FAIL %s: schedule slot %s stands in %s, not %s" % [
					rid, slot, Island.region_at(spt.x, spt.z), rreg])
				errors += 1
		var buckets: Dictionary = r.get("bucket", {})
		for bslot in ["dusk", "night"]:
			var bl: Array = buckets.get(bslot, [])
			if bl.size() < 2:
				printerr("FAIL %s: %d lines for the %s bucket; a bucket set is 2 rotating lines" % [
					rid, bl.size(), bslot])
				errors += 1
			for bi in bl.size():
				var bt := text_of(catalog, String(bl[bi]), "%s/%s.%d" % [rid, bslot, bi + 1])
				if bt.strip_edges() == "":
					printerr("FAIL %s: %s line %d is empty" % [rid, bslot, bi + 1])
					errors += 1

		## Four lines of greeting is not a quest. Every resident carries a two-to-four step story
		## whose conditions the game can actually test, opening at at_start and ending in a
		## keepsake for the hut shelf and, usually, a gift.
		var steps: Array = r.get("steps", [])
		if steps.size() == 0:
			printerr("FAIL %s: no story steps; every resident needs 2 to 4" % rid)
			errors += 1
		else:
			if steps.size() < 2 or steps.size() > 4:
				printerr("FAIL %s: %d steps; a story is 2 to 4 steps" % [rid, steps.size()])
				errors += 1
			var sids := {}
			for si in steps.size():
				var st: Dictionary = steps[si]
				var sid := String(st.get("id", ""))
				if sid == "" or sids.has(sid):
					printerr("FAIL %s: step %d id '%s' empty or duplicated" % [rid, si + 1, sid])
					errors += 1
				sids[sid] = true
				if si == 0 and String(st.get("condition", "")) != "at_start":
					printerr("FAIL %s/%s: the first step must be at_start, got '%s'" % [
						rid, sid, String(st.get("condition", ""))])
					errors += 1
				_check_condition(rid, sid, String(st.get("condition", "")), disc_ids, region_ids)
				for slot in ["ask", "reply"]:
					var arr: Array = st.get(slot, [])
					var least := 2 if slot == "ask" else 1
					if arr.size() < least:
						printerr("FAIL %s/%s: '%s' has %d lines, needs %d" % [
							rid, sid, slot, arr.size(), least])
						errors += 1
					for li in arr.size():
						var txt := text_of(catalog, String(arr[li]), "%s/%s/%s.%d" % [rid, sid, slot, li + 1])
						if txt.strip_edges() == "":
							printerr("FAIL %s/%s: %s line %d is empty" % [rid, sid, slot, li + 1])
							errors += 1
						elif txt.length() > 240:
							printerr("FAIL %s/%s: %s line %d is %d chars, too long for the panel" % [
								rid, sid, slot, li + 1, txt.length()])
							errors += 1
				var last := si == steps.size() - 1
				var gift := String(st.get("gift", ""))
				var keeps := String(st.get("keepsake", ""))
				if last:
					if keeps.strip_edges() == "":
						printerr("FAIL %s/%s: the last step leaves no keepsake for the hut shelf" % [rid, sid])
						errors += 1
					if gift != "" and not GIFTS.has(gift):
						printerr("FAIL %s/%s: gift '%s' is not one of %s" % [rid, sid, gift, ", ".join(GIFTS)])
						errors += 1
				elif gift != "" or keeps != "":
					printerr("FAIL %s/%s: a reward mid-story; gift and keepsake come at the end" % [rid, sid])
					errors += 1
	if rc < 14:
		printerr("FAIL only %d residents; the island needs 14 across five regions" % rc)
		errors += 1
	if int(res_regions.get("isle", 0)) < 5:
		printerr("FAIL only %d residents in the harbour, which has been the island's town since" % int(res_regions.get("isle", 0)))
		errors += 1
	for must in ["lake", "peak", "moor", "hollow"]:
		if int(res_regions.get(must, 0)) < 1:
			printerr("FAIL nobody lives in %s; a region with places and no people is a postcard" % must)
			errors += 1
	# M12: the daily layer. Five rituals, one per region, each anchored on a real
	# discoverable IN that region, each saying every sentence its panel and journal
	# will ask for, and at least one of them reachable without any gear - the layer
	# has to be able to happen on day one with nothing but walking boots.
	var rit_seen := {}
	var ungated := 0
	for def in Rituals.all_rituals():
		var rid2 := String(def.id)
		if rit_seen.has(rid2):
			printerr("FAIL ritual %s duplicated" % rid2)
			errors += 1
		rit_seen[rid2] = true
		var anch := String(def.anchor)
		if not disc_ids.has(anch):
			printerr("FAIL ritual %s anchors on '%s', which is no discoverable" % [rid2, anch])
			errors += 1
			continue
		var areg := ""
		var ungated_here := true
		for de in Island.DISCOVERABLES:
			if String(de.id) == anch:
				areg = String(de.get("region", "isle"))
				ungated_here = !de.has("needs")
				break
		if areg != String(def.region):
			printerr("FAIL ritual %s is %s but its anchor %s is in %s" % [
				rid2, String(def.region), anch, areg])
			errors += 1
		if String(def.kind) not in ["soup", "peat", "once", "log"]:
			printerr("FAIL ritual %s kind '%s' is unknown to the panel" % [rid2, String(def.kind)])
			errors += 1
		if ungated_here:
			ungated += 1
		var slot_keys := {"title": Rituals.title_key(rid2), "note": Rituals.note_key(rid2),
			"count": Rituals.count_key(rid2), "ask": Rituals.ask_key(rid2),
			"done": Rituals.done_key(rid2)}
		# btn and toast belong to the generic press panel; the soup pot's M11 panel
		# names its own step buttons and keeps its old toast key.
		if String(def.kind) != "soup":
			slot_keys["btn"] = Rituals.btn_key(rid2)
			slot_keys["toast"] = Rituals.toast_key(rid2)
		for slot2 in slot_keys:
			if text_of(catalog, String(slot_keys[slot2]), "ritual/%s.%s" % [rid2, slot2]).strip_edges() == "":
				printerr("FAIL ritual %s has no %s text" % [rid2, slot2])
				errors += 1
		for ln in 3:
			if text_of(catalog, "ritual.%s.line.%d" % [rid2, ln + 1],
					"ritual/%s.line.%d" % [rid2, ln + 1]).strip_edges() == "":
				printerr("FAIL ritual %s has no line %d" % [rid2, ln + 1])
				errors += 1
		var spk := Rituals.speaker_key(rid2)
		if spk == "" or text_of(catalog, spk, "ritual/%s.speaker" % rid2).strip_edges() == "":
			printerr("FAIL ritual %s has no speaker the island can name" % rid2)
			errors += 1
	if Rituals.all_ids().size() < 5:
		printerr("FAIL %d rituals; five regions want five" % Rituals.all_ids().size())
		errors += 1
	if ungated < 1:
		printerr("FAIL every ritual stands behind a gated ability; the daily layer must be livable on foot")
		errors += 1
	## M12b: the warmth pass. Three micro-interactions per region, each standing on real
	## ground inside its own region next to a discoverable that exists, naming a verb the
	## HUD can print and a line that resolves; every keepsake carries a provenance line;
	## every letter belongs to a resident whose story ENDS on the named step.
	var warm_per := {}
	var wids := {}
	for w in Island.WARMTH:
		var wid := String(w.id)
		if wid == "" or wids.has(wid):
			printerr("FAIL warmth id '%s' empty or duplicated" % wid)
			errors += 1
		wids[wid] = true
		var wreg := String(w.region)
		if not region_ids.has(wreg):
			printerr("FAIL warmth %s names region %s, which does not exist" % [wid, wreg])
			errors += 1
		warm_per[wreg] = int(warm_per.get(wreg, 0)) + 1
		var wkind := String(w.kind)
		if not Island.WARMTH_KINDS.has(wkind):
			printerr("FAIL warmth %s kind '%s' is not one of %s" % [wid, wkind, ", ".join(Island.WARMTH_KINDS)])
			errors += 1
		elif text_of(catalog, "ui.hud." + wkind, "warmth/%s/verb" % wid).strip_edges() == "":
			printerr("FAIL warmth %s verb '%s' has no HUD label" % [wid, wkind])
		if not disc_ids.has(String(w.anchor)):
			printerr("FAIL warmth %s anchors on '%s', which is no discoverable" % [wid, String(w.anchor)])
			continue
		if text_of(catalog, String(w.line), "warmth/%s/line" % wid).strip_edges() == "":
			printerr("FAIL warmth %s has no line" % wid)
		var de := Island.entry_by_id(String(w.anchor))
		if String(de.get("region", "isle")) != wreg:
			printerr("FAIL warmth %s is %s but its anchor %s stands in %s" % [
				wid, wreg, String(w.anchor), String(de.get("region", "isle"))])
		var wp := Island.snap_to_land(float(de.x) + float(w.get("dx", 2.2)),
				float(de.z) + float(w.get("dz", 1.6)), 1.4, 22.0)
		if is_inf(wp.x):
			printerr("FAIL warmth %s has no standable ground by its anchor" % wid)
		elif Island.region_at(wp.x, wp.z) != wreg:
			printerr("FAIL warmth %s would stand in %s, not %s" % [wid, Island.region_at(wp.x, wp.z), wreg])
	for rid3 in region_ids:
		if int(warm_per.get(rid3, 0)) != 3:
			printerr("FAIL region %s has %d micro-interactions; the warmth pass is three per region" % [
				rid3, int(warm_per.get(rid3, 0))])
	if Island.WARMTH.size() != 15:
		printerr("FAIL %d micro-interactions; the warmth pass is 15" % Island.WARMTH.size())
		errors += 1
	var lres := {}
	for l in Island.LETTERS:
		var lid := String(l.res)
		if lres.has(lid):
			printerr("FAIL letter for %s duplicated" % lid)
			errors += 1
		lres[lid] = true
		if not rids.has(lid):
			printerr("FAIL letter names resident %s, who does not live here" % lid)
			continue
		var lfound := false
		for r in Island.RESIDENTS:
			if String(r.id) != lid:
				continue
			var steps: Array = r.get("steps", [])
			if steps.is_empty() or String((steps.back() as Dictionary).get("id", "")) != String(l.step):
				printerr("FAIL letter %s names step '%s'; a letter follows the LAST step of the story" % [
					lid, String(l.step)])
				errors += 1
			lfound = true
		if not lfound:
			printerr("FAIL letter %s resolved to no resident" % lid)
		if text_of(catalog, String(l.header), "letter/%s/header" % lid).strip_edges() == "":
			printerr("FAIL letter %s has no header" % lid)
		if text_of(catalog, String(l.text), "letter/%s/text" % lid).strip_edges() == "":
			printerr("FAIL letter %s has no text" % lid)
		elif text_of(catalog, String(l.text), "letter/%s/text" % lid).length() > 420:
			printerr("FAIL letter %s text is %d chars, too long for the panel" % [
				lid, text_of(catalog, String(l.text), "letter/%s/text" % lid).length()])
	if Island.LETTERS.size() != 10:
		printerr("FAIL %d letters; the ten original residents each write one" % Island.LETTERS.size())
		errors += 1
	# A region has to carry its own weight: five discoveries on a patch of land is a texture,
	# not somewhere to go looking. This is what stops "second region" meaning one more hill.
	var parts := PackedStringArray()
	for r in Island.REGIONS:
		var rid := String(r.id)
		var have := int(per_region.get(rid, 0))
		if have < 20:
			printerr("FAIL region %s has only %d discoveries; a region needs 20" % [rid, have])
			errors += 1
		parts.append("%s %d" % [rid, have])
	print("validate_content: %d entries (%s), %d residents, %d errors" % [
		n, ", ".join(parts), rc, errors])
	quit(1 if errors > 0 else 0)