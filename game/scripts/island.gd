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
	return "Nowhere"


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
	{"id": "lighthouse", "name": "The Old Lighthouse", "cat": "Places", "x": -25.0, "z": -92.0, "r": 45.0,
	"text": "Its lamp went out years ago, but the stairs are clean. Someone sweeps them every week."},
	{"id": "hut", "name": "The Cartographer's Hut", "cat": "Places", "x": 88.0, "z": 80.0, "r": 10.0,
	"text": "Home. The atlas on the desk is yours now, and it is very, very blank."},
	{"id": "windmill", "name": "The Old Windmill", "cat": "Places", "x": 18.0, "z": -48.0, "r": 11.0,
	"text": "The blades still turn. Nobody remembers who oiled them, only that someone does."},
	{"id": "stones", "name": "Standing Stones", "cat": "Places", "x": -64.0, "z": 26.0, "r": 12.0,
	"text": "Five stones, one of them warm even in the rain. Older than any map of the island."},
	{"id": "dock", "name": "The Old Dock", "cat": "Places", "x": 122.0, "z": 96.0, "r": 13.0,
	"text": "Barnacles up to the third plank. The best place to dangle your feet and think."},
	{"id": "wreck", "name": "The Broken Prow", "cat": "Places", "x": 138.0, "z": 40.0, "r": 10.0,
	"text": "A ship's nose, half a beach now. A family of crabs lives in the captain's bell."},
	{"id": "peak", "name": "Peak Overlook", "cat": "Views", "region": "peak", "x": -92.0, "z": -92.0, "r": 8.0,
	"text": "The whole island fits in one look from here. It is smaller than you thought, and better."},
	# Walked back from the northeast when Greydown Moor was added: these two belong to
	# the island's early route, and the validator fails any entry whose anchor falls inside
	# another region.
	{"id": "cliff_view", "name": "Cliff Edge", "cat": "Views", "x": 30.0, "z": -52.0, "r": 8.0,
	"text": "Wind so steady it holds your coat out like a wing. Sailbirds circle below you."},
	{"id": "bluff", "name": "The Quiet Bluff", "cat": "Views", "x": -130.0, "z": 10.0, "r": 8.0,
	"text": "Fog rolls in here like a slow tide, and the world past it simply does not exist."},
	{"id": "cove", "name": "Lantern Cove", "cat": "Views", "x": -60.0, "z": 120.0, "r": 8.0,
	"text": "At night the cove glitters: lanternfish, or stars that fell, or both."},
	{"id": "bottle", "name": "Message in a Bottle", "cat": "Curios", "x": 115.0, "z": 118.0, "r": 5.0,
	"text": "\"To whoever finds this: the soup at the harbor is worth the trip.\" Signed, nobody you know."},
	{"id": "easel", "name": "Painter's Easel", "cat": "Curios", "x": 30.0, "z": 55.0, "r": 5.0,
	"text": "An easel, a half-finished meadow, and no painter. The view matches the canvas exactly."},
	{"id": "survey", "name": "Forgotten Survey", "cat": "Curios", "x": -10.0, "z": 60.0, "r": 5.0,
	"text": "A surveyor's stake with a brass cap. Your handwriting, you realize, from a year you don't remember."},
	{"id": "glow", "name": "Glowing Meadow", "cat": "Curios", "x": -45.0, "z": -30.0, "r": 7.0,
	"text": "The grass here holds daylight and gives it back slowly, an hour after sunset."},
	{"id": "bell", "name": "Harbor Bell", "cat": "Curios", "x": 95.0, "z": 105.0, "r": 5.0,
	"text": "Rung twice a day: once for boats leaving, once for boats coming home. You can ring it too."},
	{"id": "gloves", "name": "Climber's Gloves", "cat": "Curios", "x": 26.0, "z": -44.0, "r": 5.0,
	"soft": "Hold JUMP against a cliff to climb it.",
	"text": "Chalk-soft leather, sized exactly for you, which is a little strange. The cliffs look shorter now."},
	{"id": "cloak", "name": "The Kite Cloak", "cat": "Curios", "x": -86.0, "z": 34.0, "r": 5.0,
	"soft": "Hold JUMP in the air to glide.",
	"text": "Light as a napkin, wide as a door, and clearly fond of wind. It pulls you toward the bluff."},
	{"id": "rabbit_ash", "name": "Ash the Rabbit", "cat": "Creatures", "x": 70.0, "z": 60.0, "r": 3.0,
	"text": "Grey as the path. Let you get all the way to one hop away, which for a rabbit is a hug."},
	{"id": "rabbit_moss", "name": "Moss the Rabbit", "cat": "Creatures", "x": 10.0, "z": 20.0, "r": 3.0,
	"text": "Greenish. Suspiciously greenish. You decide not to investigate."},
	{"id": "rabbit_pip", "name": "Pip the Rabbit", "cat": "Creatures", "x": -30.0, "z": 75.0, "r": 3.0,
	"text": "A kit, small as a teacup, who follows you eleven steps before noticing and bolting."},
	{"id": "moor_tower", "name": "Greydown Round Tower", "cat": "Places", "region": "moor",
		"x": 95.0, "z": -88.0, "r": 12.0,
		"text": "Built round because round sheds the wind. The top fell in the old century and the heather has been growing up through the floor ever since."},
	{"id": "moor_circle", "name": "The Heather Circle", "cat": "Places", "region": "moor",
		"x": 72.0, "z": -100.0, "r": 11.0,
		"text": "Seven stones, uneven as teeth. Stand in the middle at dusk and the pass looks like a doorway someone forgot to finish."},
	{"id": "moor_bothy", "name": "The Shepherd's Bothy", "cat": "Places", "region": "moor",
		"x": 112.0, "z": -66.0, "r": 10.0,
		"text": "Four walls, one good corner, and a door that has never once kept the weather out. Somebody still leaves a dry cup inside."},
	{"id": "moor_peat", "name": "The Peat Fire", "cat": "Places", "region": "moor",
		"x": 86.0, "z": -70.0, "r": 9.0,
		"text": "A bank of burning peat that has not been let go out in nine years. It smells of honey and matches, and it is the warmest thing on the moor."},
	{"id": "moor_lochan", "name": "Lochan Grey", "cat": "Places", "region": "moor",
		"x": 78.0, "z": -44.0, "r": 15.0,
		"text": "Six steps deep and the colour of pewter. On a still day it holds the whole sky, and you have to step around the clouds to cross it."},
	{"id": "moor_causeway", "name": "The Lantern Causeway", "cat": "Places", "region": "moor",
		"x": 58.0, "z": -46.0, "r": 12.0,
		"text": "Eighteen slabs through the pass, and a lantern post on either side. The lamplighter comes up twice a week. She says the moor deserves to know where the path is."},
	{"id": "moor_rim", "name": "The Rim Path", "cat": "Views", "region": "moor",
		"x": 130.0, "z": -105.0, "r": 10.0,
		"text": "The path runs along the top of the rim with the moor dropping away on one side and the sea on the other. Both of them, at once, which is unsettling and wonderful."},
	{"id": "moor_pass_view", "name": "Pass Overlook", "cat": "Views", "region": "moor",
		"x": 60.0, "z": -52.0, "r": 10.0,
		"text": "The one gap in the rim. Watch the causeway from here and you can see every person who has ever come up, still walking."},
	{"id": "moor_windgap", "name": "The Wind Gap", "cat": "Views", "region": "moor",
		"x": 120.0, "z": -118.0, "r": 10.0,
		"text": "Wind comes through this notch and does not slow down again. Coat on the line at the bothy dries in an hour and wears out in a year."},
	{"id": "moor_lowcloud", "name": "The Low Cloud Shelf", "cat": "Views", "region": "moor",
		"x": 68.0, "z": -124.0, "r": 10.0,
		"text": "Cloud lands here at exactly shoulder height. You can stand above it and throw heather stems down into it, which everyone does, once."},
	{"id": "moor_peakestane", "name": "Peat Stane Top", "cat": "Views", "region": "moor",
		"x": 105.0, "z": -40.0, "r": 10.0,
		"text": "The highest bit of the moor, and no kind of peak. From it you can see the lighthouse, the harbour flats, and your own hut smoke if the wind is right."},
	{"id": "moor_bell", "name": "The Drowned Bell", "cat": "Curios", "region": "moor",
		"x": 88.0, "z": -48.0, "r": 8.0,
		"text": "A bell from the loch, propped on the bank. It still rings in a hard frost, once, and the shepherds count that as the moor clearing its throat."},
	{"id": "moor_splitstone", "name": "The Split Stone", "cat": "Curios", "region": "moor",
		"x": 108.0, "z": -96.0, "r": 8.0,
		"text": "Split clean in two, the gap wide enough to put your arm in and not far enough to see the far side. Nobody agrees what split it, and nobody minds."},
	{"id": "moor_hermit", "name": "The Hermit's Shelf", "cat": "Curios", "region": "moor",
		"x": 66.0, "z": -88.0, "r": 8.0,
		"text": "A ledge under an overhang, with a dry ledge for a bed and a wet one for dishes. Whoever lived here left the dishes stacked. That is the whole story."},
	{"id": "moor_cartwheel", "name": "The Cart Wheel Bog", "cat": "Curios", "region": "moor",
		"x": 96.0, "z": -116.0, "r": 8.0,
		"text": "A wheel, hub and spokes, sinking politely. Every winter it shows a little more, every summer the peat takes it back."},
	{"id": "moor_blueglass", "name": "The Blue Glass Hollow", "cat": "Curios", "region": "moor",
		"x": 128.0, "z": -78.0, "r": 8.0,
		"text": "Sea glass, worked into the turf by a hundred winters, so the hollow is veined with blue. Children come up for it. The moor keeps most of it."},
	{"id": "moor_hares", "name": "The Hare Hollow", "cat": "Creatures", "region": "moor",
		"x": 82.0, "z": -108.0, "r": 9.0,
		"text": "A hollow full of hares that sit dead still and then go off like stones from a sling. Sit down and they forget you in four minutes."},
	{"id": "moor_herd", "name": "The Slow Herd", "cat": "Creatures", "region": "moor",
		"x": 116.0, "z": -52.0, "r": 9.0,
		"text": "Eleven moor sheep, all of them older than the bothy roof. They have decided the causeway is theirs and will not move, so you step over them."},
	{"id": "moor_grouse", "name": "The Grouse Burst", "cat": "Creatures", "region": "moor",
		"x": 62.0, "z": -76.0, "r": 9.0,
		"text": "Walk the heather wrong and twenty birds go up at once, all wings and indignation. They are sorry in about a minute and cross your path again, loudly."},
	{"id": "moor_fox", "name": "Verrin's Ledge", "cat": "Creatures", "region": "moor",
		"x": 134.0, "z": -92.0, "r": 9.0,
		"text": "The fox the lamplighter named, because it walks the rim with her and judges her step. It is always exactly one ledge ahead."},
	{"id": "hollow_mill", "name": "The Mill i' the Hollow", "cat": "Places", "region": "hollow",
		"x": -76.8, "z": 60.0, "r": 12.0,
		"text": "A wheel still on its axle with half its paddles gone, turning the race's water into nothing but noise. The sluice gate is oiled, which is the frightening part."},
	{"id": "hollow_pool", "name": "Tarn Beck Pool", "cat": "Places", "region": "hollow",
		"x": -74.2, "z": 61.6, "r": 12.0,
		"text": "The island's only fresh water: twenty-two metres of open it, brown at the edges, cold enough to hurt your shins. Everything on this flank comes here to drink at dusk."},
	{"id": "hollow_staithe", "name": "The Tilted Staithe", "cat": "Places", "region": "hollow",
		"x": -56.0, "z": 51.2, "r": 12.0,
		"text": "Four posts and two planks, leaned over the water at an angle nobody intended. The boats went years ago; the angle stayed."},
	{"id": "hollow_cave", "name": "Hermit's Cave", "cat": "Places", "region": "hollow",
		"x": -47.3, "z": 59.7, "r": 12.0,
		"text": "A scoop in the bank with a flat stone before it and a drain scratched round the lip. Whoever lived here did not expect company but made room anyway."},
	{"id": "hollow_orchard", "name": "The Wren Orchard", "cat": "Places", "region": "hollow",
		"x": -47.2, "z": 72.0, "r": 12.0,
		"text": "Nine apple trees, all of them sour, all of them still cropped every September. Nobody in the hollow drinks the juice."},
	{"id": "hollow_owl", "name": "The Owl Oak", "cat": "Curios", "region": "hollow",
		"x": -55.7, "z": 80.7, "r": 9.0,
		"text": "A split trunk with a boarded box nailed into the split and a smell under the bark. Look at it too long and something above you objects."},
	{"id": "hollow_pins", "name": "Nine Pins", "cat": "Places", "region": "hollow",
		"x": -68.0, "z": 80.8, "r": 12.0,
		"text": "Nine stones in a ring that is not quite a ring. The gap in the circuit is a cart track, and the cart track is older than the road."},
	{"id": "hollow_forge", "name": "The Cold Forge", "cat": "Places", "region": "hollow",
		"x": -76.7, "z": 72.3, "r": 12.0,
		"text": "A chimney, an anvil, and a heap of iron slag that has rusted into one grey cake. The last horse-shoe it struck is still on a wall in the harbour."},
	{"id": "hollow_dye", "name": "The Dye Pits", "cat": "Curios", "region": "hollow",
		"x": -33.0, "z": 73.8, "r": 9.0,
		"text": "Four stone troughs, still faintly blue in the seams where the rain cannot reach. There is a reason the woad grew on this side and not that."},
	{"id": "hollow_well", "name": "The Well Head", "cat": "Curios", "region": "hollow",
		"x": -39.9, "z": 86.3, "r": 9.0,
		"text": "A stone lip, an iron ring, and a tin cup on a string. The string is new. The cup has never been taken."},
	{"id": "hollow_bridge", "name": "The Log Bridge", "cat": "Places", "region": "hollow",
		"x": -51.9, "z": 94.3, "r": 12.0,
		"text": "One tree over the burn, half a foot above the water and about as wide as a shoulder. Everything crosses it. Nothing crosses it carrying anything."},
	{"id": "hollow_cross", "name": "The Blind Cross", "cat": "Places", "region": "hollow",
		"x": -66.2, "z": 95.7, "r": 12.0,
		"text": "A carved cross with its face worn to a smooth grey nothing. Someone still kneels here: the grass in front of it is worn flat and bare."},
	{"id": "hollow_kiln", "name": "The Runk Kiln", "cat": "Curios", "region": "hollow",
		"x": -79.5, "z": 90.3, "r": 9.0,
		"text": "A grass dome with a hole in its side and a scattering of blackened potatoes at the bottom. Somebody's crop, somebody's fire, nobody says whose."},
	{"id": "hollow_shelter", "name": "The Three-Wall Shelter", "cat": "Curios", "region": "hollow",
		"x": -88.8, "z": 79.4, "r": 9.0,
		"text": "Three good walls and a fourth made of weather. Built by somebody who knew exactly which way the weather comes from."},
	{"id": "hollow_hurdles", "name": "The Birch Hurdles", "cat": "Curios", "region": "hollow",
		"x": -92.0, "z": 65.4, "r": 9.0,
		"text": "A stack of woven hurdles cut this spring and laid this spring, waiting for a flock that grazes somewhere else now."},
	{"id": "hollow_bell", "name": "The Bell Clog", "cat": "Curios", "region": "hollow",
		"x": -88.3, "z": 51.5, "r": 9.0,
		"text": "A cow bell with its clapper gone, hung on a post where the wind can practise on it. It makes a sound like a door in an empty house."},
	{"id": "hollow_weir", "name": "The Eel Weir", "cat": "Curios", "region": "hollow",
		"x": -78.5, "z": 41.0, "r": 9.0,
		"text": "Wattle woven in a V across the outflow. Nobody admits to having set it. There are always eels in it."},
	{"id": "hollow_sedge", "name": "The Sedge Flat", "cat": "Views", "region": "hollow",
		"x": -65.0, "z": 36.2, "r": 9.0,
		"text": "The ground goes flat and wet and the grass stands taller than your head, and the whole hollow disappears behind you like a door."},
	{"id": "hollow_hanger", "name": "View frae the Hanger", "cat": "Views", "region": "hollow",
		"x": -50.8, "z": 38.2, "r": 9.0,
		"text": "The woodland runs down the steep side and stops dead at a line, and below the line you can see the whole south of the island, and the sea past it."},
	{"id": "hollow_otter", "name": "The Otter Raak", "cat": "Creatures", "region": "hollow",
		"x": -39.1, "z": 46.6, "r": 9.0,
		"text": "A slide of slick mud down the bank into the pool, and prints at the bottom with the toes showing. Made last night. Made more than once."},
	{"id": "hollow_herbag", "name": "The Herbag Rug", "cat": "Views", "region": "hollow",
		"x": -32.7, "z": 59.4, "r": 9.0,
		"text": "A turf raft you can stand on if you stand careful, cut through with channels of black water. It gives under your feet like a living thing breathing."},
	

	

	

	

	# Lantern Lake and Old Peak:
	# Placed on ground measured from the same height field the player walks: the grid dump
	# (tools/region_grid.gd) feeds a layout pass that matches each find to terrain it needs,
	# and validate_content.gd then re-checks every anchor, so an entry cannot claim water it
	# cannot reach, a ledge that is not there, or a region its ground does not belong to.
	{"id": "lake_drinking_flats", "name": "The Drinking Flats", "cat": "Places", "region": "lake",
		"x": -26.0, "z": 96.0, "r": 10.0,
		"text": "At dusk the whole flat goes from sand to a clutter of small mouths; the thin ones are herons, the thick ones deer. Stand long enough and the waterline comes."
	},
	{"id": "lake_wet_stair", "name": "The Wet Stair", "cat": "Places", "region": "lake",
		"x": 22.0, "z": 96.0, "r": 10.0,
		"text": "Seven steps from the bank to the water, each one worn thin at the middle. The seventh is always wet, which the stairs take for an insult and stand on anyway."
	},
	{"id": "lake_boathouse", "name": "The Boathouse", "cat": "Places", "region": "lake",
		"x": -2.0, "z": 116.0, "r": 10.0,
		"text": "Open-roofed, with one boat still in the water and the oars crossed inside the way that means somebody was coming back. The water has been taking it in to the middle of the seat all season without a word about bailing."
	},
	{"id": "lake_ferry", "name": "The Marsh Ferry", "cat": "Places", "region": "lake",
		"x": -14.0, "z": 76.0, "r": 10.0,
		"text": "A sculler leaning on its leaning pole, its rope run to the bank and ending in one clean cut. It crosses three times a day, right on the hour, without anybody aboard."
	},
	{"id": "lake_stilt_walk", "name": "The Stilt Walk", "cat": "Places", "region": "lake",
		"x": 10.0, "z": 116.0, "r": 10.0,
		"text": "Planks laid high enough to look down on wiggles, and the piles worn smooth in two lines, one for feet and one for knees. Cross slow, and the third plank sings before it will take you."
	},
	{"id": "lake_headland_ledge", "name": "The Headland Ledge", "cat": "Places", "region": "lake",
		"needs": "climb",
		"x": 32.0, "z": 96.0, "r": 10.0,
		"text": "A knoll at the far end of the lake that ends in a small cliff, and a ledge at the top as level as a tabletop. From it the whole lake lies out a flat coin in your hand, and the lighthouse looks leaned over by a few degrees."
	},
	{"id": "lake_drowned_crown", "name": "The Drowned Crown", "cat": "Views", "region": "lake",
		"needs": "climb",
		"x": 4.0, "z": 74.0, "r": 8.0,
		"text": "The drowned oak is dead to the waterline and the top is still living, and the top climbs clean with little hold. The marsh and the lake and the lighthouse: the world with the middle removed."
	},
	{"id": "lake_reed_channel", "name": "The Reed Channel", "cat": "Views", "region": "lake",
		"needs": "swim",
		"x": 8.0, "z": 106.0, "r": 7.0,
		"text": "The lane between the two reedbeds pinches to two arm-spans wide and keeps it for a long way. Above your head the whole lake is open, and the sound of it is different, like it is leaning in to listen."
	},
	{"id": "lake_shallow_shelf", "name": "The Shallow Shelf", "cat": "Views", "region": "lake",
		"needs": "swim",
		"x": -20.0, "z": 124.0, "r": 7.0,
		"text": "Past the middle the bottom comes up to a shelf of white gravel and the sun reaches the whole way to it. The fish stand on the shelf in a neat row and will watch you leave before they move."
	},
	{"id": "lake_deep_hole", "name": "The Deep Hole", "cat": "Views", "region": "lake",
		"needs": "swim",
		"x": 2.0, "z": 102.0, "r": 7.0,
		"text": "One patch of water in the middle of the lake that simply takes the sky in, and the cold of it comes up your legs as you swim over. Something large goes through there once a day and is, it turns out, twice."
	},
	{"id": "lake_drowned_cow", "name": "Drowned Cow", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": -8.0, "z": 104.0, "r": 7.0,
		"text": "The drowned cow is straight up the lake, and the water over her is so clear the sun goes straight through. The fish have adopted her ribs, and the ducks remain unconvinced."
	},
	{"id": "lake_loaf", "name": "The Loaf", "cat": "Curios", "region": "lake",
		"x": -36.0, "z": 96.0, "r": 6.0,
		"text": "A loaf at the waterline of the shore, half bread and half lake. The ducks have considered it at length and the loaf is still going."
	},
	{"id": "lake_mending_net", "name": "The Mending Net", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": -6.0, "z": 126.0, "r": 7.0,
		"text": "A net in the water with a braided brim, the mends knotted small as a dog's eye, one per day. The mender's horse left next to it, still warm, which the reeds seem to think is the whole of the story."
	},
	{"id": "lake_underwater_table", "name": "The Underwater Desk", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": 0.0, "z": 88.0, "r": 7.0,
		"text": "Three flat stones in the shallows worn like a person sat on them every day. One has an inkwell on it, and another a blackened map of this very island, slightly wrong at the shore."
	},
	{"id": "lake_lantern", "name": "The Lake Lantern", "cat": "Curios", "region": "lake",
		"needs": "night",
		"x": 16.0, "z": 80.0, "r": 6.0,
		"text": "A post set up in the water with a lamp over the top of it, lit at dusk and burning the same colour every night. Nobody comes to trim it, which is the whole point, the lake is quiet because it is being watched."
	},
	{"id": "lake_sunken_garden", "name": "The Sunken Garden", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": 6.0, "z": 94.0, "r": 7.0,
		"text": "A row of flower pots sunk in the shallows, properly planted, actually growing, where the light still manages to reach. In spring the pots bloom underwater and the fish treat it exactly as it is."
	},
	{"id": "lake_blue_sweater", "name": "The Blue Sweater", "cat": "Curios", "region": "lake",
		"x": -30.0, "z": 86.0, "r": 6.0,
		"text": "The drying rack leans over the water with a single blue sweater on it and a drying mark on the hook still. Whoever left it has gone somewhere that counts as reason."
	},
	{"id": "lake_lily_field", "name": "The Waterlily Field", "cat": "Curios", "region": "lake",
		"needs": "night",
		"x": 26.0, "z": 86.0, "r": 6.0,
		"text": "The lilies at the lake's rim, which all go under at dusk as one. Out at night the whole field is a set of shut mouths, and the irised seams are the only red for a mile."
	},
	{"id": "lake_heron_reeds", "name": "The Heron Reeds", "cat": "Curios", "region": "lake",
		"x": -18.0, "z": 114.0, "r": 6.0,
		"text": "Some of the reeds lean a few degrees east; those are the ones the heron has slept in, and the others stand straight. Read them in September and the lean has moved by spring."
	},
	{"id": "lake_water_cushion", "name": "The Water Cushion", "cat": "Curios", "region": "lake",
		"x": -24.0, "z": 106.0, "r": 6.0,
		"text": "A mat of round leaves thick enough to take your weight if you step in the middle and no further. The ducklings are trained on it, and you will be too, once."
	},
	{"id": "lake_patient_heron", "name": "The Patient Heron", "cat": "Creatures", "region": "lake",
		"x": 20.0, "z": 106.0, "r": 7.0,
		"text": "A grey heron in the shallows that has not moved since before you woke. The fish under its tail are lying down, and you see it off with a bow, which is not a rule but a custom."
	},
	{"id": "lake_boathouse_pike", "name": "The Boathouse Pike", "cat": "Creatures", "region": "lake",
		"needs": "swim",
		"x": 8.0, "z": 100.0, "r": 7.0,
		"text": "The large pike sits in the post-shadow under the boathouse and has never once come to the shore. It watches the boats come in, and that appears to be its whole job, and it is very good at it."
	},
	{"id": "lake_locksmith", "name": "The Locksmith", "cat": "Creatures", "region": "lake",
		"x": 14.0, "z": 70.0, "r": 7.0,
		"text": "The beaver dammed the little burn that runs in about four metres short of the lake, and the overflow now runs onto the reedbed as a long slow porch. It has been seen standing on its own dam looking back at the water like a person checking its work."
	},
	{"id": "lake_fireflies", "name": "The Firefly Shoal", "cat": "Creatures", "region": "lake",
		"needs": "night",
		"x": -4.0, "z": 68.0, "r": 7.0,
		"text": "The fireflies come up out of the reeds in thin columns and sit on the surface of the water, and when one drops another takes its place. Stand low enough and you cannot tell which are in the sky and which are in the lake."
	},
	{"id": "lake_night_choir", "name": "The Night Choir", "cat": "Creatures", "region": "lake",
		"needs": "night",
		"x": -28.0, "z": 76.0, "r": 7.0,
		"text": "A line of frogs along the long shore that start together, all one note, which is the part that gets you. Stand still in the water for a minute and they stop, and you both admit it."
	},
	{"id": "peak_tide_mouth", "name": "The Tide Mouth", "cat": "Places", "region": "peak",
		"needs": "lantern",
		"x": -58.0, "z": -82.0, "r": 10.0,
		"text": "The mouth of the sea caves, a black waterline just above the tideline, and inside the steps are cut, not worn. With the lantern you can read the tread edges and count them, and the count says they are not enough to stop you coming back."
	},
	{"id": "peak_undercut_gallery", "name": "The Undercut Gallery", "cat": "Places", "region": "peak",
		"needs": "lantern",
		"x": -70.0, "z": -63.0, "r": 10.0,
		"text": "A long low gallery under the sea caves, the floor held by a line of steps the water has polished. Walk with your eyes on the wall and it holds; when the water moves above, the roof makes a sound that is almost polite."
	},
	{"id": "peak_low_passage", "name": "The Low Passage", "cat": "Curios", "region": "peak",
		"needs": "lantern",
		"x": -64.0, "z": -72.0, "r": 6.0,
		"text": "A passage so low you cross it on hands and knees, the floor warm from the sea far below. Halfway in, the wall gains a row of small exact notches cut to be steps, and they are either a cat's size or a child's, and both of those are the same thing."
	},
	{"id": "peak_painted_vault", "name": "The Painted Vault", "cat": "Places", "region": "peak",
		"needs": "lantern",
		"x": -62.0, "z": -66.0, "r": 10.0,
		"text": "A high chamber whose ceiling is painted: the island, the sea, and a grin of sky lit green with a lamp light no one has touched since the paint went on. The painter was lying on their back that long, and the arm of the island is a little wrong, and no one has corrected it."
	},
	{"id": "peak_ledger_wall", "name": "The Ledger Wall", "cat": "Curios", "region": "peak",
		"needs": "lantern",
		"x": -56.0, "z": -68.0, "r": 6.0,
		"text": "Small wooden ledges nailed up the cave wall, one for each winter, and each one holds a leaf and a tally scratched in chalk. Every leaf says calm sky, and the hand gets surer, and surer, and surer."
	},
	{"id": "peak_still_water", "name": "The Still Water", "cat": "Views", "region": "peak",
		"needs": "lantern",
		"x": -54.0, "z": -74.0, "r": 8.0,
		"text": "The sea comes in here and stops at a lip, and it sits so still you could read your name out of it. Under the lantern it holds the sky, your lamp and your face all at once, and you stay a little longer than you meant to."
	},
	{"id": "peak_nail_line", "name": "The Nail Line", "cat": "Curios", "region": "peak",
		"needs": "lantern",
		"x": -60.0, "z": -77.0, "r": 6.0,
		"text": "A run of iron pegs set into the cave wall, spaced like a drum and drawn tighter where the rock narrows. The last one is new-iron, and it points the way out, which is the kindest thing in the mountain."
	},
	{"id": "peak_gallery_bats", "name": "The Gallery Bats", "cat": "Creatures", "region": "peak",
		"needs": "lantern",
		"x": -60.0, "z": -70.0, "r": 7.0,
		"text": "They roost in the top gallery, hung in tight rows like a room of small and very polite elders. One of them has a white stripe down his back and he leads the lot now and then, like a head borrower who got in early."
	},
	{"id": "peak_sunday_seal", "name": "The Sunday Seal", "cat": "Creatures", "region": "peak",
		"needs": "lantern",
		"x": -66.0, "z": -68.0, "r": 7.0,
		"text": "He came in with the sea one Sunday and never went out with it again. He shows up at the cave mouth on the high water and, when you pass with the lantern, he turns his face toward the light and asks for nothing."
	},
	{"id": "peak_summit_path", "name": "The Summit Path", "cat": "Places", "region": "peak",
		"needs": "climb",
		"x": -110.0, "z": -81.0, "r": 10.0,
		"text": "A stone stair cut into the north face, closed for a long time by a bar of rock that fitted its socket like a hand in a glove. The bar is out now, and the steps are worn by a great many more feet than any atlas accounts for."
	},
	{"id": "peak_observatory", "name": "The Old Observatory", "cat": "Views", "region": "peak",
		"needs": "survey",
		"x": -90.0, "z": -103.0, "r": 8.0,
		"text": "The dome is open to the sky, the lens is clean, and the eye has been aimed at one exact patch of that sky for as long as anyone kept the place lit. There is a chair, and the seat is worn shiny at the one spot that looks out over the widest of the island's sky."
	},
	{"id": "peak_razor_edge", "name": "The Razor Edge", "cat": "Views", "region": "peak",
		"needs": "climb",
		"x": -136.0, "z": -95.0, "r": 8.0,
		"text": "A ridge of rock a hand's width over, with the cloud shelf on both sides, deep enough to hear but not to see. The wind over it holds steady as a wall, and the crossing feels less like walking than being agreed with."
	},
	{"id": "peak_kettle_ledge", "name": "The Kettle Ledge", "cat": "Places", "region": "peak",
		"needs": "climb",
		"x": -80.0, "z": -71.0, "r": 10.0,
		"text": "A ledge cut in three steps above the sea caves, wide enough for a lean and a kettle. The tide takes no notice of it at all, it is a green wall face-down all day and a good place to think, and the birds up on the spine judge your footwork from above."
	},
	{"id": "peak_bolt_step", "name": "The Bolt Step", "cat": "Curios", "region": "peak",
		"needs": "climb",
		"x": -122.0, "z": -91.0, "r": 6.0,
		"text": "Grips cut square into the rock, thumb-exact, one after another up as far as the eye can read, laid by a steady hand. The last one, just below the smooth ledge where they stop, is worn flat, and it is not your size."
	},
	{"id": "peak_small_grip", "name": "The Small Grip", "cat": "Curios", "region": "peak",
		"needs": "climb",
		"x": -98.0, "z": -67.0, "r": 6.0,
		"text": "Grips in the rock a child's hand apart, leading up to a tuft of the wind grass. The last one is worn shiny, the way a key wears a lock, and that is someone's whole story and a good one."
	},
	{"id": "peak_cloud_box", "name": "The Cloud Box", "cat": "Curios", "region": "peak",
		"needs": "climb",
		"x": -104.0, "z": -74.0, "r": 6.0,
		"text": "A cedar box on a cairn at the top of the ridge, still dry, holding a log book in a case of oiled hide. The ink smudged long ago but the dates are exact, and every entry is two words: clear, seen."
	},
	{"id": "peak_kite_line", "name": "The Kite Line", "cat": "Views", "region": "peak",
		"needs": "glide",
		"x": -84.0, "z": -86.0, "r": 8.0,
		"text": "A shelf where the wind fills, aimed straight at the ridge, with a chalked takeoff point worn to a groove by takeoffs. Stand on the mark and step off, and the line asks nothing of you but the landing: the other end of it is exactly the north bench."
	},
	{"id": "peak_cloud_gate", "name": "The Cloud Gate", "cat": "Views", "region": "peak",
		"needs": "glide",
		"x": -94.0, "z": -88.0, "r": 8.0,
		"text": "The last steep gap on the way to the top, where the cloud fills the gap whole and the out is a two-foot window of blue. A glider finds the drift through it; walkers go around the long way and say nothing about it, which is the right thing to do."
	},
	{"id": "peak_windside_thrush", "name": "The Wind-Side Thrush", "cat": "Creatures", "region": "peak",
		"x": -46.0, "z": -95.0, "r": 7.0,
		"text": "A thin cliff bird that sings on the far side of the wind, so the sound reaches you from the last place you heard it. You turn once and it is gone, and the note you last caught is still getting out."
	},
	{"id": "peak_wind_grass", "name": "The Wind Grass", "cat": "Curios", "region": "peak",
		"x": -116.0, "z": -117.0, "r": 6.0,
		"text": "Blades so thin that the wind goes through them and leans them, all one way, all year. There is one day in August when the lot stands straight, and nobody on the island has agreed why, or minds."
	},
	{"id": "peak_clock_lichen", "name": "The Clock Lichen", "cat": "Curios", "region": "peak",
		"x": -128.0, "z": -101.0, "r": 6.0,
		"text": "A grey-green lichen that grows in slow rings, one ring to two years, keeping time like an honest dial. The newest ring is still wet, and the rest of the cliff is older than the library of it."
	},
	{"id": "peak_cold_chimney", "name": "The Cold Chimney", "cat": "Curios", "region": "peak",
		"x": -76.0, "z": -131.0, "r": 6.0,
		"text": "A chimney of three stones on the west shoulder, soot-black inside, never high enough to do anything. Someone, right up here, put the last fire out in the winter and left it to the west wind, and the stones still hold their shape."
	},
	{"id": "peak_north_bench", "name": "The North Bench", "cat": "Views", "region": "peak",
		"x": -86.0, "z": -64.0, "r": 8.0,
		"text": "A bench cut into the north slope facing the widest patch of sky anywhere on the island. The seat is worn flat in one exact place and a little deeper in the middle, and whoever sat here was not waiting for anything with a name."
	},
	{"id": "peak_sky_loop", "name": "The Sky Loop", "cat": "Views", "region": "peak",
		"x": -50.0, "z": -111.0, "r": 8.0,
		"text": "Wind has worn a clean loop through the cliff rocks, and through the loop the north sky comes out in a small square. There is one evening a year when you can stand so only the sky shows in it, and everything else is out of the frame, for once."
	},
	{"id": "peak_night_slate", "name": "The Night Slate", "cat": "Curios", "region": "peak",
		"x": -132.0, "z": -111.0, "r": 6.0,
		"text": "A slate slab propped just south of the stair, in the full sun, notched in four long columns. You count them before you ask what they are: each one a night when the sky ran green, and someone up here said so."
	},
	{"id": "post_moor", "name": "Third Survey Post", "cat": "Places", "region": "moor",
		"x": 65.0, "z": -31.0, "r": 10.0,
		"text": "A stone post with a brass cap, set knee-deep in heather. Someone stood here with a theodolite and a great deal of patience, and then stood somewhere else."
	},
	{"id": "post_hollow", "name": "Fourth Survey Post", "cat": "Places", "region": "hollow",
		"x": -36.0, "z": 84.0, "r": 10.0,
		"text": "The post that fixes the tarn's height. The brass has gone green, but the number cut into it is still the honest one."
	},
	{"id": "post_lake", "name": "Fifth Survey Post", "cat": "Places", "region": "lake",
		"x": 18.0, "z": 122.0, "r": 10.0,
		"text": "Driven into the marsh at the lake's edge so the water level could be argued about properly. It has won every argument since."
	},
	{"id": "post_peak", "name": "First Survey Post", "cat": "Places", "region": "peak",
		"needs": "climb",
		"x": -96.0, "z": -79.0, "r": 10.0,
		"text": "The zero the whole island was measured from, on a shelf of rock with a sighting notch. Look through it and the harbour fits exactly, which is either engineering or stubbornness."
	},
	{"id": "peak_old_glass", "name": "The Spare Lens", "cat": "Curios", "region": "peak",
		"needs": "lantern",
		"x": -62.0, "z": -84.0, "r": 6.0,
		"text": "A crate of packing straw and one disc of glass the size of a dinner plate. Held up to the lamp it throws the cave wall into the far corner of the room."
	},
	{"id": "peak_swift_ledge", "name": "The Keeper's Ledge", "cat": "Views", "region": "peak",
		"needs": "glide",
		"x": -74.0, "z": -94.0, "r": 8.0,
		"text": "A ledge with a rope groove worn into its lip and a roof below it, three seconds away. The keepers had a fast way down and no interest in explaining it to visitors."
	},
	{"id": "lake_spring_holes", "name": "The Boils", "cat": "Curios", "region": "lake",
		"x": -16.0, "z": 66.0, "r": 6.0,
		"text": "Three places where the lake boils up cold and clear: fresh water pushing out through the lake bed. On a flat calm the ripples never stop, and the ducks hold station over them."
	},
	{"id": "lake_drowned_fence", "name": "The Drowned Fence", "cat": "Curios", "region": "lake",
		"needs": "swim",
		"x": 6.0, "z": 88.0, "r": 7.0,
		"text": "Stubs in a straight line under the water, five of them, with a bar still lashed to the third. Someone fenced a field that is now the middle of a lake, and the fence is holding."
	},
	{"id": "stamina_1", "name": "The Keeper's Brine Flask", "cat": "Curios", "region": "peak",
		"x": -108.0, "z": -125.0, "r": 6.0,
		"text": "Sealed with wax and still half full. It tastes of salt and heather and does exactly what the label promises: the next climb feels shorter than the last."
	},
	{"id": "stamina_2", "name": "Heather Flask", "cat": "Curios", "region": "moor",
		"x": 106.0, "z": -26.0, "r": 6.0,
		"text": "Buried in a peat pot at the pass, where someone knew a tired walker would come through. The cork is soft and the contents are strong."
	},
	{"id": "stamina_3", "name": "The Miller's Tin", "cat": "Curios", "region": "hollow",
		"x": -76.0, "z": 94.0, "r": 6.0,
		"text": "A miller's working tin, tucked in the mill's sluice where the damp cannot follow. There is a thumbprint in the lid that has been polished for decades."
	},
	{"id": "stamina_4", "name": "Reed-Cutter's Bottle", "cat": "Curios", "region": "lake",
		"x": -34.0, "z": 106.0, "r": 6.0,
		"text": "Left on the stilt walk where the cutting gets hard. Reed-cutters drink it weak and walk further than anyone on the island."
	},
	{"id": "stamina_5", "name": "Second Wind, Bottled", "cat": "Curios", "region": "isle",
		"x": -36.0, "z": 94.0, "r": 6.0,
		"text": "A pharmacy bottle with a hand-written label and no apology. It is disgusting, and it works, and the person who made it clearly did not need to sell it."
	},
	{"id": "stamina_6", "name": "The Glassblower's Mistake", "cat": "Curios", "region": "isle",
		"x": 20.0, "z": 70.0, "r": 6.0,
		"text": "A bottle that came out crooked and was kept anyway. The knot in the glass sits exactly under your palm when you hold it, which is why it was kept."
	},
]


