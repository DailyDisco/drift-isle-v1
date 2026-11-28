class_name Island
extends RefCounted
## Deterministic island: the height function, layout constants, and all named content.
## Everything is a pure function of the seed, so saves only need positions + found ids.

const HALF := 170.0            # island spans -HALF..HALF on X and Z
const SIZE := 340.0
const MAP_SIZE := 384          # base map + fog mask pixel size
const DAY_SECONDS := 480.0     # one in-game day
# The second region. A heather table north-east of the harbour, raised on its own rim with one
# gap in it (the pass), so it reads as another country rather than more of the same field.
const MOOR := Vector2(95.0, -85.0)      # centre, in world X/Z
const MOOR_R := 62.0                    # how far the region reaches
const RIM_R := 60.0                     # the ridge that rings it
const RIM_W := 13.0                     # how thick that ridge is
const PASS_ANGLE := 2.415               # radians: the one gap, facing the harbour side
const LOCH := Vector2(78.0, -62.0)      # Lochan Grey
const LOCH_R := 16.0
## Wren Hollow: a third region, a low freshwater bowl on the south-west flank.
const HOLLOW := Vector2(-62.0, 66.0)
const HOLLOW_R := 32.0   # membership: the hollow's own ground, and nothing else's
const HOLLOW_FLOOR_R := 42.0  # the flattened floor reaches past the boundary so the ring of places stands on it
const HOLLOW_POND := Vector2(-62.0, 66.0)
const HOLLOW_POND_R := 11.0
## Lantern Lake: the fourth region, a broad freshwater lake and marsh on the south side between
## Wren Hollow and the harbour. Its whole purpose is the water: past waist depth you need the
## snorkel, and the marsh is where the island comes to drink and to hide things.
const LAKE := Vector2(-2.0, 96.0)
const LAKE_R := 34.0            # membership: the lake country and nothing else's
const LAKE_FLOOR_R := 27.0      # the flattened marsh floor that the ring of places stands on
const LAKE_WATER_R := 19.0      # open water, dug deep enough that swimming is the only way across
const LAKE_CHAN := Vector2(12.0, 110.0)   # the reed channel that leads in from the land side
## Old Peak: the fifth region and the finale. There was already a hill here; this is the mountain
## that grew out of it, with a cave in its south-east flank and the old observatory on the top.
const PEAK := Vector2(-90.0, -95.0)
const PEAK_R := 46.0
const PEAK_TOP := 46.0          # the walkable plateau at the tip
const PEAK_CONE_R := 62.0       # how far the mountain's foot reaches
const PEAK_CAVE := Vector2(-66.0, -74.0)  # the grotto, on the flank that faces the island
const PEAK_CAVE_R := 14.0      # the grotto room: big enough to stand, walk, and lose the light in
const SEED := 20261118

static var _noise: FastNoiseLite
static var _noise2: FastNoiseLite


static func _n1() -> FastNoiseLite:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.seed = SEED
		_noise.frequency = 0.011
		_noise.fractal_octaves = 3
	return _noise


static func _n2() -> FastNoiseLite:
	if _noise2 == null:
		_noise2 = FastNoiseLite.new()
		_noise2.seed = SEED + 7
		_noise2.frequency = 0.032
		_noise2.fractal_octaves = 2
	return _noise2


## World-space terrain height (meters, water level = 0).
static func height(x: float, z: float) -> float:
	var d := Vector2(x, z).length() / HALF
	var shore := 1.0 - smoothstep(0.60, 1.0, d)
	var hills := _n1().get_noise_2d(x, z) * 13.0
	var bumps := _n2().get_noise_2d(x, z) * 2.4
	var h := -5.0 + shore * (10.5 + hills + bumps)
	# The peak, to the northwest.
	h += 21.0 * clampf(1.0 - Vector2(x + 90.0, z + 95.0).length() / 52.0, 0.0, 1.0)
	# Harbor flats, to the southeast.
	var hd := Vector2(x - 95.0, z - 88.0).length()
	h = lerpf(h, 2.4, 1.0 - smoothstep(16.0, 46.0, hd))
	# Greydown Moor: a table of its own to the northeast, gentler and higher than the middle of
	# the island, ringed by its own ridge with a single pass through it.
	var md := Vector2(x - MOOR.x, z - MOOR.y).length()
	h = lerpf(h, 6.5 + hills * 0.30 + bumps,
		1.0 - smoothstep(38.0, RIM_R - 2.0, md))
	# The rim: a ring wall of high ground that closes on every side except the pass.
	var rim := 9.5 * clampf(1.0 - absf(md - RIM_R) / RIM_W, 0.0, 1.0)
	var ang := absf(wrapf(atan2(z - MOOR.y, x - MOOR.x) - PASS_ANGLE, -PI, PI))
	h += rim * smoothstep(0.30, 0.66, ang)
	# Lochan Grey, scooped out of the moor's south side so deep that its floor is under water.
	h -= 9.0 * clampf(1.0 - Vector2(x - LOCH.x, z - LOCH.y).length() / LOCH_R, 0.0, 1.0)
	# Wren Hollow: the land dips to a low, gentle floor, and the pond is scooped out of the
	# middle of it deep enough that the water finds it. Nothing here is a wall: you walk down
	# into the hollow from any side, which is the opposite of the moor.
	var wd := Vector2(x - HOLLOW.x, z - HOLLOW.y).length()
	h = lerpf(h, 2.6 + hills * 0.22 + bumps * 0.7,
		1.0 - smoothstep(20.0, HOLLOW_FLOOR_R - 2.0, wd))
	h -= 6.0 * clampf(1.0 - Vector2(x - HOLLOW_POND.x, z - HOLLOW_POND.y).length()
		/ HOLLOW_POND_R, 0.0, 1.0)
	# Lantern Lake: the land eases into a marsh floor and the lake is scooped out of the middle of
	# it, deep enough to swim rather than paddle. There is no wall anywhere: you walk in from any
	# side and the ground simply gives out, which is the opposite of the moor.
	var ld := Vector2(x - LAKE.x, z - LAKE.y).length()
	h = lerpf(h, 2.4 + hills * 0.16 + bumps * 0.5,
		1.0 - smoothstep(14.0, LAKE_FLOOR_R - 2.0, ld))
	# The exponent flattens the bowl: a linear dig leaves a thimble of deep water in the middle of
	# a wide puddle, and the lake needs real swimming room, not a puddle to paddle across.
	h -= 8.0 * pow(clampf(1.0 - ld / LAKE_WATER_R, 0.0, 1.0), 0.75)
	# The reed channel out to the land side: the route the marsh people use, and deep enough that
	# following it is the snorkel's first real job.
	var cd := _dist_seg(Vector2(x, z), LAKE, LAKE_CHAN)
	# Deep enough over its whole width that following it means swimming it, which was the point.
	h -= 4.6 * pow(clampf(1.0 - cd / 5.0, 0.0, 1.0), 0.7)
	# Old Peak. The exponent keeps the foot gentle and the upper cone steep, so the last hundred
	# metres are the most demanding ground on the island: the kind way up is through the cave.
	var pd := Vector2(x - PEAK.x, z - PEAK.y).length()
	h += (PEAK_TOP - 21.0) * pow(clampf(1.0 - pd / PEAK_CONE_R, 0.0, 1.0), 1.55)
	if pd < 11.0:
		h = maxf(h, PEAK_TOP - 2.5)   # a roof you can stand on, for the observatory
	# The grotto, scooped into the flank. The rock above it stays where it is, so it reads as a
	# cave you walk into downhill rather than a hole you fall through.
	h -= 7.5 * clampf(1.0 - Vector2(x - PEAK_CAVE.x, z - PEAK_CAVE.y).length()
		/ PEAK_CAVE_R, 0.0, 1.0)
	return h


## Distance from a point to a segment, for carved channels and paths in the height field.
static func _dist_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return (p - (a + ab * t)).length()


static func slope(x: float, z: float) -> float:
	var e := 2.0
	var gx := height(x + e, z) - height(x - e, z)
	var gz := height(x, z + e) - height(x, z - e)
	return Vector2(gx, gz).length() / (2.0 * e)


## Metres outside the nearest water body the trees care about: the tarn, the open
## lake, and the reed channel that runs from it to the loch. 0 = standing in water.
static func wat_dist(x: float, z: float) -> float:
	var dz2 := (x - HOLLOW_POND.x) * (x - HOLLOW_POND.x) + (z - HOLLOW_POND.y) * (z - HOLLOW_POND.y)
	var dl2 := (x - LAKE.x) * (x - LAKE.x) + (z - LAKE.y) * (z - LAKE.y)
	var dc := maxf(0.0, _dist_seg(Vector2(x, z), LAKE, LAKE_CHAN) - 6.0)
	var d := minf(minf(dz2 - HOLLOW_POND_R * HOLLOW_POND_R, dl2 - LAKE_WATER_R * LAKE_WATER_R), dc * dc)
	return sqrt(d) if d > 0.0 else 0.0


## Nearest ground point in the given height band, golden-angle spiral from the anchor.
static func snap_to_land(x: float, z: float, min_h: float, max_h: float) -> Vector3:
	for i in range(220):
		var rr := float(i) * 0.40
		var a := float(i) * 2.399963
		var sx := x + rr * cos(a)
		var sz := z + rr * sin(a)
		if Vector2(sx, sz).length() > HALF - 6.0:
			continue
		var h := height(sx, sz)
		if h >= min_h and h <= max_h and slope(sx, sz) < 0.85:
			return Vector3(sx, h, sz)
	return Vector3(INF, 0.0, 0.0)


## Cliff faces worth climbing: steep, and above the tideline. Cozy rule: the island
## never blocks you for long, it just asks for the right gear.
static func climbable(p: Vector3) -> bool:
	if p.y < 1.2:
		return false
	var h := height(p.x, p.z)
	if h - p.y > 2.6:
		return false          # a sheer drop, not a face
	return slope(p.x, p.z) > 0.80


