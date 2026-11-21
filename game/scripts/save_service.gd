extends Node
## Versioned JSON save in user://. Autosaves a few seconds after each discovery,
## and immediately on Android pause / focus loss (world handles the notification).

## The save lane. $VAR expansion does not exist in Godot 4 user:// paths (measured, not
## remembered: it happily wrote a file named save_$DRIFT_SAVE.json), so the lane comes from
## the process environment at call time. The shipped game sets no DRIFT_SAVE and gets the
## lane "player", which is the same file the player has always had. Test lanes set it
## (DRIFT_SAVE=dev, =trees, ...) because a desktop run writes the real save directory:
## agents testing at once against one save.json is how player progress dies. On any host,
## a test save and a player save must not be the same file.
const LANE_DEFAULT := "player"
const LEGACY_PATH := "user://save.json"

# Android gives an app no way to set an environment variable before Godot starts, so the
# `DRIFT_SAVE` lane above is unreachable on a tablet: every run there is the player lane,
# including a scripted test run. `--lane NAME` (debug builds only, read from dev_args.txt
# before anything is loaded) sets the same isolation for device runs, so a harness pass with
# `--fresh --lane harbor` writes save_harbor.json and the player's own file is never opened
# for writing. Same rule as the desktop lane, reached by the only channel Android has.
static var lane_override := ""

static func lane() -> String:
	if lane_override != "":
		return lane_override
	var v := OS.get_environment("DRIFT_SAVE")
	return v if v != "" else LANE_DEFAULT


static func path() -> String:
	return "user://save_%s.json" % lane()

var found := {}
var met := {}                     # harbor residents you have talked to
# Comfort and accessibility. Stored in the existing save file under a new key, so the save
# format and its version are unchanged and older saves keep loading with defaults.
var settings := {
	"text": 1.0,             # label scale
	"joy": 1.0,              # joystick radius scale
	"right_hand": false,     # move with the right thumb, look with the left
	"reduced_motion": false,
	"fps30": false,          # half rate: cooler, quieter, longer battery
}
# Progression that is neither a discovery nor a setting: which traversal gear is carried,
# how far each resident's story has got, and world flags (the summit ending being the important
# one). All three are dictionaries of booleans, added as new keys under the same version, so a
# save written before they existed simply has none of them and loads with defaults, and a save
# written by this build still loads in an older one, which ignores unknown keys.
var abil := {}                  # gloves, cloak, snorkel, lantern -> true
var quest := {}                 # "res_pell/fish_for_the_pot" -> true
var flags := {}                 # "ending_seen" -> true
var game = null                 # the world scene registers itself
var _dirty := false
var _t := 0.0


func _process(delta: float) -> void:
	if not _dirty:
		return
	_t -= delta
	if _t <= 0.0:
		save_now()


func mark_found(id: String) -> bool:
	if found.has(id):
		return false
	found[id] = true
	request_save(0.5)   # a discovery is never worth risking to a kill
	return true


func setting(key: String):
	return settings.get(key)


func set_setting(key: String, value) -> void:
	if not settings.has(key) or typeof(value) != typeof(settings[key]):
		return
	if settings[key] == value:
		return
	settings[key] = value
	apply_engine_settings()
	report_settings("set " + key)
	request_save(0.5)


func reset_settings() -> void:
	settings = {"text": 1.0, "joy": 1.0, "right_hand": false,
		"reduced_motion": false, "fps30": false}
	apply_engine_settings()
	report_settings("reset")
	request_save(0.5)


func apply_engine_settings() -> void:
	Engine.max_fps = 30 if bool(settings.get("fps30", false)) else 60


## The device gate reads this line: it is the only place all five settings are named together,
## so a setting that fails to persist shows up as a failed check rather than a silent default.
func report_settings(why: String) -> void:
	print("SETTINGS %s text=%.2f joy=%.2f right_hand=%s motion=%s fps=%d" % [
		why, float(settings.get("text", 1.0)), float(settings.get("joy", 1.0)),
		str(bool(settings.get("right_hand", false))),
		str(bool(settings.get("reduced_motion", false))), Engine.max_fps])


func mark_met(id: String) -> bool:
	## True the first time this resident is met. Repeat lines of the same conversation must
	## not double-count, so the journal and the verification gate can trust met_count().
	if met.has(id):
		return false
	met[id] = true
	request_save(0.5)
	return true


