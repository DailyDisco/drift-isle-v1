extends Node
## Versioned JSON save in user://. Autosaves a few seconds after each discovery,
## and immediately on Android pause / focus loss (world handles the notification).

const PATH := "user://save.json"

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
		"fog": Atlas.to_base64(),
		"pos": [p.x, p.y, p.z],
		"time": game.world_time,
		"day": game.day,
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return
	f.store_string(JSON.stringify(data))
	f.close()


func load_game() -> bool:
	if not FileAccess.file_exists(PATH):
		return false
	var f := FileAccess.open(PATH, FileAccess.READ)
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
	apply_engine_settings()
	report_settings("loaded")
	Atlas.from_base64(String(data.get("fog", "")))
	game.world_time = float(data.get("time", 0.0))
	game.day = int(data.get("day", 1))
	var pos = data.get("pos", [])
	if pos.size() == 3:
		game.player.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))
	return true