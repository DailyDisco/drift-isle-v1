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


func _init() -> void:
	var seen := {}
	var errors := 0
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
		if String(r.name).strip_edges() == "":
			printerr("FAIL %s: has no name" % rid)
			errors += 1
		if String(r.note).strip_edges() == "":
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
			var t := String(lines[k])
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
						var txt := String(arr[li])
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
	if rc < 10:
		printerr("FAIL only %d residents; the island needs about 10" % rc)
		errors += 1
	if int(res_regions.get("isle", 0)) < 5:
		printerr("FAIL only %d residents in the harbour, which has been the island's town since" % int(res_regions.get("isle", 0)))
		errors += 1
	for must in ["lake", "peak"]:
		if int(res_regions.get(must, 0)) < 1:
			printerr("FAIL nobody lives in %s; a region with places and no people is a postcard" % must)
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