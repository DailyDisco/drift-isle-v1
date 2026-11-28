extends SceneTree
func _init() -> void:
	var pts := {
		"maren dusk": [112.0, 94.0], "maren night": [108.0, 88.0],
		"osric dusk": [126.0, 96.0], "osric night": [120.0, 104.0],
		"pell dusk": [98.0, 99.0], "pell night": [94.0, 93.0],
		"bram dusk": [86.0, 81.0], "bram night": [82.0, 75.0],
		"nettle dusk": [118.0, 71.0], "nettle night": [114.0, 77.0],
		"tamsin dusk": [10.0, 78.0], "tamsin night": [2.0, 102.0],
		"bryn dusk": [-58.0, -72.0], "bryn night": [-66.0, -63.0],
		"elspeth dusk": [86.0, 71.0], "elspeth night": [82.0, 77.0],
		"moira dusk": [-24.0, 110.0], "moira night": [-16.0, 102.0],
		"ned dusk": [-66.0, -72.0], "ned night": [-58.0, -65.0],
	}
	for k in pts:
		var x: float = pts[k][0]
		var z: float = pts[k][1]
		var p := Island.snap_to_land(x, z, 1.4, 22.0)
		if is_inf(p.x):
			print("MISS %s (%.0f,%.0f) no ground" % [k, x, z])
			continue
		var drift := Vector2(p.x - x, p.z - z).length()
		print("HIT  %s -> (%.1f,%.1f,%.1f) region=%s drift=%.1f" % [
			k, p.x, p.y, p.z, Island.region_at(p.x, p.z), drift])
	quit()
