extends SceneTree
## Reads the same height field and fog mask the game uses, and answers two questions a guess is
## not good enough for: where is the ground actually deep, and does the survey percentage start
## at zero? Run: godot --headless --path game --script tools/depth_probe.gd

func _init() -> void:
	Atlas.ensure()
	print("PROBE blank=%08x px00=%08x pct_isle=%.3f pct_moor=%.3f" % [
		Atlas.blank, Atlas.img.get_pixel(0, 0).to_rgba32(),
		Atlas.region_pct("isle"), Atlas.region_pct("moor")])
	Atlas.reveal_world(0.0, 0.0, 30.0)
	print("PROBE after_reveal pct_isle=%.3f pct_moor=%.3f" % [
		Atlas.region_pct("isle"), Atlas.region_pct("moor")])
	var step := 4.0
	var wet := 0
	var deep := 0
	var n := 0
	var spots: Array = []
	var z := -Island.HALF
	while z < Island.HALF:
		var x := -Island.HALF
		while x < Island.HALF:
			n += 1
			var h := Island.height(x, z)
			if h < -0.2:
				wet += 1
			if h < -0.85:
				deep += 1
				spots.append([h, x, z])
			x += step
		z += step
	print("PROBE grid=%d wet=%d deep=%d" % [n, wet, deep])
	for d in [40.0, 80.0, 120.0, 160.0]:
		var line := PackedStringArray()
		for k in range(8):
			var ang := TAU * float(k) / 8.0
			line.append("%d=%.1f" % [int(rad_to_deg(ang)), Island.height(cos(ang) * d, sin(ang) * d)])
		print("PROBE ring r=%.0f %s" % [d, " ".join(line)])
	for r in Island.REGIONS:
		print("PROBE region %s at=%.0f,%.0f r=%.0f h=%.1f" % [
			String(r.id), float(r.x), float(r.z), float(r.get("r", 40.0)),
			Island.height(float(r.x), float(r.z))])
	quit()