func is_met(id: String) -> bool:
	return met.has(id)


func met_count() -> int:
	return met.size()


func is_found(id: String) -> bool:
	return found.has(id)


func _strdict(v) -> Dictionary:
	## Only ever accept a dictionary of booleans from disk: a hand-edited or future-version save
	## cannot put a string or a nested object where a flag belongs.
	var out := {}
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for k in v.keys():
		if typeof(v[k]) == TYPE_BOOL:
			out[String(k)] = bool(v[k])
	return out


func has_ability(id: String) -> bool:
	return bool(abil.get(id, false))


func ability_count() -> int:
	return abil.size()


## Gear is granted by the thing that gives it - a discoverable or a resident at the end of their
## story - never by a level number, so the log line names the id and a device test can assert the
## exact moment swimming or lantern light became available.
func grant_ability(id: String) -> bool:
	if has_ability(id):
		return false
	abil[id] = true
	print("ABIL grant=", id, " total=", abil.size())
	request_save(0.5)
	return true


func step_done(key: String) -> bool:
	return bool(quest.get(key, false))


func complete_step(key: String) -> bool:
	if step_done(key):
		return false
	quest[key] = true
	print("QUEST step=", key, " total=", quest.size())
	request_save(0.5)
	return true


func step_count() -> int:
	return quest.size()


func flag_on(name: String) -> bool:
	return bool(flags.get(name, false))


func set_flag(name: String) -> bool:
	if flag_on(name):
		return false
	flags[name] = true
	print("FLAG set=", name)
	request_save(0.5)
	return true


func found_count() -> int:
	return found.size()


func total_count() -> int:
	return Island.DISCOVERABLES.size()


func request_save(delay: float = 4.0) -> void:
	if not _dirty:
		_dirty = true
		_t = delay
	else:
		_t = minf(_t, delay)


func save_now() -> void:
	_dirty = false
	if game == null or game.player == null:
		return
	var p: Vector3 = game.player.global_position
	var data := {
		"v": 1,
		"found": found,
		"met": met,
		"settings": settings,
		"abil": abil,
		"quest": quest,
		"flags": flags,
		"fog": Atlas.to_base64(),
		"pos": [p.x, p.y, p.z],
		"time": game.world_time,
		"day": game.day,
	}
	var f := FileAccess.open(path(), FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(data))
	f.close()


func load_game() -> bool:
	if not FileAccess.file_exists(path()):
		# One-time adoption of the pre-lane save, and only for the player lane: a test
		# lane must never inherit the player's progress, but a player who has never seen
		# this build must not lose their save either. The legacy file is kept, not eaten.
		if lane() == LANE_DEFAULT and FileAccess.file_exists(LEGACY_PATH):
			var src := FileAccess.open(LEGACY_PATH, FileAccess.READ)
			var dst := FileAccess.open(path(), FileAccess.WRITE)
			if src != null and dst != null:
				dst.store_string(src.get_as_text())
			print("SAVE adopted legacy save.json lane=%s" % lane())
		else:
			return false
	var f := FileAccess.open(path(), FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		push_warning("Save file corrupt; starting fresh.")
		return false
	found = data.get("found", {})
	var m = data.get("met", {})
	met = m if typeof(m) == TYPE_DICTIONARY else {}
	var st = data.get("settings", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in settings.keys():
			# Type-checked: a hand-edited or future-version save cannot push a string into a
			# float setting and crash the HUD at boot.
			if st.has(k) and typeof(st[k]) == typeof(settings[k]):
				settings[k] = st[k]
	# Type-checked dicts, so an old save (no such keys) or a hand-edited one cannot put anything
	# where a flag belongs. Old saves are expected and are not an error.
	abil = _strdict(data.get("abil", {}))
	quest = _strdict(data.get("quest", {}))
	flags = _strdict(data.get("flags", {}))
	print("PROGRESS loaded abil=%d quest=%d flags=%d" % [abil.size(), quest.size(), flags.size()])
	apply_engine_settings()
	report_settings("loaded")
	Atlas.from_base64(String(data.get("fog", "")))
	game.world_time = float(data.get("time", 0.0))
	game.day = int(data.get("day", 1))
	var pos = data.get("pos", [])
	if pos.size() == 3:
		game.player.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	return true