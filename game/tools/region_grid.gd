extends SceneTree
## Dumps a sample grid of the new regions to a text file so a layout script can place content on
## ground that actually exists: height, slope, depth and whether dry land is near a wet cell.
## Run: godot --headless --path game --script tools/region_grid.gd -- /abs/out.txt

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out := String(args[0]) if args.size() > 0 else "user://grid.txt"
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f == null:
		push_error("cannot write %s" % out)
		quit(1)
		return
	var step := 2.0
	for disc in [["lake", Island.LAKE, Island.LAKE_R], ["peak", Island.PEAK, Island.PEAK_R],
			# A coarse pass over the rest of the island as well, so the six stamina flasks can be
			# spread over ground that is real instead of guessed at.
			["isle", Vector2.ZERO, 130.0], ["moor", Island.MOOR, Island.MOOR_R],
			["hollow", Island.HOLLOW, Island.HOLLOW_R]]:
		var c: Vector2 = disc[1]
		var r: float = float(disc[2])
		var z := c.y - r
		while z <= c.y + r:
			var x := c.x - r
			while x <= c.x + r:
				if Vector2(x - c.x, z - c.y).length() <= r:
					var h := Island.height(x, z)
					var dry := 0
					for k in range(16):
						var a := TAU * float(k) / 16.0
						for rr in [6.0, 12.0, 18.0]:
							if Island.height(x + cos(a) * rr, z + sin(a) * rr) > 0.4:
								dry = int(rr)
								break
						if dry > 0:
							break
					f.store_line("GRID %s %.1f %.1f h=%.2f s=%.2f d=%.2f dry=%d reg=%s" % [
						String(disc[0]), x, z, h, Island.slope(x, z), Island.depth(x, z),
						dry, Island.region_at(x, z)])
				x += step
			z += step
	f.close()
	print("GRID written to ", out)
	quit()
