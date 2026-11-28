class_name Rituals
extends RefCounted
## The daily-layer data (docs/SLICE-OF-LIFE.md): which rituals exist, what today's one
## ingredient is, and the strings each step says. Deliberately a data class with no scene
## and no autoload: the headless validators compile it, the world owns the one instance,
## and the state itself (last_day, count) lives in SaveService.rituals - the one place
## that decides availability, so no UI path can double-spend a day.
##
## M11 shipped one ritual (the soup pot's three-step ceremony). M12 adds four more on the
## shared grammar: one daily action under a minute, one line of dialogue, one journal
## note, one persistent world change (docs/DESIGN-1.0.md "the slice-of-life layer").
## `kind` picks the panel shape: "soup" keeps M11's choose/stir/ladle path, "peat" is a
## counted stack, "once" is a single pull, "log" is a signature. The soup pot stays
## byte-identical in behaviour; the four new ids ride the generic press path.

const SOUP_ID := "harbor_soup"
const PEAT_ID := "moor_peat_fire"
const LOAF_ID := "hollow_mill_loaf"
const DUSK_ID := "lake_dusk_count"
const LOG_ID := "peak_observatory_log"

## The chalk list. day % 3 indexes it, so today's soup is a fact of the day, not a
## random quiz: two runs of the same day agree, and the device gate can grep `want=`
## from the open line and know which button a thumb must press.
const SOUP_INGREDIENTS := ["kelp", "potato", "eel"]

## The stack the peat fire asks for: three presses on any day, so the log can promise
## the exact number the panel will take.
const PEAT_STACK := 3

## One entry point, five rituals, one per region (roadmap M12). `anchor` is an existing
## discoverable id: the validator proves it exists, sits in the ritual's own region, and
## (for at least one ritual) asks for no gated ability - a place the walk can reach.
static func all_rituals() -> Array:
	return [
		{"id": SOUP_ID, "region": "isle", "anchor": "dock", "kind": "soup"},
		{"id": PEAT_ID, "region": "moor", "anchor": "moor_peat", "kind": "peat"},
		{"id": LOAF_ID, "region": "hollow", "anchor": "hollow_mill", "kind": "once"},
		{"id": DUSK_ID, "region": "lake", "anchor": "lake_ferry", "kind": "once"},
		{"id": LOG_ID, "region": "peak", "anchor": "peak_observatory", "kind": "log"},
	]


static func def_of(id: String) -> Dictionary:
	for d in all_rituals():
		if String(d.id) == id:
			return d
	return {}


## Every ritual id in list order: the harness argument parser and the journal both ask
## for the closed set, and neither may invent one.
static func all_ids() -> Array[String]:
	var out: Array[String] = []
	for d in all_rituals():
		out.append(String(d.id))
	return out


## Whose voice carries the ritual's one line: the resident who lives nearest the stand,
## so the sentence arrives with a face the player has already met. Keys are resident
## name keys; the validator proves each resolves to text.
static func speaker_key(id: String) -> String:
	match id:
		SOUP_ID:
			return "res.res_pell.name"
		PEAT_ID:
			return "res.res_rowan.name"
		LOAF_ID:
			return "res.res_mael.name"
		DUSK_ID:
			return "res.res_tamsin.name"
		LOG_ID:
			return "res.res_ned.name"
	return ""


## The number of presses the day's act asks for: the peat stack is three, every other
## ritual is one. The panel's label and the world's completion check read the same bar.
static func presses_wanted(id: String) -> int:
	return PEAT_STACK if id == PEAT_ID else 1


## Catalog keys per ritual, built in the data class so the guarded UI files never
## hand-concatenate a key fragment (the M2 string guard reads whole literals only).
static func title_key(id: String) -> String:
	return "ritual." + id + ".title"


static func note_key(id: String) -> String:
	return "ritual." + id + ".note"


static func count_key(id: String) -> String:
	return "ritual." + id + ".count"


static func ask_key(id: String) -> String:
	return "ritual." + id + ".ask"


static func done_key(id: String) -> String:
	return "ritual." + id + ".done"


static func btn_key(id: String) -> String:
	return "ritual." + id + ".btn"


static func toast_key(id: String) -> String:
	return "ritual." + id + ".toast"


static func soup_want(day: int) -> String:
	# The modulo is taken positive on purpose: a dayjump backward must still name a
	# real ingredient, never index the list out of bounds.
	return SOUP_INGREDIENTS[posmod(day, SOUP_INGREDIENTS.size())]


## Today's line from the ritual's own voice, spoken when the day's act is done (the
## ritual's one line of dialogue). It rotates on the count so repeat days do not loop
## one sentence. The soup pot keeps its named helper; the four new rituals read here.
static func line_key(id: String, count: int) -> String:
	if id == SOUP_ID:
		return soup_line(count)
	return "ritual.%s.line.%d" % [id, posmod(maxi(count, 1) - 1, 3) + 1]


## The soup pot's line (M11, unchanged).
static func soup_line(count: int) -> String:
	return "ritual.harbor_soup.line.%d" % (posmod(maxi(count, 1) - 1, 3) + 1)


## The coarse day bucket (roadmap M12: "dialogue that changes by day"). The same
## boundaries the music director fades on (world._audio_music_step), so the island
## changes its voice and its words at the same minute: 05-15 day, 15-19 dusk,
## 19-05 night. Deep night counts as night: people sleep, they do not go blank.
static func bucket_of(hour: float) -> String:
	if hour >= 19.0 or hour < 5.0:
		return "night"
	if hour >= 15.0:
		return "dusk"
	return "day"