extends SceneTree
const Island := preload("res://scripts/island.gd")
func _init() -> void:
	for p in [Vector2(0,0), Vector2(88,72), Vector2(-90,-95), Vector2(150,150), Vector2(120,96), Vector2(60,-70)]:
		print("h(%.0f,%.0f)=%.2f slope=%.2f" % [p.x, p.y, Island.height(p.x, p.y), Island.slope(p.x, p.y)])
	print("snap hut: ", Island.snap_to_land(88, 80, 1.6, 24.0))
	quit(0)
