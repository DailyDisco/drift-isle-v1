class_name Rituals
extends RefCounted
## The daily-layer data (docs/SLICE-OF-LIFE.md): which rituals exist, what today's one
## ingredient is, and the strings each step says. Deliberately a data class with no scene
## and no autoload: the headless validators compile it, the world owns the one instance,
## and the state itself (last_day, count) lives in SaveService.rituals - the one place
## that decides availability, so no UI path can double-spend a day.
##
## M11 ships one ritual. The shape below is what M12 copies: a descriptor here, a builder
## in the world for its props, and the same shared grammar (prompt -> panel -> state
## machine -> line + journal note + object today) that the soup pot uses.

const SOUP_ID := "harbor_soup"

## The chalk list. day % 3 indexes it, so today's soup is a fact of the day, not a
## random quiz: two runs of the same day agree, and the device gate can grep `want=`
## from the open line and know which button a thumb must press.
const SOUP_INGREDIENTS := ["kelp", "potato", "eel"]

## The one entry point the other four rituals will also read. Region ids are the ones
## Island already uses, so the journal's "Today" page can group them without new tables.
static func all_rituals() -> Array:
	return [{"id": SOUP_ID, "region": "isle"}]


static func def_of(id: String) -> Dictionary:
	for d in all_rituals():
		if String(d.id) == id:
			return d
	return {}


## Catalog keys per ritual, built in the data class so the guarded UI files never
## hand-concatenate a key fragment (the M2 string guard reads whole literals only).
static func title_key(id: String) -> String:
	return "ritual." + id + ".title"


static func note_key(id: String) -> String:
	return "ritual." + id + ".note"


static func count_key(id: String) -> String:
	return "ritual." + id + ".count"


static func soup_want(day: int) -> String:
	# The modulo is taken positive on purpose: a dayjump backward must still name a
	# real ingredient, never index the list out of bounds.
	return SOUP_INGREDIENTS[posmod(day, SOUP_INGREDIENTS.size())]


## Today's line from Pell, spoken when the soup is shared (the ritual's one line of
## dialogue). It rotates on the count so repeat days do not loop one sentence.
static func soup_line(count: int) -> String:
	return "ritual.harbor_soup.line.%d" % (posmod(maxi(count, 1) - 1, 3) + 1)