## Which region a point belongs to: the moor is a disc, everything else is the isle.
static func region_at(x: float, z: float) -> String:
	if Vector2(x - MOOR.x, z - MOOR.y).length() <= MOOR_R:
		return "moor"
	if Vector2(x - HOLLOW.x, z - HOLLOW.y).length() <= HOLLOW_R:
		return "hollow"
	if Vector2(x - LAKE.x, z - LAKE.y).length() <= LAKE_R:
		return "lake"
	if Vector2(x - PEAK.x, z - PEAK.y).length() <= PEAK_R:
		return "peak"
	return "isle"


## Every region as a bounding disc, for the atlas percentages and the ending rule ("every region
## at least 60% mapped"). region_at() stays the only authority on membership: the disc is just the
## area worth sampling, and a sample is only counted when region_at() agrees the pixel is in it, so
## overlapping discs cannot quietly double-count the same ground.
static func region_disc(id: String) -> Dictionary:
	for r in REGIONS:
		if String(r.id) == id:
			return {"x": float(r.x), "z": float(r.z), "r": float(r.get("r", 40.0))}
	return {"x": 0.0, "z": 0.0, "r": HALF}


static func map_to_world(u: float, v: float) -> Vector2:
	# The inverse of world_to_map(), so the atlas can ask "which region is this pixel in".
	return Vector2(u * SIZE - HALF, v * SIZE - HALF)


## How far below the waterline a point sits. Positive means under water; the lake and the sea
## share one surface at y=0, so this is the only honest measure of depth on the island.
static func depth(x: float, z: float) -> float:
	return -height(x, z)


static func region_name(id: String) -> String:
	for r in REGIONS:
		if String(r.id) == id:
			return String(r.name)
	return "region.unknown.name"


static func region_blurb(region: String) -> String:
	# Looked up by id, never by position: a hardcoded index handed Wren Hollow the moor's
	# description as soon as a third region existed, and the atlas footer printed it.
	for r in REGIONS:
		if String(r.id) == region:
			return String(r.blurb)
	return ""


static func entry_by_id(id: String) -> Dictionary:
	for e in DISCOVERABLES:
		if String(e.id) == id:
			return e
	return {}


static func region_count(region: String) -> int:
	var n := 0
	for e in DISCOVERABLES:
		if String(e.get("region", "isle")) == region:
			n += 1
	return n


static func world_to_map(x: float, z: float) -> Vector2i:
	var u := clampf((x + HALF) / SIZE, 0.0, 0.9999)
	var v := clampf((z + HALF) / SIZE, 0.0, 0.9999)
	return Vector2i(int(u * MAP_SIZE), int(v * MAP_SIZE))


