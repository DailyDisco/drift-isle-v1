extends SceneTree
## Headless content validator: godot --headless --path game --script res://tools/validate_content.gd
## Fails on: duplicate ids, bad categories, content that can never stand on ground.

const Island := preload("res://scripts/island.gd")

func _init() -> void:
	var seen := {}
	var errors := 0
	var min_h := {"Places": 1.6, "Views": 1.6, "Curios": 1.6, "Creatures": 1.6}
	for e in Island.DISCOVERABLES:
		var id := String(e.id)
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
	print("validate_content: %d entries, %d errors" % [n, errors])
	quit(1 if errors > 0 else 0)