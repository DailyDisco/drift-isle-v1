class_name Island
extends RefCounted
## Deterministic island: the height function, layout constants, and all named content.
## Everything is a pure function of the seed, so saves only need positions + found ids.

const HALF := 170.0            # island spans -HALF..HALF on X and Z
const SIZE := 340.0
const MAP_SIZE := 384          # base map + fog mask pixel size
const DAY_SECONDS := 480.0     # one in-game day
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
	{"id": "cliff_view", "name": "Cliff Edge", "cat": "Views", "x": 60.0, "z": -70.0, "r": 8.0,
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
	{"id": "gloves", "name": "Climber's Gloves", "cat": "Curios", "x": 55.0, "z": -62.0, "r": 5.0,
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