## Hand-named content. x/z are anchors; the game snaps them onto valid nearby ground.
## cat: Places | Views | Curios | Creatures. r: discovery radius (>=25 means "sight").
const DISCOVERABLES := [
	{"id": "lighthouse", "name": "disc.lighthouse.name", "cat": "Places", "x": -25.0, "z": -92.0, "r": 45.0,
	"text": "disc.lighthouse.text"},
	{"id": "hut", "name": "disc.hut.name", "cat": "Places", "x": 88.0, "z": 80.0, "r": 10.0,
	"text": "disc.hut.text"},
	{"id": "windmill", "name": "disc.windmill.name", "cat": "Places", "x": 18.0, "z": -48.0, "r": 11.0,
	"text": "disc.windmill.text"},
	{"id": "stones", "name": "disc.stones.name", "cat": "Places", "x": -64.0, "z": 26.0, "r": 12.0,
	"text": "disc.stones.text"},
	{"id": "dock", "name": "disc.dock.name", "cat": "Places", "x": 122.0, "z": 96.0, "r": 13.0,
	"text": "disc.dock.text"},
	{"id": "wreck", "name": "disc.wreck.name", "cat": "Places", "x": 138.0, "z": 40.0, "r": 10.0,
	"text": "disc.wreck.text"},
	{"id": "peak", "name": "disc.peak.name", "cat": "Views", "region": "peak", "x": -92.0, "z": -92.0, "r": 8.0,
	"text": "disc.peak.text"},
	# Walked back from the northeast when Greydown Moor was added: these two belong to
	# the island's early route, and the validator fails any entry whose anchor falls inside
	# another region.
	{"id": "cliff_view", "name": "disc.cliff_view.name", "cat": "Views", "x": 30.0, "z": -52.0, "r": 8.0,
	"text": "disc.cliff_view.text"},
	{"id": "bluff", "name": "disc.bluff.name", "cat": "Views", "x": -130.0, "z": 10.0, "r": 8.0,
	"text": "disc.bluff.text"},
	{"id": "cove", "name": "disc.cove.name", "cat": "Views", "x": -60.0, "z": 120.0, "r": 8.0,
	"text": "disc.cove.text"},
	{"id": "bottle", "name": "disc.bottle.name", "cat": "Curios", "x": 115.0, "z": 118.0, "r": 5.0,
	"text": "disc.bottle.text"},
	{"id": "easel", "name": "disc.easel.name", "cat": "Curios", "x": 30.0, "z": 55.0, "r": 5.0,
	"text": "disc.easel.text"},
	{"id": "survey", "name": "disc.survey.name", "cat": "Curios", "x": -10.0, "z": 60.0, "r": 5.0,
	"text": "disc.survey.text"},
	{"id": "glow", "name": "disc.glow.name", "cat": "Curios", "x": -45.0, "z": -30.0, "r": 7.0,
	"text": "disc.glow.text"},
	{"id": "bell", "name": "disc.bell.name", "cat": "Curios", "x": 95.0, "z": 105.0, "r": 5.0,
	"text": "disc.bell.text"},
	{"id": "gloves", "name": "disc.gloves.name", "cat": "Curios", "x": 26.0, "z": -44.0, "r": 5.0,
	"soft": "disc.gloves.soft",
	"text": "disc.gloves.text"},
	{"id": "cloak", "name": "disc.cloak.name", "cat": "Curios", "x": -86.0, "z": 34.0, "r": 5.0,
	"soft": "disc.cloak.soft",
	"text": "disc.cloak.text"},
	{"id": "rabbit_ash", "name": "disc.rabbit_ash.name", "cat": "Creatures", "x": 70.0, "z": 60.0, "r": 3.0,
	"text": "disc.rabbit_ash.text"},
	{"id": "rabbit_moss", "name": "disc.rabbit_moss.name", "cat": "Creatures", "x": 10.0, "z": 20.0, "r": 3.0,
	"text": "disc.rabbit_moss.text"},
	{"id": "rabbit_pip", "name": "disc.rabbit_pip.name", "cat": "Creatures", "x": -30.0, "z": 75.0, "r": 3.0,
	"text": "disc.rabbit_pip.text"},
	{"id": "moor_tower", "name": "disc.moor_tower.name", "cat": "Places", "region": "moor",
		"x": 95.0, "z": -88.0, "r": 12.0,
		"text": "disc.moor_tower.text"},
	{"id": "moor_circle", "name": "disc.moor_circle.name", "cat": "Places", "region": "moor",
		"x": 72.0, "z": -100.0, "r": 11.0,
		"text": "disc.moor_circle.text"},
	{"id": "moor_bothy", "name": "disc.moor_bothy.name", "cat": "Places", "region": "moor",
		"x": 112.0, "z": -66.0, "r": 10.0,
		"text": "disc.moor_bothy.text"},
	{"id": "moor_peat", "name": "disc.moor_peat.name", "cat": "Places", "region": "moor",
		"x": 86.0, "z": -70.0, "r": 9.0,
		"text": "disc.moor_peat.text"},
	{"id": "moor_lochan", "name": "disc.moor_lochan.name", "cat": "Places", "region": "moor",
		"x": 78.0, "z": -44.0, "r": 15.0,
		"text": "disc.moor_lochan.text"},
	{"id": "moor_causeway", "name": "disc.moor_causeway.name", "cat": "Places", "region": "moor",
		"x": 58.0, "z": -46.0, "r": 12.0,
		"text": "disc.moor_causeway.text"},
	{"id": "moor_rim", "name": "disc.moor_rim.name", "cat": "Views", "region": "moor",
		"x": 130.0, "z": -105.0, "r": 10.0,
		"text": "disc.moor_rim.text"},
	{"id": "moor_pass_view", "name": "disc.moor_pass_view.name", "cat": "Views", "region": "moor",
		"x": 60.0, "z": -52.0, "r": 10.0,
		"text": "disc.moor_pass_view.text"},
	{"id": "moor_windgap", "name": "disc.moor_windgap.name", "cat": "Views", "region": "moor",
		"x": 120.0, "z": -118.0, "r": 10.0,
		"text": "disc.moor_windgap.text"},
	{"id": "moor_lowcloud", "name": "disc.moor_lowcloud.name", "cat": "Views", "region": "moor",
		"x": 68.0, "z": -124.0, "r": 10.0,
		"text": "disc.moor_lowcloud.text"},
	{"id": "moor_peakestane", "name": "disc.moor_peakestane.name", "cat": "Views", "region": "moor",
		"x": 105.0, "z": -40.0, "r": 10.0,
		"text": "disc.moor_peakestane.text"},
	{"id": "moor_bell", "name": "disc.moor_bell.name", "cat": "Curios", "region": "moor",
		"x": 88.0, "z": -48.0, "r": 8.0,
		"text": "disc.moor_bell.text"},
	{"id": "moor_splitstone", "name": "disc.moor_splitstone.name", "cat": "Curios", "region": "moor",
		"x": 108.0, "z": -96.0, "r": 8.0,
		"text": "disc.moor_splitstone.text"},
	{"id": "moor_hermit", "name": "disc.moor_hermit.name", "cat": "Curios", "region": "moor",
		"x": 66.0, "z": -88.0, "r": 8.0,
		"text": "disc.moor_hermit.text"},
	{"id": "moor_cartwheel", "name": "disc.moor_cartwheel.name", "cat": "Curios", "region": "moor",
		"x": 96.0, "z": -116.0, "r": 8.0,
		"text": "disc.moor_cartwheel.text"},
	{"id": "moor_blueglass", "name": "disc.moor_blueglass.name", "cat": "Curios", "region": "moor",
		"x": 128.0, "z": -78.0, "r": 8.0,
		"text": "disc.moor_blueglass.text"},
	{"id": "moor_hares", "name": "disc.moor_hares.name", "cat": "Creatures", "region": "moor",
		"x": 82.0, "z": -108.0, "r": 9.0,
		"text": "disc.moor_hares.text"},
	{"id": "moor_herd", "name": "disc.moor_herd.name", "cat": "Creatures", "region": "moor",
		"x": 116.0, "z": -52.0, "r": 9.0,
		"text": "disc.moor_herd.text"},
	{"id": "moor_grouse", "name": "disc.moor_grouse.name", "cat": "Creatures", "region": "moor",
		"x": 62.0, "z": -76.0, "r": 9.0,
		"text": "disc.moor_grouse.text"},
	{"id": "moor_fox", "name": "disc.moor_fox.name", "cat": "Creatures", "region": "moor",
		"x": 134.0, "z": -92.0, "r": 9.0,
		"text": "disc.moor_fox.text"},
	{"id": "hollow_mill", "name": "disc.hollow_mill.name", "cat": "Places", "region": "hollow",
		"x": -76.8, "z": 60.0, "r": 12.0,
		"text": "disc.hollow_mill.text"},
	{"id": "hollow_pool", "name": "disc.hollow_pool.name", "cat": "Places", "region": "hollow",
		"x": -74.2, "z": 61.6, "r": 12.0,
		"text": "disc.hollow_pool.text"},
	{"id": "hollow_staithe", "name": "disc.hollow_staithe.name", "cat": "Places", "region": "hollow",
		"x": -56.0, "z": 51.2, "r": 12.0,
		"text": "disc.hollow_staithe.text"},
	{"id": "hollow_cave", "name": "disc.hollow_cave.name", "cat": "Places", "region": "hollow",
		"x": -47.3, "z": 59.7, "r": 12.0,
		"text": "disc.hollow_cave.text"},
	{"id": "hollow_orchard", "name": "disc.hollow_orchard.name", "cat": "Places", "region": "hollow",
		"x": -47.2, "z": 72.0, "r": 12.0,
		"text": "disc.hollow_orchard.text"},
	{"id": "hollow_owl", "name": "disc.hollow_owl.name", "cat": "Curios", "region": "hollow",
		"x": -55.7, "z": 80.7, "r": 9.0,
		"text": "disc.hollow_owl.text"},
	{"id": "hollow_pins", "name": "disc.hollow_pins.name", "cat": "Places", "region": "hollow",
		"x": -68.0, "z": 80.8, "r": 12.0,
		"text": "disc.hollow_pins.text"},
	{"id": "hollow_forge", "name": "disc.hollow_forge.name", "cat": "Places", "region": "hollow",
		"x": -76.7, "z": 72.3, "r": 12.0,
		"text": "disc.hollow_forge.text"},
	{"id": "hollow_dye", "name": "disc.hollow_dye.name", "cat": "Curios", "region": "hollow",
		"x": -33.0, "z": 73.8, "r": 9.0,
		"text": "disc.hollow_dye.text"},
	{"id": "hollow_well", "name": "disc.hollow_well.name", "cat": "Curios", "region": "hollow",
		"x": -39.9, "z": 86.3, "r": 9.0,
		"text": "disc.hollow_well.text"},
	{"id": "hollow_bridge", "name": "disc.hollow_bridge.name", "cat": "Places", "region": "hollow",
		"x": -51.9, "z": 94.3, "r": 12.0,
		"text": "disc.hollow_bridge.text"},
	{"id": "hollow_cross", "name": "disc.hollow_cross.name", "cat": "Places", "region": "hollow",
		"x": -66.2, "z": 95.7, "r": 12.0,
		"text": "disc.hollow_cross.text"},
	{"id": "hollow_kiln", "name": "disc.hollow_kiln.name", "cat": "Curios", "region": "hollow",
		"x": -79.5, "z": 90.3, "r": 9.0,
		"text": "disc.hollow_kiln.text"},
	{"id": "hollow_shelter", "name": "disc.hollow_shelter.name", "cat": "Curios", "region": "hollow",
		"x": -88.8, "z": 79.4, "r": 9.0,
		"text": "disc.hollow_shelter.text"},
	{"id": "hollow_hurdles", "name": "disc.hollow_hurdles.name", "cat": "Curios", "region": "hollow",
		"x": -92.0, "z": 65.4, "r": 9.0,
		"text": "disc.hollow_hurdles.text"},
	{"id": "hollow_bell", "name": "disc.hollow_bell.name", "cat": "Curios", "region": "hollow",
		"x": -88.3, "z": 51.5, "r": 9.0,
		"text": "disc.hollow_bell.text"},
	{"id": "hollow_weir", "name": "disc.hollow_weir.name", "cat": "Curios", "region": "hollow",
		"x": -78.5, "z": 41.0, "r": 9.0,
		"text": "disc.hollow_weir.text"},
	{"id": "hollow_sedge", "name": "disc.hollow_sedge.name", "cat": "Views", "region": "hollow",
		"x": -65.0, "z": 36.2, "r": 9.0,
		"text": "disc.hollow_sedge.text"},
	{"id": "hollow_hanger", "name": "disc.hollow_hanger.name", "cat": "Views", "region": "hollow",
		"x": -50.8, "z": 38.2, "r": 9.0,
		"text": "disc.hollow_hanger.text"},
	{"id": "hollow_otter", "name": "disc.hollow_otter.name", "cat": "Creatures", "region": "hollow",
		"x": -39.1, "z": 46.6, "r": 9.0,
		"text": "disc.hollow_otter.text"},
	{"id": "hollow_herbag", "name": "disc.hollow_herbag.name", "cat": "Views", "region": "hollow",
		"x": -32.7, "z": 59.4, "r": 9.0,
		"text": "disc.hollow_herbag.text"},
	

	

	

	

	# Lantern Lake and Old Peak:
	# Placed on ground measured from the same height field the player walks: the grid dump
	# (tools/region_grid.gd) feeds a layout pass that matches each find to terrain it needs,
	# and validate_content.gd then re-checks every anchor, so an entry cannot claim water it
	# cannot reach, a ledge that is not there, or a region its ground does not belong to.
	{"id": "lake_drinking_flats", "name": "disc.lake_drinking_flats.name", "cat": "Places", "region": "lake",
		"x": -26.0, "z": 96.0, "r": 10.0,
		"text": "disc.lake_drinking_flats.text"
	},
	{"id": "lake_wet_stair", "name": "disc.lake_wet_stair.name", "cat": "Places", "region": "lake",
		"x": 22.0, "z": 96.0, "r": 10.0,
		"text": "disc.lake_wet_stair.text"
	},
	{"id": "lake_boathouse", "name": "disc.lake_boathouse.name", "cat": "Places", "region": "lake",
		"x": -2.0, "z": 116.0, "r": 10.0,
		"text": "disc.lake_boathouse.text"
	},
	{"id": "lake_ferry", "name": "disc.lake_ferry.name", "cat": "Places", "region": "lake",
		"x": -14.0, "z": 76.0, "r": 10.0,
		"text": "disc.lake_ferry.text"
	},
	{"id": "lake_stilt_walk", "name": "disc.lake_stilt_walk.name", "cat": "Places", "region": "lake",
		"x": 10.0, "z": 116.0, "r": 10.0,
		"text": "disc.lake_stilt_walk.text"
	},
	{"id": "lake_headland_ledge", "name": "disc.lake_headland_ledge.name", "cat": "Places", "region": "lake",
		"needs": "climb",
		"x": 32.0, "z": 96.0, "r": 10.0,
		"text": "disc.lake_headland_ledge.text"
	},
	{"id": "lake_drowned_crown", "name": "disc.lake_drowned_crown.name", "cat": "Views", "region": "lake",
		"needs": "climb",
		"x": 4.0, "z": 74.0, "r": 8.0,
		"text": "disc.lake_drowned_crown.text"
	},
	{"id": "lake_reed_channel", "name": "disc.lake_reed_channel.name", "cat": "Views", "region": "lake",
		"needs": "swim",
		"x": 8.0, "z": 106.0, "r": 7.0,
		"text": "disc.lake_reed_channel.text"
	},
	{"id": "lake_shallow_shelf", "name": "disc.lake_shallow_shelf.name", "cat": "Views", "region": "lake",
		"needs": "swim",
		"x": -20.0, "z": 124.0, "r": 7.0,
		"text": "disc.lake_shallow_shelf.text"
	},
	{"id": "lake_deep_hole", "name": "disc.lake_deep_hole.name", "cat": "Views", "region": "lake",
		"needs": "swim",
		"x": 2.0, "z": 102.0, "r": 7.0,
		"text": "disc.lake_deep_hole.text"
	},
	{"id": "lake_drowned_cow", "name": "disc.lake_drowned_cow.name", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": -8.0, "z": 104.0, "r": 7.0,
		"text": "disc.lake_drowned_cow.text"
	},
	{"id": "lake_loaf", "name": "disc.lake_loaf.name", "cat": "Curios", "region": "lake",
		"x": -36.0, "z": 96.0, "r": 6.0,
		"text": "disc.lake_loaf.text"
	},
	{"id": "lake_mending_net", "name": "disc.lake_mending_net.name", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": -6.0, "z": 126.0, "r": 7.0,
		"text": "disc.lake_mending_net.text"
	},
	{"id": "lake_underwater_table", "name": "disc.lake_underwater_table.name", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": 0.0, "z": 88.0, "r": 7.0,
		"text": "disc.lake_underwater_table.text"
	},
	{"id": "lake_lantern", "name": "disc.lake_lantern.name", "cat": "Curios", "region": "lake",
		"needs": "night",
		"x": 16.0, "z": 80.0, "r": 6.0,
		"text": "disc.lake_lantern.text"
	},
	{"id": "lake_sunken_garden", "name": "disc.lake_sunken_garden.name", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": 6.0, "z": 94.0, "r": 7.0,
		"text": "disc.lake_sunken_garden.text"
	},
	{"id": "lake_blue_sweater", "name": "disc.lake_blue_sweater.name", "cat": "Curios", "region": "lake",
		"x": -30.0, "z": 86.0, "r": 6.0,
		"text": "disc.lake_blue_sweater.text"
	},
	{"id": "lake_lily_field", "name": "disc.lake_lily_field.name", "cat": "Curios", "region": "lake",
		"needs": "night",
		"x": 26.0, "z": 86.0, "r": 6.0,
		"text": "disc.lake_lily_field.text"
	},
	{"id": "lake_heron_reeds", "name": "disc.lake_heron_reeds.name", "cat": "Curios", "region": "lake",
		"x": -18.0, "z": 114.0, "r": 6.0,
		"text": "disc.lake_heron_reeds.text"
	},
	{"id": "lake_water_cushion", "name": "disc.lake_water_cushion.name", "cat": "Curios", "region": "lake",
		"x": -24.0, "z": 106.0, "r": 6.0,
		"text": "disc.lake_water_cushion.text"
	},
	{"id": "lake_patient_heron", "name": "disc.lake_patient_heron.name", "cat": "Creatures", "region": "lake",
		"x": 20.0, "z": 106.0, "r": 7.0,
		"text": "disc.lake_patient_heron.text"
	},
	{"id": "lake_boathouse_pike", "name": "disc.lake_boathouse_pike.name", "cat": "Creatures", "region": "lake",
		"needs": "swim",
		"x": 8.0, "z": 100.0, "r": 7.0,
		"text": "disc.lake_boathouse_pike.text"
	},
	{"id": "lake_locksmith", "name": "disc.lake_locksmith.name", "cat": "Creatures", "region": "lake",
		"x": 14.0, "z": 70.0, "r": 7.0,
		"text": "disc.lake_locksmith.text"
	},
	{"id": "lake_fireflies", "name": "disc.lake_fireflies.name", "cat": "Creatures", "region": "lake",
		"needs": "night",
		"x": -4.0, "z": 68.0, "r": 7.0,
		"text": "disc.lake_fireflies.text"
	},
	{"id": "lake_night_choir", "name": "disc.lake_night_choir.name", "cat": "Creatures", "region": "lake",
		"needs": "night",
		"x": -28.0, "z": 76.0, "r": 7.0,
		"text": "disc.lake_night_choir.text"
	},
	{"id": "peak_tide_mouth", "name": "disc.peak_tide_mouth.name", "cat": "Places", "region": "peak",
		"needs": "lantern",
		"x": -58.0, "z": -82.0, "r": 10.0,
		"text": "disc.peak_tide_mouth.text"
	},
	{"id": "peak_undercut_gallery", "name": "disc.peak_undercut_gallery.name", "cat": "Places", "region": "peak",
		"needs": "lantern",
		"x": -70.0, "z": -63.0, "r": 10.0,
		"text": "disc.peak_undercut_gallery.text"
	},
	{"id": "peak_low_passage", "name": "disc.peak_low_passage.name", "cat": "Curios", "region": "peak",
		"needs": "lantern",
		"x": -64.0, "z": -72.0, "r": 6.0,
		"text": "disc.peak_low_passage.text"
	},
	{"id": "peak_painted_vault", "name": "disc.peak_painted_vault.name", "cat": "Places", "region": "peak",
		"needs": "lantern",
		"x": -62.0, "z": -66.0, "r": 10.0,
		"text": "disc.peak_painted_vault.text"
	},
	{"id": "peak_ledger_wall", "name": "disc.peak_ledger_wall.name", "cat": "Curios", "region": "peak",
		"needs": "lantern",
		"x": -56.0, "z": -68.0, "r": 6.0,
		"text": "disc.peak_ledger_wall.text"
	},
	{"id": "peak_still_water", "name": "disc.peak_still_water.name", "cat": "Views", "region": "peak",
		"needs": "lantern",
		"x": -54.0, "z": -74.0, "r": 8.0,
		"text": "disc.peak_still_water.text"
	},
	{"id": "peak_nail_line", "name": "disc.peak_nail_line.name", "cat": "Curios", "region": "peak",
		"needs": "lantern",
		"x": -60.0, "z": -77.0, "r": 6.0,
		"text": "disc.peak_nail_line.text"
	},
	{"id": "peak_gallery_bats", "name": "disc.peak_gallery_bats.name", "cat": "Creatures", "region": "peak",
		"needs": "lantern",
		"x": -60.0, "z": -70.0, "r": 7.0,
		"text": "disc.peak_gallery_bats.text"
	},
	{"id": "peak_sunday_seal", "name": "disc.peak_sunday_seal.name", "cat": "Creatures", "region": "peak",
		"needs": "lantern",
		"x": -66.0, "z": -68.0, "r": 7.0,
		"text": "disc.peak_sunday_seal.text"
	},
	{"id": "peak_summit_path", "name": "disc.peak_summit_path.name", "cat": "Places", "region": "peak",
		"needs": "climb",
		"x": -110.0, "z": -81.0, "r": 10.0,
		"text": "disc.peak_summit_path.text"
	},
	{"id": "peak_observatory", "name": "disc.peak_observatory.name", "cat": "Views", "region": "peak",
		"needs": "survey",
		"x": -90.0, "z": -103.0, "r": 8.0,
		"text": "disc.peak_observatory.text"
	},
	{"id": "peak_razor_edge", "name": "disc.peak_razor_edge.name", "cat": "Views", "region": "peak",
		"needs": "climb",
		"x": -136.0, "z": -95.0, "r": 8.0,
		"text": "disc.peak_razor_edge.text"
	},
	{"id": "peak_kettle_ledge", "name": "disc.peak_kettle_ledge.name", "cat": "Places", "region": "peak",
		"needs": "climb",
		"x": -80.0, "z": -71.0, "r": 10.0,
		"text": "disc.peak_kettle_ledge.text"
	},
	{"id": "peak_bolt_step", "name": "disc.peak_bolt_step.name", "cat": "Curios", "region": "peak",
		"needs": "climb",
		"x": -122.0, "z": -91.0, "r": 6.0,
		"text": "disc.peak_bolt_step.text"
	},
	{"id": "peak_small_grip", "name": "disc.peak_small_grip.name", "cat": "Curios", "region": "peak",
		"needs": "climb",
		"x": -98.0, "z": -67.0, "r": 6.0,
		"text": "disc.peak_small_grip.text"
	},
	{"id": "peak_cloud_box", "name": "disc.peak_cloud_box.name", "cat": "Curios", "region": "peak",
		"needs": "climb",
		"x": -104.0, "z": -74.0, "r": 6.0,
		"text": "disc.peak_cloud_box.text"
	},
	{"id": "peak_kite_line", "name": "disc.peak_kite_line.name", "cat": "Views", "region": "peak",
		"needs": "glide",
		"x": -84.0, "z": -86.0, "r": 8.0,
		"text": "disc.peak_kite_line.text"
	},
	{"id": "peak_cloud_gate", "name": "disc.peak_cloud_gate.name", "cat": "Views", "region": "peak",
		"needs": "glide",
		"x": -94.0, "z": -88.0, "r": 8.0,
		"text": "disc.peak_cloud_gate.text"
	},
	{"id": "peak_windside_thrush", "name": "disc.peak_windside_thrush.name", "cat": "Creatures", "region": "peak",
		"x": -46.0, "z": -95.0, "r": 7.0,
		"text": "disc.peak_windside_thrush.text"
	},
	{"id": "peak_wind_grass", "name": "disc.peak_wind_grass.name", "cat": "Curios", "region": "peak",
		"x": -116.0, "z": -117.0, "r": 6.0,
		"text": "disc.peak_wind_grass.text"
	},
	{"id": "peak_clock_lichen", "name": "disc.peak_clock_lichen.name", "cat": "Curios", "region": "peak",
		"x": -128.0, "z": -101.0, "r": 6.0,
		"text": "disc.peak_clock_lichen.text"
	},
	{"id": "peak_cold_chimney", "name": "disc.peak_cold_chimney.name", "cat": "Curios", "region": "peak",
		"x": -76.0, "z": -131.0, "r": 6.0,
		"text": "disc.peak_cold_chimney.text"
	},
	{"id": "peak_north_bench", "name": "disc.peak_north_bench.name", "cat": "Views", "region": "peak",
		"x": -86.0, "z": -64.0, "r": 8.0,
		"text": "disc.peak_north_bench.text"
	},
	{"id": "peak_sky_loop", "name": "disc.peak_sky_loop.name", "cat": "Views", "region": "peak",
		"x": -50.0, "z": -111.0, "r": 8.0,
		"text": "disc.peak_sky_loop.text"
	},
	{"id": "peak_night_slate", "name": "disc.peak_night_slate.name", "cat": "Curios", "region": "peak",
		"x": -132.0, "z": -111.0, "r": 6.0,
		"text": "disc.peak_night_slate.text"
	},
	{"id": "post_moor", "name": "disc.post_moor.name", "cat": "Places", "region": "moor",
		"x": 65.0, "z": -31.0, "r": 10.0,
		"text": "disc.post_moor.text"
	},
	{"id": "post_hollow", "name": "disc.post_hollow.name", "cat": "Places", "region": "hollow",
		"x": -36.0, "z": 84.0, "r": 10.0,
		"text": "disc.post_hollow.text"
	},
	{"id": "post_lake", "name": "disc.post_lake.name", "cat": "Places", "region": "lake",
		"x": 18.0, "z": 122.0, "r": 10.0,
		"text": "disc.post_lake.text"
	},
	{"id": "post_peak", "name": "disc.post_peak.name", "cat": "Places", "region": "peak",
		"needs": "climb",
		"x": -96.0, "z": -79.0, "r": 10.0,
		"text": "disc.post_peak.text"
	},
	{"id": "peak_old_glass", "name": "disc.peak_old_glass.name", "cat": "Curios", "region": "peak",
		"needs": "lantern",
		"x": -62.0, "z": -84.0, "r": 6.0,
		"text": "disc.peak_old_glass.text"
	},
	{"id": "peak_swift_ledge", "name": "disc.peak_swift_ledge.name", "cat": "Views", "region": "peak",
		"needs": "glide",
		"x": -74.0, "z": -94.0, "r": 8.0,
		"text": "disc.peak_swift_ledge.text"
	},
	{"id": "lake_spring_holes", "name": "disc.lake_spring_holes.name", "cat": "Curios", "region": "lake",
		"x": -16.0, "z": 66.0, "r": 6.0,
		"text": "disc.lake_spring_holes.text"
	},
	{"id": "lake_drowned_fence", "name": "disc.lake_drowned_fence.name", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": 6.0, "z": 88.0, "r": 7.0,
		"text": "disc.lake_drowned_fence.text"
	},
	{"id": "stamina_1", "name": "disc.stamina_1.name", "cat": "Curios", "region": "peak",
		"x": -108.0, "z": -125.0, "r": 6.0,
		"text": "disc.stamina_1.text"
	},
	{"id": "stamina_2", "name": "disc.stamina_2.name", "cat": "Curios", "region": "moor",
		"x": 106.0, "z": -26.0, "r": 6.0,
		"text": "disc.stamina_2.text"
	},
	{"id": "stamina_3", "name": "disc.stamina_3.name", "cat": "Curios", "region": "hollow",
		"x": -76.0, "z": 94.0, "r": 6.0,
		"text": "disc.stamina_3.text"
	},
	{"id": "stamina_4", "name": "disc.stamina_4.name", "cat": "Curios", "region": "lake",
		"x": -34.0, "z": 106.0, "r": 6.0,
		"text": "disc.stamina_4.text"
	},
	{"id": "stamina_5", "name": "disc.stamina_5.name", "cat": "Curios", "region": "isle",
		"x": -36.0, "z": 94.0, "r": 6.0,
		"text": "disc.stamina_5.text"
	},
	{"id": "stamina_6", "name": "disc.stamina_6.name", "cat": "Curios", "region": "isle",
		"x": 20.0, "z": 70.0, "r": 6.0,
		"text": "disc.stamina_6.text"
	},
]


