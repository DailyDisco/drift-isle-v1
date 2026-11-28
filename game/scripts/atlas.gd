class_name Atlas
extends RefCounted
## The map you draw by walking: a fog-of-war mask over the baked base map.
## Starts as opaque parchment; walking punches clear circles. Stored in the save as PNG base64.

const PARCHMENT := Color(0.90, 0.85, 0.72, 0.94)   # blank map: ground nobody has walked

static var img: Image
static var texture: ImageTexture
static var blank := 0          # the exact packed bytes of "nobody has walked here yet"
static var rev := 0            # fog revision: every reveal or stamp bumps it, so percentages
static var cache := {}         # can be polled by the atlas panel without rescanning pixels
## id -> {x, z, name, region}: the stamped finds the atlas can read on a tap. Kept out of the
## fog image on purpose: inspection is a lookup of what was already stamped, so it costs the
## panel nothing per frame and a save reload re-registers from the found list.
static var landmarks := {}


static func register_landmark(id: String, x: float, z: float, name: String, region: String) -> void:
	landmarks[id] = {x = x, z = z, name = name, region = region}


static func landmark_count() -> int:
	return landmarks.size()


static func ensure() -> void:
	if img != null:
		return
	img = Image.create(Island.MAP_SIZE, Island.MAP_SIZE, false, Image.FORMAT_RGBA8)
	img.fill(PARCHMENT)
	# Calibrated, not assumed: an RGBA8 image quantises and may colour-manage the fill, so the
	# byte pattern of a blank pixel is read back from the image itself rather than compared with
	# the constant. Guessing this wrong makes every unread pixel look explored, which would hand
	# over the summit gate - a percentage nobody earned.
	blank = img.get_pixel(0, 0).to_rgba32()
	texture = ImageTexture.create_from_image(img)


static func reveal_world(x: float, z: float, radius_m: float) -> void:
	ensure()
	var c := Island.world_to_map(x, z)
	var r := int(radius_m * Island.MAP_SIZE / Island.SIZE)
	# M10b: the world calls this every 0.15 s from a timer, so standing still re-runs it
	# over the same pixels. Only a real pixel change may bump rev / re-upload the texture,
	# or the corner-map arrow repaints ~7x a second while nobody moves (REDRAW map=).
	var changed := false
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy > r * r:
				continue
			var px := c.x + dx
			var py := c.y + dy
			if px < 0 or py < 0 or px >= Island.MAP_SIZE or py >= Island.MAP_SIZE:
				continue
			if img.get_pixel(px, py) != Color(0.0, 0.0, 0.0, 0.0):
				img.set_pixel(px, py, Color(0.0, 0.0, 0.0, 0.0))
				changed = true
	if not changed:
		return
	texture.update(img)
	rev += 1
	cache.clear()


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
	rev += 1
	cache.clear()


## How much of a region the player has actually seen, 0.0-1.0. Unrevealed ground is all one
## parchment colour, so "seen" means "not that colour": walking punches transparent holes and
## landmark stamps paint opaque marks, and both count. Pixels are only counted when region_at()
## says they belong to this region, so a sample cannot be claimed twice.
static func region_pct(region: String) -> float:
	if cache.has(region):
		return float(cache[region])
	var pct := _region_pct_scan(region)
	cache[region] = pct
	return pct


## Scan the fog mask for one region. The blank-map colour is compared as packed bytes, not with
## an approximate colour match: an RGBA8 image quantises 0.90 to 230/255, and an approximate
## compare calls the whole unread map "seen", which would hand the summit gate away for nothing.
static func _region_pct_scan(region: String) -> float:
	ensure()
	var unseen := blank
	var d: Dictionary = Island.region_disc(region)
	var rr := float(d.r)
	if rr <= 0.0:
		return 0.0
	var lo := Island.world_to_map(float(d.x) - rr, float(d.z) - rr)
	var hi := Island.world_to_map(float(d.x) + rr, float(d.z) + rr)
	var seen := 0
	var total := 0
	for py in range(maxi(lo.y, 0), mini(hi.y, Island.MAP_SIZE - 1) + 1):
		for px in range(maxi(lo.x, 0), mini(hi.x, Island.MAP_SIZE - 1) + 1):
			var w := Island.map_to_world((px + 0.5) / Island.MAP_SIZE, (py + 0.5) / Island.MAP_SIZE)
			if Vector2(w.x - float(d.x), w.y - float(d.z)).length() > rr:
				continue
			if Island.region_at(w.x, w.y) != region:
				continue
			total += 1
			if img.get_pixel(px, py).to_rgba32() != unseen:
				seen += 1
	if total == 0:
		return 0.0
	return float(seen) / float(total)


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
	rev += 1
	cache.clear()