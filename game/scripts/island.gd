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
	return h


static func slope(x: float, z: float) -> float:
	var e := 2.0
	var gx := height(x + e, z) - height(x - e, z)
	var gz := height(x, z + e) - height(x, z - e)
	return Vector2(gx, gz).length() / (2.0 * e)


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
	{"id": "peak", "name": "Peak Overlook", "cat": "Views", "x": -92.0, "z": -92.0, "r": 8.0,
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
]


# Regions the journal and atlas know about. Membership is decided by region_at(), so a point can
# only ever be in one region and the journal counts cannot double-count by accident.
const REGIONS := [
	{"id": "isle", "name": "Drift Isle", "x": 0.0, "z": 0.0, "r": 132.0,
	"blurb": "Lighthouse, harbour, and the peak that watches both."},
	{"id": "moor", "name": "Greydown Moor", "x": 95.0, "z": -85.0, "r": MOOR_R,
	"blurb": "Heather upland behind a single pass. Colder, quieter, older."},
	{"id": "hollow", "name": "Wren Hollow", "x": -62.0, "z": 66.0, "r": HOLLOW_R,
	"blurb": "A wet, wooded bowl with the island's only fresh water in the middle of it."},
]


## Harbor residents. Five named regulars with four spoken lines each; the last line is what
## the Field Journal keeps once you have met them. x/z are anchors: the world snaps them onto
## dry land with the same helper the discoverables use, and validate_content.gd refuses to
## pass an entry with fewer than three lines, an empty line, or no standable ground, so an
## entry cannot quietly rot into a stub. shirt/hat are [r, g, b] so the const stays a plain
## constant expression.
const RESIDENTS := [
	{"id": "res_maren", "name": "Maren the Lamplighter", "x": 108.0, "z": 86.0,
	 "shirt": [0.72, 0.34, 0.27], "hat": [0.28, 0.22, 0.17],
	 "lines": [
		"You are the one the tide brought in. Well. The tide brings everyone eventually.",
		"I light the lamp every evening. Not because it is dark, mind. Because someone should.",
		"If you find your way up the cliff, look back before dark. The light is the only clock out here that keeps honest time.",
		"Come back when the lamp is lit. I will save you the warm end of the bench."],
	 "note": "Keeps the harbor lamp lit every evening, on principle."},
	{"id": "res_osric", "name": "Osric the Dockwright", "x": 124.0, "z": 100.0,
	 "shirt": [0.28, 0.46, 0.52], "hat": [0.86, 0.78, 0.58],
	 "lines": [
		"Careful on the third plank. It sings before it gives, so listen and step over.",
		"The wreck past the point gave us the timber. We gave it our name. Even trade.",
		"Rope is only rope until someone needs it. Then it is the whole world, thin as it is.",
		"If you mend anything on this island, mend it twice. The weather counts in halves."],
	 "note": "Built and mends the dock; names every timber after the wreck that gave it."},
	{"id": "res_pell", "name": "Pell the Soup-Keeper", "x": 96.0, "z": 96.0,
	 "shirt": [0.86, 0.68, 0.30], "hat": [0.34, 0.30, 0.26],
	 "lines": [
		"Sit. Eat. You can tell your story afterwards, and it will be a better one with soup in it.",
		"Whoever wrote that note about my soup, they were understating it, and I have not forgiven them.",
		"Root, water, patience. That is the recipe. The rest is walking around an island being hungry.",
		"Pot is always on. Even for the gulls, especially for the rude ones."],
	 "note": "Keeps the harbor pot on all day; takes issue with the note about her soup."},
	{"id": "res_bram", "name": "Bram the Rope-Climber", "x": 84.0, "z": 78.0,
	 "shirt": [0.42, 0.55, 0.34], "hat": [0.20, 0.18, 0.16],
	 "lines": [
		"You have the look of someone who has been staring at a cliff face. Good. They wait for you.",
		"Hands on the rock, not the rope. The rope is a promise, the rock is a fact.",
		"Your wind runs out faster than your arms do. Climb to the ledge, stop, breathe, then look down. That is the whole trick.",
		"Go on. The stone will not climb itself, and it is a very good day to be up it."],
	 "note": "Teaches the cliff: hands on the rock, rest at the ledge, then look down."},
	{"id": "res_nettle", "name": "Nettle of the Gull Whistle", "x": 116.0, "z": 74.0,
	 "shirt": [0.55, 0.40, 0.62], "hat": [0.90, 0.88, 0.82],
	 "lines": [
		"That whistle is not for the gulls. It is for me, so I remember I am standing on the edge on purpose.",
		"Falling is easy. Falling sideways takes practice and a bit of cloth.",
		"Watch how the birds drop before they turn. They are reading the same air you are about to stand on.",
		"Jump with your back to the wind and keep your feet quiet. The island catches anyone patient."],
	 "note": "Reads the air off a gull whistle; taught the island to glide instead of fall."},
]