# Regions the journal and atlas know about. Membership is decided by region_at(), so a point can
# only ever be in one region and the journal counts cannot double-count by accident.
const REGIONS := [
	{"id": "isle", "name": "region.isle.name", "x": 0.0, "z": 0.0, "r": 132.0,
	"blurb": "region.isle.blurb"},
	{"id": "moor", "name": "region.moor.name", "x": 95.0, "z": -85.0, "r": MOOR_R,
	"blurb": "region.moor.blurb"},
	{"id": "hollow", "name": "region.hollow.name", "x": -62.0, "z": 66.0, "r": HOLLOW_R,
	"blurb": "region.hollow.blurb"},
	{"id": "lake", "name": "region.lake.name", "x": LAKE.x, "z": LAKE.y, "r": LAKE_R,
	"blurb": "region.lake.blurb"},
	{"id": "peak", "name": "region.peak.name", "x": PEAK.x, "z": PEAK.y, "r": PEAK_R,
	"blurb": "region.peak.blurb"},
	

	

]


## Harbor residents. Five named regulars with four spoken lines each; the last line is what
## the Field Journal keeps once you have met them. x/z are anchors: the world snaps them onto
## dry land with the same helper the discoverables use, and validate_content.gd refuses to
## pass an entry with fewer than three lines, an empty line, or no standable ground, so an
## entry cannot quietly rot into a stub. shirt/hat are [r, g, b] so the const stays a plain
## constant expression.
const RESIDENTS := [
	# Maren used to stand at 108,86: four and a half metres from the spawn, so the literal first
	# frame of the game raised a TALK button over her head and she had nothing to be standing
	# *at*. She keeps the harbour lamp, so she is next to it now (see World.HARBOUR_LAMP, three
	# metres away) on the path out to the dock. The exact spot was decided by the harness, not by
	# taste: at the first attempt, 112,91, the knowledge-free clip creep - a player who does not
	# know where anyone is, walking forward and turning - walked the whole 80 seconds and reported
	# `no 'NPC met'`, while it met her on the old layout inside the first rounds. 110,91 is six and
	# a half metres out, on the line the eye is already sent along, so the walk toward the light
	# finds her without a tutorial and without a button in your face at spawn.
	{"id": "res_maren", "name": "res.res_maren.name", "x": 110.0, "z": 91.0,
	 "shirt": [0.72, 0.34, 0.27], "hat": [0.28, 0.22, 0.17],
	 "lines": [
	 	"res.res_maren.line.1",
	 	"res.res_maren.line.2",
	 	"res.res_maren.line.3",
	 	"res.res_maren.line.4",
	 ],
	 "sched": {"day": [110.0, 91.0], "dusk": [112.0, 94.0], "night": [108.0, 88.0]},
	 "bucket": {
	 	"dusk": ["res.res_maren.dusk.1", "res.res_maren.dusk.2"],
	 	"night": ["res.res_maren.night.1", "res.res_maren.night.2"],
	 },
	 "note": "res.res_maren.note",
	 "steps": [
		 {"id": "harbor_light", "condition": "at_start",
		  "ask": [
		  		"res.res_maren.step.harbor_light.ask.1",
		  		"res.res_maren.step.harbor_light.ask.2",
		  		"res.res_maren.step.harbor_light.ask.3",
		  	],
		  "reply": [
		  		"res.res_maren.step.harbor_light.reply.1",
		  		"res.res_maren.step.harbor_light.reply.2",
		  	]},
		 {"id": "old_light", "condition": "found_discovery:lighthouse",
		  "ask": [
		  		"res.res_maren.step.old_light.ask.1",
		  		"res.res_maren.step.old_light.ask.2",
		  	],
		  "reply": [
		  		"res.res_maren.step.old_light.reply.1",
		  	]},
		 {"id": "lit_lamp", "condition": "night_and_at:lighthouse",
		  "ask": [
		  		"res.res_maren.step.lit_lamp.ask.1",
		  		"res.res_maren.step.lit_lamp.ask.2",
		  	],
		  "reply": [
		  		"res.res_maren.step.lit_lamp.reply.1",
		  		"res.res_maren.step.lit_lamp.reply.2",
		  	],
		  "keepsake": "res.res_maren.step.lit_lamp.keepsake",
		  "provenance": "res.res_maren.step.lit_lamp.provenance",
		  "gift": "keepsake_only"}]},
	{"id": "res_osric", "name": "res.res_osric.name", "x": 124.0, "z": 100.0,
	 "shirt": [0.28, 0.46, 0.52], "hat": [0.86, 0.78, 0.58],
	 "lines": [
	 	"res.res_osric.line.1",
	 	"res.res_osric.line.2",
	 	"res.res_osric.line.3",
	 	"res.res_osric.line.4",
	 ],
	 "sched": {"day": [124.0, 100.0], "dusk": [126.0, 96.0], "night": [120.0, 104.0]},
	 "bucket": {
	 	"dusk": ["res.res_osric.dusk.1", "res.res_osric.dusk.2"],
	 	"night": ["res.res_osric.night.1", "res.res_osric.night.2"],
	 },
	 "note": "res.res_osric.note",
	 "steps": [
		 {"id": "timber_tally", "condition": "at_start",
		  "ask": [
		  		"res.res_osric.step.timber_tally.ask.1",
		  		"res.res_osric.step.timber_tally.ask.2",
		  		"res.res_osric.step.timber_tally.ask.3",
		  	],
		  "reply": [
		  		"res.res_osric.step.timber_tally.reply.1",
		  	]},
		 {"id": "prow_count", "condition": "found_discovery:wreck",
		  "ask": [
		  		"res.res_osric.step.prow_count.ask.1",
		  		"res.res_osric.step.prow_count.ask.2",
		  	],
		  "reply": [
		  		"res.res_osric.step.prow_count.reply.1",
		  	]},
		 {"id": "square_knot", "condition": "found_count_in_region:isle>=4",
		  "ask": [
		  		"res.res_osric.step.square_knot.ask.1",
		  		"res.res_osric.step.square_knot.ask.2",
		  	],
		  "reply": [
		  		"res.res_osric.step.square_knot.reply.1",
		  	],
		  "keepsake": "res.res_osric.step.square_knot.keepsake",
		  "provenance": "res.res_osric.step.square_knot.provenance",
		  "gift": "keepsake_only"}]},
	{"id": "res_pell", "name": "res.res_pell.name", "x": 96.0, "z": 96.0,
	 "shirt": [0.86, 0.68, 0.30], "hat": [0.34, 0.30, 0.26],
	 "lines": [
	 	"res.res_pell.line.1",
	 	"res.res_pell.line.2",
	 	"res.res_pell.line.3",
	 	"res.res_pell.line.4",
	 ],
	 "sched": {"day": [96.0, 96.0], "dusk": [98.0, 99.0], "night": [94.0, 93.0]},
	 "bucket": {
	 	"dusk": ["res.res_pell.dusk.1", "res.res_pell.dusk.2"],
	 	"night": ["res.res_pell.night.1", "res.res_pell.night.2"],
	 },
	 "note": "res.res_pell.note",
	 "steps": [
		 {"id": "pot_always_on", "condition": "at_start",
		  "ask": [
		  		"res.res_pell.step.pot_always_on.ask.1",
		  		"res.res_pell.step.pot_always_on.ask.2",
		  		"res.res_pell.step.pot_always_on.ask.3",
		  	],
		  "reply": [
		  		"res.res_pell.step.pot_always_on.reply.1",
		  		"res.res_pell.step.pot_always_on.reply.2",
		  	]},
		 {"id": "word_from_the_hollow", "condition": "found_discovery:hollow_mill",
		  "ask": [
		  		"res.res_pell.step.word_from_the_hollow.ask.1",
		  		"res.res_pell.step.word_from_the_hollow.ask.2",
		  	],
		  "reply": [
		  		"res.res_pell.step.word_from_the_hollow.reply.1",
		  		"res.res_pell.step.word_from_the_hollow.reply.2",
		  	]},
		 {"id": "the_keepers_eel", "condition": "found_discovery:hollow_weir",
		  "ask": [
		  		"res.res_pell.step.the_keepers_eel.ask.1",
		  		"res.res_pell.step.the_keepers_eel.ask.2",
		  	],
		  "reply": [
		  		"res.res_pell.step.the_keepers_eel.reply.1",
		  		"res.res_pell.step.the_keepers_eel.reply.2",
		  	],
		  "keepsake": "res.res_pell.step.the_keepers_eel.keepsake",
		  "provenance": "res.res_pell.step.the_keepers_eel.provenance",
		  "gift": "keepsake_only"}]},
	{"id": "res_bram", "name": "res.res_bram.name", "x": 84.0, "z": 78.0,
	 "shirt": [0.42, 0.55, 0.34], "hat": [0.20, 0.18, 0.16],
	 "lines": [
	 	"res.res_bram.line.1",
	 	"res.res_bram.line.2",
	 	"res.res_bram.line.3",
	 	"res.res_bram.line.4",
	 ],
	 "sched": {"day": [84.0, 78.0], "dusk": [86.0, 81.0], "night": [82.0, 75.0]},
	 "bucket": {
	 	"dusk": ["res.res_bram.dusk.1", "res.res_bram.dusk.2"],
	 	"night": ["res.res_bram.night.1", "res.res_bram.night.2"],
	 },
	 "note": "res.res_bram.note",
	 "steps": [
		 {"id": "hands_on_rock", "condition": "at_start",
		  "ask": [
		  		"res.res_bram.step.hands_on_rock.ask.1",
		  		"res.res_bram.step.hands_on_rock.ask.2",
		  		"res.res_bram.step.hands_on_rock.ask.3",
		  	],
		  "reply": [
		  		"res.res_bram.step.hands_on_rock.reply.1",
		  		"res.res_bram.step.hands_on_rock.reply.2",
		  	]},
		 {"id": "gloves_on", "condition": "found_discovery:gloves",
		  "ask": [
		  		"res.res_bram.step.gloves_on.ask.1",
		  		"res.res_bram.step.gloves_on.ask.2",
		  	],
		  "reply": [
		  		"res.res_bram.step.gloves_on.reply.1",
		  	]},
		 {"id": "the_second_ledge", "condition": "found_count_in_region:isle>=4",
		  "ask": [
		  		"res.res_bram.step.the_second_ledge.ask.1",
		  		"res.res_bram.step.the_second_ledge.ask.2",
		  	],
		  "reply": [
		  		"res.res_bram.step.the_second_ledge.reply.1",
		  		"res.res_bram.step.the_second_ledge.reply.2",
		  	],
		  "keepsake": "res.res_bram.step.the_second_ledge.keepsake",
		  "provenance": "res.res_bram.step.the_second_ledge.provenance",
		  "gift": "keepsake_only"}]},
	{"id": "res_nettle", "name": "res.res_nettle.name", "x": 116.0, "z": 74.0,
	 "shirt": [0.55, 0.40, 0.62], "hat": [0.90, 0.88, 0.82],
	 "lines": [
	 	"res.res_nettle.line.1",
	 	"res.res_nettle.line.2",
	 	"res.res_nettle.line.3",
	 	"res.res_nettle.line.4",
	 ],
	 "sched": {"day": [116.0, 74.0], "dusk": [118.0, 71.0], "night": [114.0, 77.0]},
	 "bucket": {
	 	"dusk": ["res.res_nettle.dusk.1", "res.res_nettle.dusk.2"],
	 	"night": ["res.res_nettle.night.1", "res.res_nettle.night.2"],
	 },
	 "note": "res.res_nettle.note",
	 "steps": [
		 {"id": "reading_the_air", "condition": "at_start",
		  "ask": [
		  		"res.res_nettle.step.reading_the_air.ask.1",
		  		"res.res_nettle.step.reading_the_air.ask.2",
		  		"res.res_nettle.step.reading_the_air.ask.3",
		  	],
		  "reply": [
		  		"res.res_nettle.step.reading_the_air.reply.1",
		  		"res.res_nettle.step.reading_the_air.reply.2",
		  	]},
		 {"id": "cloak_found", "condition": "found_discovery:cloak",
		  "ask": [
		  		"res.res_nettle.step.cloak_found.ask.1",
		  		"res.res_nettle.step.cloak_found.ask.2",
		  	],
		  "reply": [
		  		"res.res_nettle.step.cloak_found.reply.1",
		  	]},
		 {"id": "the_wind_reports", "condition": "found_count_in_region:isle>=4",
		  "ask": [
		  		"res.res_nettle.step.the_wind_reports.ask.1",
		  		"res.res_nettle.step.the_wind_reports.ask.2",
		  	],
		  "reply": [
		  		"res.res_nettle.step.the_wind_reports.reply.1",
		  		"res.res_nettle.step.the_wind_reports.reply.2",
		  	],
		  "keepsake": "res.res_nettle.step.the_wind_reports.keepsake",
		  "provenance": "res.res_nettle.step.the_wind_reports.provenance",
		  "gift": "keepsake_only"}]},
	

	

	

	

	

	

	# The five who arrived with the lake and the peak: each carries a two-to-four step story, and the point of them is not the
	# story in `steps` (condition, what they say, what they say when it is done), and the last
	# step leaves a keepsake on the shelf in the hut. `lines` is what the existing dialogue
	# panel reads for a greeting; the story is served out of `steps` underneath it.
	{"id": "res_tamsin", "name": "res.res_tamsin.name", "region": "lake", "role": "res.res_tamsin.role",
		"x": 18.0, "z": 84.0, "shirt": [0.44, 0.58, 0.62], "hat": [0.36, 0.3, 0.24],
		"lines": [
			"res.res_tamsin.line.1",
			"res.res_tamsin.line.2",
			"res.res_tamsin.line.3",
		],
		"sched": {"day": [18.0, 84.0], "dusk": [10.0, 78.0], "night": [2.0, 102.0]},
		"bucket": {
			"dusk": ["res.res_tamsin.dusk.1", "res.res_tamsin.dusk.2"],
			"night": ["res.res_tamsin.night.1", "res.res_tamsin.night.2"],
		},
		"note": "res.res_tamsin.note",
		"steps": [
			{"id": "dockside", "condition": "at_start",
			 "ask": [
			 		"res.res_tamsin.step.dockside.ask.1",
			 		"res.res_tamsin.step.dockside.ask.2",
			 		"res.res_tamsin.step.dockside.ask.3",
			 	],
			 "reply": [
			 		"res.res_tamsin.step.dockside.reply.1",
			 		"res.res_tamsin.step.dockside.reply.2",
			 	]},
			{"id": "reed_channel", "condition": "found_discovery:lake_stilt_walk",
			 "ask": [
			 		"res.res_tamsin.step.reed_channel.ask.1",
			 		"res.res_tamsin.step.reed_channel.ask.2",
			 	],
			 "reply": [
			 		"res.res_tamsin.step.reed_channel.reply.1",
			 		"res.res_tamsin.step.reed_channel.reply.2",
			 	]},
			{"id": "give_snorkel", "condition": "found_count_in_region:lake>=4",
			 "ask": [
			 		"res.res_tamsin.step.give_snorkel.ask.1",
			 		"res.res_tamsin.step.give_snorkel.ask.2",
			 	],
			 "reply": [
			 		"res.res_tamsin.step.give_snorkel.reply.1",
			 		"res.res_tamsin.step.give_snorkel.reply.2",
			 	],
			 "keepsake": "res.res_tamsin.step.give_snorkel.keepsake",
			 "provenance": "res.res_tamsin.step.give_snorkel.provenance",
			 "gift": "snorkel"},
		]},
	{"id": "res_bryn", "name": "res.res_bryn.name", "region": "peak", "role": "res.res_bryn.role",
		"x": -62.0, "z": -67.0, "shirt": [0.52, 0.48, 0.42], "hat": [0.16, 0.14, 0.13],
		"lines": [
			"res.res_bryn.line.1",
			"res.res_bryn.line.2",
			"res.res_bryn.line.3",
		],
		"sched": {"day": [-62.0, -67.0], "dusk": [-58.0, -72.0], "night": [-66.0, -63.0]},
		"bucket": {
			"dusk": ["res.res_bryn.dusk.1", "res.res_bryn.dusk.2"],
			"night": ["res.res_bryn.night.1", "res.res_bryn.night.2"],
		},
		"note": "res.res_bryn.note",
		"steps": [
			{"id": "rim_lamp", "condition": "at_start",
			 "ask": [
			 		"res.res_bryn.step.rim_lamp.ask.1",
			 		"res.res_bryn.step.rim_lamp.ask.2",
			 		"res.res_bryn.step.rim_lamp.ask.3",
			 	],
			 "reply": [
			 		"res.res_bryn.step.rim_lamp.reply.1",
			 		"res.res_bryn.step.rim_lamp.reply.2",
			 	]},
			{"id": "swift_ledge", "condition": "found_discovery:peak_swift_ledge",
			 "ask": [
			 		"res.res_bryn.step.swift_ledge.ask.1",
			 		"res.res_bryn.step.swift_ledge.ask.2",
			 	],
			 "reply": [
			 		"res.res_bryn.step.swift_ledge.reply.1",
			 		"res.res_bryn.step.swift_ledge.reply.2",
			 	]},
			{"id": "give_lantern", "condition": "found_count_in_region:peak>=4",
			 "ask": [
			 		"res.res_bryn.step.give_lantern.ask.1",
			 		"res.res_bryn.step.give_lantern.ask.2",
			 	],
			 "reply": [
			 		"res.res_bryn.step.give_lantern.reply.1",
			 		"res.res_bryn.step.give_lantern.reply.2",
			 	],
			 "keepsake": "res.res_bryn.step.give_lantern.keepsake",
			 "provenance": "res.res_bryn.step.give_lantern.provenance",
			 "gift": "lantern"},
		]},
	{"id": "res_elspeth", "name": "res.res_elspeth.name", "region": "isle", "role": "res.res_elspeth.role",
		"x": 84.0, "z": 74.0, "shirt": [0.8, 0.76, 0.68], "hat": [0.5, 0.42, 0.34],
		"lines": [
			"res.res_elspeth.line.1",
			"res.res_elspeth.line.2",
		],
		"sched": {"day": [84.0, 74.0], "dusk": [86.0, 71.0], "night": [82.0, 77.0]},
		"bucket": {
			"dusk": ["res.res_elspeth.dusk.1", "res.res_elspeth.dusk.2"],
			"night": ["res.res_elspeth.night.1", "res.res_elspeth.night.2"],
		},
		"note": "res.res_elspeth.note",
		"steps": [
			{"id": "chart_table", "condition": "at_start",
			 "ask": [
			 		"res.res_elspeth.step.chart_table.ask.1",
			 		"res.res_elspeth.step.chart_table.ask.2",
			 	],
			 "reply": [
			 		"res.res_elspeth.step.chart_table.reply.1",
			 		"res.res_elspeth.step.chart_table.reply.2",
			 	]},
			{"id": "moor_pins", "condition": "found_count_in_region:moor>=8",
			 "ask": [
			 		"res.res_elspeth.step.moor_pins.ask.1",
			 		"res.res_elspeth.step.moor_pins.ask.2",
			 	],
			 "reply": [
			 		"res.res_elspeth.step.moor_pins.reply.1",
			 		"res.res_elspeth.step.moor_pins.reply.2",
			 	]},
			{"id": "give_map_piece", "condition": "found_count_in_region:hollow>=8",
			 "ask": [
			 		"res.res_elspeth.step.give_map_piece.ask.1",
			 		"res.res_elspeth.step.give_map_piece.ask.2",
			 	],
			 "reply": [
			 		"res.res_elspeth.step.give_map_piece.reply.1",
			 		"res.res_elspeth.step.give_map_piece.reply.2",
			 	],
			 "keepsake": "res.res_elspeth.step.give_map_piece.keepsake",
			 "provenance": "res.res_elspeth.step.give_map_piece.provenance",
			 "gift": "map_piece"},
		]},
	{"id": "res_moira", "name": "res.res_moira.name", "region": "lake", "role": "res.res_moira.role",
		"x": -20.0, "z": 106.0, "shirt": [0.62, 0.5, 0.38], "hat": [0.24, 0.22, 0.24],
		"lines": [
			"res.res_moira.line.1",
			"res.res_moira.line.2",
		],
		"sched": {"day": [-20.0, 106.0], "dusk": [-24.0, 110.0], "night": [-16.0, 102.0]},
		"bucket": {
			"dusk": ["res.res_moira.dusk.1", "res.res_moira.dusk.2"],
			"night": ["res.res_moira.night.1", "res.res_moira.night.2"],
		},
		"note": "res.res_moira.note",
		"steps": [
			{"id": "wherry", "condition": "at_start",
			 "ask": [
			 		"res.res_moira.step.wherry.ask.1",
			 		"res.res_moira.step.wherry.ask.2",
			 	],
			 "reply": [
			 		"res.res_moira.step.wherry.reply.1",
			 		"res.res_moira.step.wherry.reply.2",
			 	]},
			{"id": "stem_post", "condition": "found_discovery:post_lake",
			 "ask": [
			 		"res.res_moira.step.stem_post.ask.1",
			 		"res.res_moira.step.stem_post.ask.2",
			 	],
			 "reply": [
			 		"res.res_moira.step.stem_post.reply.1",
			 		"res.res_moira.step.stem_post.reply.2",
			 		"res.res_moira.step.stem_post.reply.3",
			 	],
			 "keepsake": "res.res_moira.step.stem_post.keepsake",
			 "provenance": "res.res_moira.step.stem_post.provenance",
			 "gift": "keepsake_only"},
		]},
	{"id": "res_ned", "name": "res.res_ned.name", "region": "peak", "role": "res.res_ned.role",
		"x": -62.0, "z": -69.0, "shirt": [0.36, 0.42, 0.52], "hat": [0.3, 0.32, 0.34],
		"lines": [
			"res.res_ned.line.1",
			"res.res_ned.line.2",
		],
		"sched": {"day": [-62.0, -69.0], "dusk": [-66.0, -72.0], "night": [-58.0, -65.0]},
		"bucket": {
			"dusk": ["res.res_ned.dusk.1", "res.res_ned.dusk.2"],
			"night": ["res.res_ned.night.1", "res.res_ned.night.2"],
		},
		"note": "res.res_ned.note",
		"steps": [
			{"id": "observatory", "condition": "at_start",
			 "ask": [
			 		"res.res_ned.step.observatory.ask.1",
			 		"res.res_ned.step.observatory.ask.2",
			 	],
			 "reply": [
			 		"res.res_ned.step.observatory.reply.1",
			 		"res.res_ned.step.observatory.reply.2",
			 	]},
			{"id": "night_watch", "condition": "night_and_at:peak_observatory",
			 "ask": [
			 		"res.res_ned.step.night_watch.ask.1",
			 		"res.res_ned.step.night_watch.ask.2",
			 	],
			 "reply": [
			 		"res.res_ned.step.night_watch.reply.1",
			 		"res.res_ned.step.night_watch.reply.2",
			 	]},
			{"id": "old_glass", "condition": "found_discovery:peak_old_glass",
			 "ask": [
			 		"res.res_ned.step.old_glass.ask.1",
			 		"res.res_ned.step.old_glass.ask.2",
			 	],
			 "reply": [
			 		"res.res_ned.step.old_glass.reply.1",
			 		"res.res_ned.step.old_glass.reply.2",
			 	]},
			{"id": "give_chart", "condition": "found_count_in_region:peak>=4",
			 "ask": [
			 		"res.res_ned.step.give_chart.ask.1",
			 		"res.res_ned.step.give_chart.ask.2",
			 	],
			 "reply": [
			 		"res.res_ned.step.give_chart.reply.1",
			 		"res.res_ned.step.give_chart.reply.2",
			 	],
			 "keepsake": "res.res_ned.step.give_chart.keepsake",
			 "provenance": "res.res_ned.step.give_chart.provenance",
			 "gift": "map_piece"},
		]},
	# M12: the two moor and two hollow residents, so all five regions have somebody who
	# lives there. Same schema as everyone else, plus the two new bars: "sched" (2 to 3
	# daily positions keyed by day bucket; every slot probed standable and in-region) and
	# "bucket" dialogue lines the conversation falls back to at dusk and night. The
	# coordinates are authored against the probe, not by eye: each slot snaps to dry land
	# inside its own region within the validator's 34 m drift bar.
	{"id": "res_callum", "name": "res.res_callum.name", "region": "moor", "role": "res.res_callum.role",
		"x": 108.0, "z": -63.0, "shirt": [0.55, 0.42, 0.30], "hat": [0.34, 0.27, 0.20],
		"lines": [
			"res.res_callum.line.1",
			"res.res_callum.line.2",
			"res.res_callum.line.3",
		],
		"sched": {"day": [108.0, -63.0], "dusk": [116.0, -52.0], "night": [109.0, -65.0]},
		"bucket": {
			"dusk": ["res.res_callum.dusk.1", "res.res_callum.dusk.2"],
			"night": ["res.res_callum.night.1", "res.res_callum.night.2"],
		},
		"note": "res.res_callum.note",
		"steps": [
			{"id": "flock_day", "condition": "at_start",
			 "ask": [
			 		"res.res_callum.step.flock_day.ask.1",
			 		"res.res_callum.step.flock_day.ask.2",
			 	],
			 "reply": [
			 		"res.res_callum.step.flock_day.reply.1",
			 		"res.res_callum.step.flock_day.reply.2",
			 	]},
			{"id": "weather_reading", "condition": "found_count_in_region:moor>=3",
			 "ask": [
			 		"res.res_callum.step.weather_reading.ask.1",
			 		"res.res_callum.step.weather_reading.ask.2",
			 	],
			 "reply": [
			 		"res.res_callum.step.weather_reading.reply.1",
			 		"res.res_callum.step.weather_reading.reply.2",
			 	],
			 "keepsake": "res.res_callum.step.weather_reading.keepsake",
			 "provenance": "res.res_callum.step.weather_reading.provenance",
			 "gift": "keepsake_only"},
		]},
	{"id": "res_rowan", "name": "res.res_rowan.name", "region": "moor", "role": "res.res_rowan.role",
		"x": 88.0, "z": -72.0, "shirt": [0.38, 0.30, 0.26], "hat": [0.22, 0.18, 0.16],
		"lines": [
			"res.res_rowan.line.1",
			"res.res_rowan.line.2",
			"res.res_rowan.line.3",
		],
		"sched": {"day": [88.0, -72.0], "dusk": [94.0, -78.0], "night": [106.0, -60.0]},
		"bucket": {
			"dusk": ["res.res_rowan.dusk.1", "res.res_rowan.dusk.2"],
			"night": ["res.res_rowan.night.1", "res.res_rowan.night.2"],
		},
		"note": "res.res_rowan.note",
		"steps": [
			{"id": "cut_line", "condition": "at_start",
			 "ask": [
			 		"res.res_rowan.step.cut_line.ask.1",
			 		"res.res_rowan.step.cut_line.ask.2",
			 	],
			 "reply": [
			 		"res.res_rowan.step.cut_line.reply.1",
			 		"res.res_rowan.step.cut_line.reply.2",
			 	]},
			{"id": "shared_fire", "condition": "found_discovery:moor_bothy",
			 "ask": [
			 		"res.res_rowan.step.shared_fire.ask.1",
			 		"res.res_rowan.step.shared_fire.ask.2",
			 	],
			 "reply": [
			 		"res.res_rowan.step.shared_fire.reply.1",
			 		"res.res_rowan.step.shared_fire.reply.2",
			 	],
			 "keepsake": "res.res_rowan.step.shared_fire.keepsake",
			 "provenance": "res.res_rowan.step.shared_fire.provenance",
			 "gift": "keepsake_only"},
		]},
	{"id": "res_mael", "name": "res.res_mael.name", "region": "hollow", "role": "res.res_mael.role",
		"x": -74.0, "z": 64.0, "shirt": [0.62, 0.54, 0.40], "hat": [0.30, 0.24, 0.18],
		"lines": [
			"res.res_mael.line.1",
			"res.res_mael.line.2",
			"res.res_mael.line.3",
		],
		"sched": {"day": [-74.0, 64.0], "dusk": [-70.0, 58.0], "night": [-77.0, 66.0]},
		"bucket": {
			"dusk": ["res.res_mael.dusk.1", "res.res_mael.dusk.2"],
			"night": ["res.res_mael.night.1", "res.res_mael.night.2"],
		},
		"note": "res.res_mael.note",
		"steps": [
			{"id": "first_loaf", "condition": "at_start",
			 "ask": [
			 		"res.res_mael.step.first_loaf.ask.1",
			 		"res.res_mael.step.first_loaf.ask.2",
			 	],
			 "reply": [
			 		"res.res_mael.step.first_loaf.reply.1",
			 		"res.res_mael.step.first_loaf.reply.2",
			 	]},
			{"id": "the_swing", "condition": "found_discovery:hollow_bridge",
			 "ask": [
			 		"res.res_mael.step.the_swing.ask.1",
			 		"res.res_mael.step.the_swing.ask.2",
			 	],
			 "reply": [
			 		"res.res_mael.step.the_swing.reply.1",
			 		"res.res_mael.step.the_swing.reply.2",
			 	],
			 "keepsake": "res.res_mael.step.the_swing.keepsake",
			 "provenance": "res.res_mael.step.the_swing.provenance",
			 "gift": "keepsake_only"},
		]},
	{"id": "res_odla", "name": "res.res_odla.name", "region": "hollow", "role": "res.res_odla.role",
		"x": -45.0, "z": 74.0, "shirt": [0.48, 0.55, 0.38], "hat": [0.68, 0.60, 0.44],
		"lines": [
			"res.res_odla.line.1",
			"res.res_odla.line.2",
			"res.res_odla.line.3",
		],
		"sched": {"day": [-45.0, 74.0], "dusk": [-42.0, 82.0], "night": [-48.0, 76.0]},
		"bucket": {
			"dusk": ["res.res_odla.dusk.1", "res.res_odla.dusk.2"],
			"night": ["res.res_odla.night.1", "res.res_odla.night.2"],
		},
		"note": "res.res_odla.note",
		"steps": [
			{"id": "blossom_count", "condition": "at_start",
			 "ask": [
			 		"res.res_odla.step.blossom_count.ask.1",
			 		"res.res_odla.step.blossom_count.ask.2",
			 	],
			 "reply": [
			 		"res.res_odla.step.blossom_count.reply.1",
			 		"res.res_odla.step.blossom_count.reply.2",
			 	]},
			{"id": "the_well", "condition": "found_discovery:hollow_well",
			 "ask": [
			 		"res.res_odla.step.the_well.ask.1",
			 		"res.res_odla.step.the_well.ask.2",
			 	],
			 "reply": [
			 		"res.res_odla.step.the_well.reply.1",
			 		"res.res_odla.step.the_well.reply.2",
			 	],
			 "keepsake": "res.res_odla.step.the_well.keepsake",
			 "provenance": "res.res_odla.step.the_well.provenance",
			 "gift": "keepsake_only"},
		]},
]

