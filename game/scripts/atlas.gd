class_name Atlas
extends RefCounted
## The map you draw by walking: a fog-of-war mask over the baked base map.
## Starts as opaque parchment; walking punches clear circles. Stored in the save as PNG base64.

static var img: Image
static var texture: ImageTexture


static func ensure() -> void:
	if img != null:
		return
	img = Image.create(Island.MAP_SIZE, Island.MAP_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.90, 0.85, 0.72, 0.94))
	texture = ImageTexture.create_from_image(img)


static func reveal_world(x: float, z: float, radius_m: float) -> void:
	ensure()
	var c := Island.world_to_map(x, z)
	var r := int(radius_m * Island.MAP_SIZE / Island.SIZE)
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > r * r:
				continue
			var px := c.x + dx
			var py := c.y + dy
			if px < 0 or py < 0 or px >= Island.MAP_SIZE or py >= Island.MAP_SIZE:
				continue
			img.set_pixel(px, py, Color(0.0, 0.0, 0.0, 0.0))
	texture.update(img)


static func stamp_landmark(x: float, z: float, col: Color) -> void:
	ensure()
	var c := Island.world_to_map(x, z)
	var r := 3
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > r * r:
				continue
			var px := c.x + dx
			var py := c.y + dy
			if px < 0 or py < 0 or px >= Island.MAP_SIZE or py >= Island.MAP_SIZE:
				continue
			img.set_pixel(px, py, col)
	texture.update(img)


static func to_base64() -> String:
	ensure()
	return Marshalls.raw_to_base64(img.save_png_to_buffer())


static func from_base64(b64: String) -> void:
	ensure()
	if b64.is_empty():
		return
	var loaded := Image.new()
	if loaded.load_png_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return
	img.blit_rect(loaded, Rect2i(0, 0, Island.MAP_SIZE, Island.MAP_SIZE), Vector2i.ZERO)
	texture.update(img)