# Regions the journal and atlas know about. Membership is decided by region_at(), so a point can
# only ever be in one region and the journal counts cannot double-count by accident.
const REGIONS := [
	{"id": "isle", "name": "Drift Isle", "x": 0.0, "z": 0.0, "r": 132.0,
	"blurb": "Lighthouse, harbour, and the peak that watches both."},
	{"id": "moor", "name": "Greydown Moor", "x": 95.0, "z": -85.0, "r": MOOR_R,
	"blurb": "Heather upland behind a single pass. Colder, quieter, older."},
	{"id": "hollow", "name": "Wren Hollow", "x": -62.0, "z": 66.0, "r": HOLLOW_R,
	"blurb": "A wet, wooded bowl: alder, bracken, and a tarn that never drains."},
	{"id": "lake", "name": "Lantern Lake", "x": LAKE.x, "z": LAKE.y, "r": LAKE_R,
	"blurb": "Fresh water, reed channels, and everything on the island comes here to drink at dusk."},
	{"id": "peak", "name": "Old Peak", "x": PEAK.x, "z": PEAK.y, "r": PEAK_R,
	"blurb": "Sea caves, a dark way up, and the old observatory above the cloud."},
	

	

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
	{"id": "res_maren", "name": "Maren the Lamplighter", "x": 110.0, "z": 91.0,
	 "shirt": [0.72, 0.34, 0.27], "hat": [0.28, 0.22, 0.17],
	 "lines": [
		"You are the one the tide brought in. Well. The tide brings everyone eventually.",
		"I light the lamp every evening. Not because it is dark, mind. Because someone should.",
		"If you find your way up the cliff, look back before dark. The light is the only clock out here that keeps honest time.",
		"Come back when the lamp is lit. I will save you the warm end of the bench."],
	 "note": "Keeps the harbor lamp lit every evening, on principle.",
	 "steps": [
		 {"id": "harbor_light", "condition": "at_start",
		  "ask": ["You are the one the tide brought in. Well. The tide brings everyone eventually.", "I light the lamp every evening. Not because it is dark, mind. Because someone should.", "There is an older lamp on the island, gone out years before my time. The Old Lighthouse, on the north. It still deserves a visitor."],
		  "reply": ["Go on then. Stand under the dead glass and look up through it at the sky.", "And come back with an opinion. I have kept that lamp alone long enough to want one."]},
		 {"id": "old_light", "condition": "found_discovery:lighthouse",
		  "ask": ["Well. You stood under it. What did the dead glass look like, from the floor?", "I ask because I have never climbed it myself, and I am too old to start without being asked nicely."],
		  "reply": ["I will tell you what it looked like from here: out. A lamp that is out is not a dead thing. It is a thing waiting its turn."]},
		 {"id": "lit_lamp", "condition": "night_and_at:lighthouse",
		  "ask": ["You went back after dark. I could see you from the harbor; you waved at nothing in particular.", "Take this off the shelf by my bed. A lamp does not keep itself lit out of duty. It keeps itself lit out of company."],
		  "reply": ["That is the wick-trimmer, and it is yours. Mine is older than the argument it is good at.", "Light the lamp every evening. Not because it is dark. Because someone should, and now it can be two someones."],
		  "keepsake": "Maren's wick-trimmer, brass gone soft as cloth",
		  "gift": "keepsake_only"}]},
	{"id": "res_osric", "name": "Osric the Dockwright", "x": 124.0, "z": 100.0,
	 "shirt": [0.28, 0.46, 0.52], "hat": [0.86, 0.78, 0.58],
	 "lines": [
		"Careful on the third plank. It sings before it gives, so listen and step over.",
		"The wreck past the point gave us the timber. We gave it our name. Even trade.",
		"Rope is only rope until someone needs it. Then it is the whole world, thin as it is.",
		"If you mend anything on this island, mend it twice. The weather counts in halves."],
	 "note": "Built and mends the dock; names every timber after the wreck that gave it.",
	 "steps": [
		 {"id": "timber_tally", "condition": "at_start",
		  "ask": ["Careful on the third plank. It sings before it gives, so listen and step over.", "Every timber on this dock is named after the wreck that gave it. I keep the tally on a slate in the shed.", "The wreck past the point is the biggest name and the one I have never seen for myself. The Broken Prow, they call it now, as if it were furniture."],
		  "reply": ["Go and stand by it. Count what is still ship in it, and come back and tell me if the name still fits."]},
		 {"id": "prow_count", "condition": "found_discovery:wreck",
		  "ask": ["Well. Still a ship, then, or what does the tide think?", "Take the tally slate off the nail. A name you have seen for yourself is the only kind worth writing down."],
		  "reply": ["Put the date against the name. Not for me. For whoever mends this dock after my hands are done with it."]},
		 {"id": "square_knot", "condition": "found_count_in_region:isle>=4",
		  "ask": ["Four of this island found and you have not once come to me for a knot. I am hurt. Here is one anyway.", "Take it. It is the knot I tie on anything that matters twice."],
		  "reply": ["Rope is only rope until someone needs it. You know that now. That is the whole story of rope."],
		  "keepsake": "Osric's square knot, tied in a fathom of hard-laid rope and cut from the dock",
		  "gift": "keepsake_only"}]},
	{"id": "res_pell", "name": "Pell the Soup-Keeper", "x": 96.0, "z": 96.0,
	 "shirt": [0.86, 0.68, 0.30], "hat": [0.34, 0.30, 0.26],
	 "lines": [
		"Sit. Eat. You can tell your story afterwards, and it will be a better one with soup in it.",
		"Whoever wrote that note about my soup, they were understating it, and I have not forgiven them.",
		"Root, water, patience. That is the recipe. The rest is walking around an island being hungry.",
		"Pot is always on. Even for the gulls, especially for the rude ones."],
	 "note": "Keeps the harbor pot on all day; takes issue with the note about her soup.",
	 "steps": [
		 {"id": "pot_always_on", "condition": "at_start",
		  "ask": ["Sit. Eat. You can tell your story afterwards, and it will be a better one with soup in it.", "Root, water, patience. That is the recipe. The rest is walking around an island being hungry.", "The pot has been on since before you woke up. That is not hospitality, it is a schedule. Mind the difference."],
		  "reply": ["When you have walked far enough to be properly hungry rather than merely early, come back.", "And bring me word of what the island is doing in the hollow. I keep the fire. I like to know who is keeping the rest."]},
		 {"id": "word_from_the_hollow", "condition": "found_discovery:hollow_mill",
		  "ask": ["The mill in the hollow, is the wheel still turning? And do not be kind. Kind soup tastes of nothing.", "There was a miller there once who mended with tar and prayed with rust. His wheel either turns or it does not."],
		  "reply": ["So the hollow still earns its bread, even without the miller. Very well. The pot is bigger than he was.", "One more thing, and then I am done at you for the day. There is a weir in that hollow, sticks in a bend. They keep eel in it."]},
		 {"id": "the_keepers_eel", "condition": "found_discovery:hollow_weir",
		  "ask": ["An eel out of that weir would be a day's work in a pot, and I have not asked anyone for anything in years.", "If there is one still keepered in it, tied with bass rope and marked with a slate, then the schedule holds, and the pot is welcome to it."],
		  "reply": ["Aye, that is the mark. That is a keeper's eel, and this soup has waited long enough for it.", "Take the wooden ladle off the hook. It has stirred four thousand pots and it knows a good cook when it is handed over."],
		  "keepsake": "Pell's soup ladle, one thumb-worn handle, scorched on the flat side",
		  "gift": "keepsake_only"}]},
	{"id": "res_bram", "name": "Bram the Rope-Climber", "x": 84.0, "z": 78.0,
	 "shirt": [0.42, 0.55, 0.34], "hat": [0.20, 0.18, 0.16],
	 "lines": [
		"You have the look of someone who has been staring at a cliff face. Good. They wait for you.",
		"Hands on the rock, not the rope. The rope is a promise, the rock is a fact.",
		"Your wind runs out faster than your arms do. Climb to the ledge, stop, breathe, then look down. That is the whole trick.",
		"Go on. The stone will not climb itself, and it is a very good day to be up it."],
	 "note": "Teaches the cliff: hands on the rock, rest at the ledge, then look down.",
	 "steps": [
		 {"id": "hands_on_rock", "condition": "at_start",
		  "ask": ["You have the look of someone who has been staring at a cliff face. Good. They wait for you.", "Hands on the rock, not the rope. The rope is a promise, the rock is a fact.", "There is a pair of gloves on this island, put where gloves ought to be by someone who thought ahead. I have never been up as far as the thinking."],
		  "reply": ["Climb to the ledge, stop, breathe, then look down. That is the whole trick, and I will not sell you the rest of it.", "When you have the gloves on your hands, come and say so. I will know without you saying it."]},
		 {"id": "gloves_on", "condition": "found_discovery:gloves",
		  "ask": ["Grips in the rock, a child's hand apart, and a tuft of the wind grass at the end of them.", "You have been up the wall. That is the trick and that is the whole of the lesson; the gloves are only the receipt."],
		  "reply": ["Do not thank me for the instruction. Thank whoever hid the kit, and return the favor with someone else's hands."]},
		 {"id": "the_second_ledge", "condition": "found_count_in_region:isle>=4",
		  "ask": ["Four of this island and one of them was vertical, or I miss my guess of you.", "I tied this off at the top of my last climb and never cut it down. A rope with nothing tied to it is just weather waiting."],
		  "reply": ["It is yours. Tie it where it will help the next person look down and enjoy it.", "Go on now. The stone will not climb itself, and it is a very good day to be up it."],
		  "keepsake": "Bram's rope coil, weather-grey, tied off with the second ledge at the end of it",
		  "gift": "keepsake_only"}]},
	{"id": "res_nettle", "name": "Nettle of the Gull Whistle", "x": 116.0, "z": 74.0,
	 "shirt": [0.55, 0.40, 0.62], "hat": [0.90, 0.88, 0.82],
	 "lines": [
		"That whistle is not for the gulls. It is for me, so I remember I am standing on the edge on purpose.",
		"Falling is easy. Falling sideways takes practice and a bit of cloth.",
		"Watch how the birds drop before they turn. They are reading the same air you are about to stand on.",
		"Jump with your back to the wind and keep your feet quiet. The island catches anyone patient."],
	 "note": "Reads the air off a gull whistle; taught the island to glide instead of fall.",
	 "steps": [
		 {"id": "reading_the_air", "condition": "at_start",
		  "ask": ["That whistle is not for the gulls. It is for me, so I remember I am standing on the edge on purpose.", "Falling is easy. Falling sideways takes practice and a bit of cloth.", "There is a cloak on the west of this island, cut for the wind and not for the weather, whatever the rack in the hut says."],
		  "reply": ["Jump with your back to the wind and keep your feet quiet. The island catches anyone patient.", "Find the cloak. Come back when it is on and the wind has had its argument with you."]},
		 {"id": "cloak_found", "condition": "found_discovery:cloak",
		  "ask": ["Well. It fits, and it has not turned you into a kite, which is the usual first result.", "Watch how the birds drop before they turn. They are reading the same air you are about to stand on."],
		  "reply": ["Hold it like it is a shelf, not a flag. The air under a shelf will hold a whole person, mostly."]},
		 {"id": "the_wind_reports", "condition": "found_count_in_region:isle>=4",
		  "ask": ["Four of this island, and I expect at least one of them was arrived at from the wrong side of a gap.", "Take the whistle. It is not for the gulls, and I have never successfully convinced anyone of that."],
		  "reply": ["It is for you, so you remember you are standing on the edge on purpose. Same reason it was for me.", "Blow it once at the top of anything and I will hear you from the harbor, and be smug about it."],
		  "keepsake": "Nettle's gull whistle, bone, taped at the mouth where her teeth sit",
		  "gift": "keepsake_only"}]},
	

	

	

	

	

	

	# The five who arrived with the lake and the peak: each carries a two-to-four step story, and the point of them is not the
	# story in `steps` (condition, what they say, what they say when it is done), and the last
	# step leaves a keepsake on the shelf in the hut. `lines` is what the existing dialogue
	# panel reads for a greeting; the story is served out of `steps` underneath it.
	{"id": "res_tamsin", "name": "Tamsin of the Reed Bank", "region": "lake", "role": "rows the reed ferry's last bench, and counts what the lake gives back.",
		"x": 18.0, "z": 84.0, "shirt": [0.44, 0.58, 0.62], "hat": [0.36, 0.3, 0.24],
		"lines": ["The lake is quieter than the sea. That is not a knock. It is just explaining itself less.", "I rowed the reed ferry for a long time, before it needed me less than I needed it.", "You are the one from the hut. The lake noticed you the first day, if you want my opinion."],
		"note": "Rowed the reed ferry for years; gives out the snorkel on principle.",
		"steps": [
			{"id": "dockside", "condition": "at_start",
			 "ask": ["The lake is quieter than the sea. That is not a knock. It is just explaining itself less.", "I rowed the reed ferry for a long time, before it needed me less than I needed it.", "You are the one from the hut. The lake noticed you the first day, if you want my opinion."],
			 "reply": ["Walk the shore, walk the reeds. When you have seen enough to be opinionated about it, come back, and you are welcome.", "There is the usual: herons, starlings, one of them with a peg leg. Do not start a census."]},
			{"id": "reed_channel", "condition": "found_discovery:lake_stilt_walk",
			 "ask": ["One thing. The reed channel, between the low stones and the tall bank. Walk it end to end.", "If the water still runs down it, the reeds on the far side stay green. That is for me, and for them."],
			 "reply": ["Clean water, nothing stopped since the storm. A good result, which is more than most", "The far reeds get another year. That is the whole point of a channel."]},
			{"id": "give_snorkel", "condition": "found_count_in_region:lake>=4",
			 "ask": ["You have been to the far bank. I can tell by the way you squint at the water.", "I am done with the rowing, as you know. There is one thing on the shelf I was not sure what to do with."],
			 "reply": ["Here. A reed-bank snorkel, weighted for the lake bottom. Put it in, breathe to the side, and the water will show you everything it is holding.", "Swim until your lungs agree, not until they object. The lake has been around and is in no hurry to hurry."],
			 "keepsake": "a heron bill from the reed bank, worn smooth by use",
			 "gift": "snorkel"},
		]},
	{"id": "res_bryn", "name": "Bryn the Cavelamp", "region": "peak", "role": "hanging a lamp in the swift cave three nights a week, and tipping the dark politely.",
		"x": -62.0, "z": -67.0, "shirt": [0.52, 0.48, 0.42], "hat": [0.16, 0.14, 0.13],
		"lines": ["You have been up the peak. Good. You know the west face goes dark well before the sun does.", "There is a cave in the cleft where the swifts nest, and the light in it goes out on its own.", "I hang a lamp there three nights a week. My hands have gone bad this winter. That is the whole of it."],
		"note": "Hangs a lamp in the swift cave three nights a week; passes the lantern on.",
		"steps": [
			{"id": "rim_lamp", "condition": "at_start",
			 "ask": ["You have been up the peak. Good. You know the west face goes dark well before the sun does.", "There is a cave in the cleft where the swifts nest, and the light in it goes out on its own.", "I hang a lamp there three nights a week. My hands have gone bad this winter. That is the whole of it."],
			 "reply": ["The dark up here is a good neighbor. It never takes, it only borrows. But it borrows the swifts' evening.", "So. Keep your eyes open up there, and tell me what you find."]},
			{"id": "swift_ledge", "condition": "found_discovery:peak_swift_ledge",
			 "ask": ["The nests are high, under the main ledge. Look for the white stone that is white from guano, and count how many roofs there are in it.", "The climbing will take it if you hold the rock and not the rock's opinion."],
			 "reply": ["Eleven roofs, eleven families, none missing a corner. Good.", "Honest work. I have hung the lamp higher so it clears the guano. Do not wipe that away. The swifts know the shape of it."]},
			{"id": "give_lantern", "condition": "found_count_in_region:peak>=4",
			 "ask": ["You have been up there in weather. You know the face, and you know when the light is thin.", "Lamplighters pass on what they were given. I am giving it on. The fee, if you ask, is zero."],
			 "reply": ["Here. A cave lantern. Small flame, long wick, brass over the glass. Hold it at arm's length and the cave will tell you the distance by how long your light takes to come back.", "Light the nests first and the dark second. That is the entire job."],
			 "keepsake": "a spare wick from the swift cave, coiled in a tin, hooked on a bent nail",
			 "gift": "lantern"},
		]},
	{"id": "res_elspeth", "name": "Elspeth of the Blank Chart", "region": "isle", "role": "keeps the old chart table, and the new chart, which is mostly blank.",
		"x": 84.0, "z": 74.0, "shirt": [0.8, 0.76, 0.68], "hat": [0.5, 0.42, 0.34],
		"lines": ["This table held four charts. One is on the wall, two are in a museum, and one is yours and you do not know it yet.", "I pin what is true and cut away what is not. A good chart, like a good fence, is mostly honest work."],
		"note": "Pins what is true to the old chart table; the new chart is mostly blank on purpose.",
		"steps": [
			{"id": "chart_table", "condition": "at_start",
			 "ask": ["This table held four charts. One is on the wall, two are in a museum, and one is yours and you do not know it yet.", "I pin what is true and cut away what is not. A good chart, like a good fence, is mostly honest work."],
			 "reply": ["Mark down what you find. I will pin down what you see. Where the two disagree, that is the interesting part.", "The old chart's pinholes are still in the wood. The island has not moved an inch, which is very rude of it."]},
			{"id": "moor_pins", "condition": "found_count_in_region:moor>=8",
			 "ask": ["You have been walking the moor. I can smell the heather and the peat smoke, in that order.", "Walk me through what you have seen there, and I will pin the moor's corner to the wall where the old pinholes say it belongs."],
			 "reply": ["Everything lands where the old pins say it lands. The moor has been standing there longer than my argument.", "The next corner has been waiting even longer. The rain-worn one."]},
			{"id": "give_map_piece", "condition": "found_count_in_region:hollow>=8",
			 "ask": ["Eight corners of Wren Hollow, and every one of them lands on a mark from a chart I did not draw.", "There is a piece on the table I was not sure what to do with. Now I am sure."],
			 "reply": ["Here. The hollow's corner of the old chart. The ink has gone where the rain touched it, and the margin is somebody else's pencil.", "Hang it under the others. They have been alone long enough."],
			 "keepsake": "a brass chart pin, worn soft by thumb",
			 "gift": "map_piece"},
		]},
	{"id": "res_moira", "name": "Moira of the Low Dock", "region": "lake", "role": "mends the wherry the others gave up on, and will not cut the same corner twice.",
		"x": -20.0, "z": 106.0, "shirt": [0.62, 0.5, 0.38], "hat": [0.24, 0.22, 0.24],
		"lines": ["There is a wherry in the slip behind the reed bank. I have been mending it since before you were here, and I will be mending it after you are gone.", "Gone boats are not bad boats. Ours is soft in one mortise. I am looking for the old stem post. The original. I do not cut the same corner twice."],
		"note": "Mends the wherry the others gave up on; the mortise gets the old post or nothing.",
		"steps": [
			{"id": "wherry", "condition": "at_start",
			 "ask": ["There is a wherry in the slip behind the reed bank. I have been mending it since before you were here, and I will be mending it after you are gone.", "Gone boats are not bad boats. Ours is soft in one mortise. I am looking for the old stem post. The original. I do not cut the same corner twice."],
			 "reply": ["Do not hurry it. A wherry keeps its old parts where its new parts cannot find them.", "Walk the reed bank when the water is down. The lake gives back what it has finished with, if you wait."]},
			{"id": "stem_post", "condition": "found_discovery:post_lake",
			 "ask": ["If the old post is standing in the reeds, you will know it by the dark end, the part that was always in the water. Come and get me. I am bringing the saw.", "Gone boats wait for exactly this kind of errand."],
			 "reply": ["The original. Two hundred years of water and no knot. The lake was keeping it, and it was overdue.", "I will cut the mortise from a square of it, and I will carve the rest, so the part you keep and the part she fits carry the same scar.", "Two fish, one scar. One for her hatch, one for your shelf. When the boat is finished she will know they are brothers."],
			 "keepsake": "a fish carved from the wherry's mast, knife scars and all",
			 "gift": "keepsake_only"},
		]},
	{"id": "res_ned", "name": "Ned the Peak Keeper", "region": "peak", "role": "keeps the observatory's lamp, its glass, and the argument between them.",
		"x": -62.0, "z": -69.0, "shirt": [0.36, 0.42, 0.52], "hat": [0.3, 0.32, 0.34],
		"lines": ["The observatory is on the north shoulder, under the lean-to. The door sticks in fog. Push from the left.", "I keep it. The lamp, the glass, and the argument the glass and I have. Mostly the glass wins."],
		"note": "Keeps the observatory; the stars lean into the crack and he takes notes.",
		"steps": [
			{"id": "observatory", "condition": "at_start",
			 "ask": ["The observatory is on the north shoulder, under the lean-to. The door sticks in fog. Push from the left.", "I keep it. The lamp, the glass, and the argument the glass and I have. Mostly the glass wins."],
			 "reply": ["There is a crack in the glass. One thread, from the winter cold. The stars lean into it to be offended.", "Keep my ear open. Somewhere on the peak there is a second glass, ordered by the keeper before me, and I would like to know where it is sleeping."]},
			{"id": "night_watch", "condition": "night_and_at:peak_observatory",
			 "ask": ["Come by on a foggy night and stand at the glass. One night is enough.", "The crack catches the moon. I want another pair of eyes on what it does, so I am fair about it."],
			 "reply": ["As I said. The crack takes the moonlight and lays it across the ceiling, and the stars lean into it.", "Good eyes. My own stopped believing my own report."]},
			{"id": "old_glass", "condition": "found_discovery:peak_old_glass",
			 "ask": ["The keeper before me ordered a replacement glass from the mainland forty winters ago. The box is in the boulder shed, up from the west path.", "If it is still corked, the glass is still whole. Knock twice inside before you open it, out of respect for the cork."],
			 "reply": ["A new glass, forty winters in a box, and no scratch on it. The cork held, which is the whole story.", "I will hang the old crack on the outside wall. It has earned a view."]},
			{"id": "give_chart", "condition": "found_count_in_region:peak>=4",
			 "ask": ["The new glass is on the table, and the stars look better through it. The keeper before me watched through it most of his life.", "He drew the sky the way the island and I draw it. Piece by piece, pin by pin."],
			 "reply": ["Here. The north half of it, in his hand, from the year the stars were still being named. The south half is yours by default.", "The sky is the biggest thing on this island, and knowing which piece is which is the only honest map."],
			 "keepsake": "the old keeper's brass peephole, for small important eyes",
			 "gift": "map_piece"},
		]},
]