## M12b warmth: fifteen small interactions, three per region. Each is one prompt, one
## short line, and an animation: no journal entry, no reward, no save state. `anchor` is
## an existing discoverable id whose ground the prop stands near; `kind` picks the prop,
## the verb label and the gesture. The validator is the leash: standable ground, correct
## region, resolvable keys, exactly three per region.
const WARMTH_KINDS := ["sit", "lean", "ring", "feed", "light"]
const WARMTH := [
	{"id": "w_hut_door", "kind": "lean", "region": "isle", "anchor": "hut",
		"dx": -3.5, "dz": 2.6, "line": "warmth.w_hut_door.line"},
	{"id": "w_harbour_bell", "kind": "ring", "region": "isle", "anchor": "bell",
		"line": "warmth.w_harbour_bell.line"},
	{"id": "w_windmill", "kind": "sit", "region": "isle", "anchor": "windmill",
		"line": "warmth.w_windmill.line"},
	{"id": "w_moor_circle", "kind": "sit", "region": "moor", "anchor": "moor_circle",
		"line": "warmth.w_moor_circle.line"},
	{"id": "w_moor_splitstone", "kind": "lean", "region": "moor", "anchor": "moor_splitstone",
		"line": "warmth.w_moor_splitstone.line"},
	{"id": "w_moor_bell", "kind": "ring", "region": "moor", "anchor": "moor_bell",
		"line": "warmth.w_moor_bell.line"},
	{"id": "w_hollow_bridge", "kind": "sit", "region": "hollow", "anchor": "hollow_bridge",
		"dx": -2.0, "dz": -2.0, "line": "warmth.w_hollow_bridge.line"},
	{"id": "w_hollow_kiln", "kind": "lean", "region": "hollow", "anchor": "hollow_kiln",
		"line": "warmth.w_hollow_kiln.line"},
	{"id": "w_hollow_bell", "kind": "ring", "region": "hollow", "anchor": "hollow_bell",
		"line": "warmth.w_hollow_bell.line"},
	{"id": "w_boathouse_step", "kind": "sit", "region": "lake", "anchor": "lake_boathouse",
		"line": "warmth.w_boathouse_step.line"},
	{"id": "w_lake_lantern", "kind": "light", "region": "lake", "anchor": "lake_lantern",
		"line": "warmth.w_lake_lantern.line"},
	{"id": "w_heron_bank", "kind": "feed", "region": "lake", "anchor": "lake_patient_heron",
		"line": "warmth.w_heron_bank.line"},
	{"id": "w_north_bench", "kind": "sit", "region": "peak", "anchor": "peak_north_bench",
		"line": "warmth.w_north_bench.line"},
	{"id": "w_wind_grass", "kind": "ring", "region": "peak", "anchor": "peak_wind_grass",
		"line": "warmth.w_wind_grass.line"},
	{"id": "w_thrush_rock", "kind": "feed", "region": "peak", "anchor": "peak_windside_thrush",
		"dx": -1.2, "dz": -1.4, "line": "warmth.w_thrush_rock.line"},
]

