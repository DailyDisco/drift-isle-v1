extends SceneTree
## Headless content validator: godot --headless --path game --script res://tools/validate_content.gd
## Fails on: duplicate ids, bad categories, content that can never stand on ground.

const Island := preload("res://scripts/island.gd")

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
	var n := Island.DISCOVERABLES.size()
	if n < 15:
		printerr("FAIL only %d discoverables; the loop needs 15+" % n)
		errors += 1
	## Residents are content too. A resident with two lines, no journal note, or no ground
	## underfoot is a stub, so it fails the build instead of shipping quietly. They also have
	## to stay in the harbor - that is the promise - measured against the dock entry in the
	## content itself rather than a coordinate hard-coded here.
	var dock := Vector2.INF
	for e in Island.DISCOVERABLES:
		if String(e.id) == "dock":
			dock = Vector2(float(e.x), float(e.z))
			break
	if is_inf(dock.x):
		printerr("FAIL no harbor dock discoverable; cannot place residents relative to it")
		errors += 1
	var rc := 0
	var rids := {}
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
		if lines.size() < 3:
			printerr("FAIL %s: only %d dialogue lines; a conversation needs at least 3" % [rid, lines.size()])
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
		if not is_inf(dock.x):
			var from_dock := Vector2(rp.x - dock.x, rp.z - dock.y).length()
			if from_dock > 70.0:
				printerr("FAIL %s stands %.0fm from the dock; harbor residents belong in the harbor" % [rid, from_dock])
				errors += 1
	if rc < 5:
		printerr("FAIL only %d residents; the harbor needs at least 5" % rc)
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