## M12b letters: one for each of the ten original residents, arriving at the hut door
## after their story's LAST step settles, then kept on the shelf. `step` must equal the
## resident's final step id (the validator proves it); delivery is the additive save
## flag `letter:<res>`, restored to envelopes at boot like the keepsakes are.
const LETTERS := [
	{"res": "res_maren", "step": "lit_lamp",
		"header": "letter.res_maren.header", "text": "letter.res_maren.text"},
	{"res": "res_osric", "step": "square_knot",
		"header": "letter.res_osric.header", "text": "letter.res_osric.text"},
	{"res": "res_pell", "step": "the_keepers_eel",
		"header": "letter.res_pell.header", "text": "letter.res_pell.text"},
	{"res": "res_bram", "step": "the_second_ledge",
		"header": "letter.res_bram.header", "text": "letter.res_bram.text"},
	{"res": "res_nettle", "step": "the_wind_reports",
		"header": "letter.res_nettle.header", "text": "letter.res_nettle.text"},
	{"res": "res_tamsin", "step": "give_snorkel",
		"header": "letter.res_tamsin.header", "text": "letter.res_tamsin.text"},
	{"res": "res_bryn", "step": "give_lantern",
		"header": "letter.res_bryn.header", "text": "letter.res_bryn.text"},
	{"res": "res_elspeth", "step": "give_map_piece",
		"header": "letter.res_elspeth.header", "text": "letter.res_elspeth.text"},
	{"res": "res_moira", "step": "stem_post",
		"header": "letter.res_moira.header", "text": "letter.res_moira.text"},
	{"res": "res_ned", "step": "give_chart",
		"header": "letter.res_ned.header", "text": "letter.res_ned.text"},
]


static func letter_for(res_id: String) -> Dictionary:
	## The letter an original resident writes when their story ends, or {} for a
	## resident who never posts one (the four new neighbours keep their own counsel).
	for l in LETTERS:
		if String(l.res) == res_id:
			return l
	return {}
