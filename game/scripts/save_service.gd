extends Node
## Versioned JSON save in user://. Autosaves a few seconds after each discovery,
## and immediately on Android pause / focus loss (world handles the notification).
##
## Integrity contract (M1, docs/SAVE-FORMAT.md): a kill during a write costs at most the
## autosave window, never the island. Writes go to a same-directory temp file, are flushed,
## closed, read back and re-parsed, and only then replace the live file in one rename. The
## previous known-good save lives beside it as `.bak`; a corrupt live self-heals from it, and
## a payload that does not parse is never rotated over a valid backup. A save from a newer
## schema than this build is refused outright and the lane's bytes are frozen.

## The save lane. $VAR expansion does not exist in Godot 4 user:// paths (measured, not
## remembered: it happily wrote a file named save_$DRIFT_SAVE.json), so the lane comes from
## the process environment at call time. The shipped game sets no DRIFT_SAVE and gets the
## lane "player", which is the same file the player has always had. Test lanes set it
## (DRIFT_SAVE=dev, =trees, ...) because a desktop run writes the real save directory:
## agents testing at once against one save.json is how player progress dies. On any host,
## a test save and a player save must not be the same file.
const LANE_DEFAULT := "player"
const LEGACY_PATH := "user://save.json"
const TMP_SUFFIX := ".tmp"
const BACKUP_SUFFIX := ".bak"

## The explicit schema this build writes. Legacy saves carry "v": 1 and no schema key; they
## read as schema 0 and migrate through the table below (the v1 payload already carries every
## schema-1 field, so today's migration is a re-stamp - the table is the rail the next
## format change lands on, not a bare if).
const SCHEMA := 1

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


static func has_save() -> bool:
	## Does this lane have a save a Continue would honour? A backup counts (the live file
	## being absent is exactly what backup recovery fixes), and so does the pre-lane legacy
	## file - but only for the player lane, the same adoption rule load_game applies.
	## Read-only by construction: a New-over-save DECLINE must leave the md5 untouched, and
	## the only byte question the title asks is this one.
	if FileAccess.file_exists(path()) or FileAccess.file_exists(path() + BACKUP_SUFFIX):
		return true
	return lane() == LANE_DEFAULT and FileAccess.file_exists(LEGACY_PATH)


static func peek_save_language() -> String:
	## The title screen needs the save's language without loading the save: _apply() writes
	## into a world that does not exist yet on this path. Returns "" when there is nothing
	## readable, so the title keeps whatever locale the engine picked.
	return String(peek_save_settings().get("language", ""))


static func peek_save_settings() -> Dictionary:
	## M8: the title also needs the saved text scale, so a LARGE-text player never meets a
	## normal-size title. Same read-only contract as peek_save_language: never moves bytes,
	## returns {} for anything unreadable.
	if not FileAccess.file_exists(path()):
		return {}
	var f := FileAccess.open(path(), FileAccess.READ)
	if f == null:
		return {}
	var txt := f.get_as_text()
	f.close()
	var data = JSON.parse_string(txt)
	if typeof(data) != TYPE_DICTIONARY:
		return {}
	var st = data.get("settings", {})
	if typeof(st) != TYPE_DICTIONARY:
		return {}
	return st


var fresh_from_title := false   # M7: the title's confirmed NEW; world.gd honours it once


func persist_title_settings() -> bool:
	## A settings change made on the title screen still has to reach disk, but the island
	## was never loaded here, so the in-memory dictionaries are NOT the truth about this
	## lane. Merge only the settings key into the payload that is actually on disk, through
	## the same atomic write; no file yet means nothing to merge into (the first world save
	## carries the setting instead). The bytes we just re-parsed are known-good, so rotating
	## them into .bak obeys the M1 rule.
	if _locked:
		print("SAVE title settings not written: lane locked")
		return false
	var txt := _read_text(path())
	var data = JSON.parse_string(txt) if txt != "" else null
	if typeof(data) != TYPE_DICTIONARY:
		print("SAVE title settings kept in memory (no readable save file yet) lane=", lane())
		return false
	var schema := _raw_schema(txt)
	if schema > SCHEMA:
		return _refuse_future(schema, "save file")
	data["settings"] = settings.duplicate(true)
	_live_valid = true
	var ok := _write_atomic(data)
	print("SAVE title settings written=%s lane=%s" % [str(ok), lane()])
	return ok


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
	"language": "system",    # M3: system|en|es, resolved to a locale by Strings (docs/LOCALIZATION.md)
	"cam_sens": 1.0,         # M6: right-stick look speed multiplier (0.6 / 1.0 / 1.5)
	"invert_y": false,       # M6: flip right-stick vertical look, the classic preference
	"haptics": true,         # M7: short buzzes on discovery / talk / pause (Input.vibrate_handheld)
	"run_mode": "hold",      # M8: "hold" (shipped edge/threshold run) or "toggle" (one press latches)
	"captions": false,       # M8: captions for the meaningful sound cues (chime, ambience)
	"markers": "classic",    # M8: atlas landmark marks stay colour-only ("classic") or gain shapes
	# M9: one persisted level per audio bus plus a master mute, additive like the rest.
	# 1.0 is unity gain; the settings panel offers 0 / .25 / .5 / .75 / 1 in whole percents.
	"vol_master": 1.0,
	"vol_music": 1.0,
	"vol_amb": 1.0,
	"vol_sfx": 1.0,
	"vol_ui": 1.0,
	"muted": false,          # silences the Master bus without touching the pause mute
}
# Progression that is neither a discovery nor a setting: which traversal gear is carried,
# how far each resident's story has got, and world flags (the summit ending being the important
# one). All three are dictionaries of booleans, added as new keys under the same version, so a
# save written before they existed simply has none of them and loads with defaults, and a save
# written by this build still loads in an older one, which ignores unknown keys.
var abil := {}                  # gloves, cloak, snorkel, lantern -> true
var quest := {}                 # "res_pell/fish_for_the_pot" -> true
var flags := {}                 # "ending_seen" -> true
# M11 daily rituals (docs/SLICE-OF-LIFE.md): id -> {"last_day": int, "count": int}.
# Additive under schema 1: an older build ignores the key and drops it on its next write,
# exactly like every other unknown key. Availability is never stored; it is derived by
# comparing last_day with the saved clock day, so reloading cannot repeat today's ritual.
var rituals := {}
var game = null                 # the world scene registers itself
var _dirty := false
var _t := 0.0
# True only while the file at path() is one this process verified on disk (just written, or
# just parsed at load). Backup rotation copies the live file into `.bak`, so it is allowed
# only when this flag is true: "previous known-good", never "whatever bytes were there".
var _live_valid := false
# A file whose schema is newer than this build is not ours to interpret or overwrite. The
# lane is locked: no writes, no rotation, no quarantine - the bytes belong to a future game.
var _locked := false
var _lock_warned := false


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
	# M9: the six audio keys ARE bus levels; the director reads the whole dictionary, so
	# one call per change. Dynamic reference like the EventBus one below: this file must
	# compile outside autoload scope (the M1 save-test harness loads it standalone).
	if key.begins_with("vol_") or key == "muted":
		var ad := get_node_or_null("/root/AudioDir")
		if ad != null:
			ad.apply_mix("setting:" + key)
	if key == "language":
		# The visible UI repaints itself on this signal (M3, work item 2); the locale
		# itself was switched inside apply_engine_settings -> Strings.apply_language.
		# Dynamic reference on purpose: save_service.gd must stay compilable outside
		# autoload scope (the M1 save-test harness loads it standalone).
		var eb := get_node_or_null("/root/EventBus")
		if eb != null:
			eb.emit_signal("locale_changed")
	report_settings("set " + key)
	request_save(0.5)


func reset_settings() -> void:
	settings = {"text": 1.0, "joy": 1.0, "right_hand": false,
		"reduced_motion": false, "fps30": false, "language": "system",
		"cam_sens": 1.0, "invert_y": false, "haptics": true,
		"run_mode": "hold", "captions": false, "markers": "classic",
		"vol_master": 1.0, "vol_music": 1.0, "vol_amb": 1.0, "vol_sfx": 1.0,
		"vol_ui": 1.0, "muted": false}
	apply_engine_settings()
	var eb := get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal("locale_changed")
	report_settings("reset")
	request_save(0.5)


func apply_engine_settings() -> void:
	Engine.max_fps = 30 if bool(settings.get("fps30", false)) else 60
	# The locale is an engine-side effect of a setting too: this runs from load_game,
	# set_setting and reset_settings, so the save's `language` is honoured on every path,
	# including boot (the lane is loaded after the Strings autoload has first painted the
	# default locale). apply_language is idempotent, so re-running it for a text change
	# costs one dictionary lookup.
	var st := get_node_or_null("/root/Strings")
	if st != null:
		st.apply_language()


## The device gate reads this line: it is the only place all twelve settings are named together,
## so a setting that fails to persist shows up as a failed check rather than a silent default.
## The M6 gate greps keep their old prefixes: cam_sens and invert_y are appended, never inserted
## (M7 appends haptics, M8 appends run_mode, captions and markers the same way).
func report_settings(why: String) -> void:
	# M9: the six audio keys ride the SAME line, appended, so a relaunch proves the
	# mix persisted exactly like every other setting does. The format is ONE string
	# (two concatenated parts) with one argument array; nesting a second % operator
	# inside the array leaves the outer bracket open and the parser rejects the file.
	print(("SETTINGS %s text=%.2f joy=%.2f right_hand=%s motion=%s fps=%d language=%s cam_sens=%.2f invert_y=%s haptics=%s run_mode=%s captions=%s markers=%s"
		+ " vol_master=%.2f vol_music=%.2f vol_amb=%.2f vol_sfx=%.2f vol_ui=%.2f muted=%s") % [
		why, float(settings.get("text", 1.0)), float(settings.get("joy", 1.0)),
		str(bool(settings.get("right_hand", false))),
		str(bool(settings.get("reduced_motion", false))), Engine.max_fps,
		str(settings.get("language", "system")),
		float(settings.get("cam_sens", 1.0)), str(bool(settings.get("invert_y", false))),
		str(bool(settings.get("haptics", true))), str(settings.get("run_mode", "hold")),
		str(bool(settings.get("captions", false))), str(settings.get("markers", "classic")),
		float(settings.get("vol_master", 1.0)), float(settings.get("vol_music", 1.0)),
		float(settings.get("vol_amb", 1.0)), float(settings.get("vol_sfx", 1.0)),
		float(settings.get("vol_ui", 1.0)), str(bool(settings.get("muted", false)))])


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


func _ritdict(v) -> Dictionary:
	## M11: rituals is a dict of {id: {"last_day": int, "count": int}}. Type-checked field by
	## field like every other key: a hand-edited or future-shaped entry is dropped whole,
	## never coerced. A day or count that is not an int (string, float, object) means that
	## ritual's entry is not ours to interpret, so it starts fresh instead of poisoning the
	## availability rule that compares last_day with the saved clock day.
	var out := {}
	if typeof(v) != TYPE_DICTIONARY:
		return out
	for k in v.keys():
		var e = v[k]
		if typeof(e) != TYPE_DICTIONARY:
			continue
		var ld = _dayint(e.get("last_day", 0))
		var ct = _dayint(e.get("count", 0))
		if ld < 0 or ct < 0:
			continue
		out[String(k)] = {"last_day": ld, "count": ct}
	return out


static func _dayint(x) -> int:
	## JSON in Godot can hand back an integral number as float; accept that, reject anything
	## that is really a different type (string, bool, object) or a fractional/ negative value.
	if typeof(x) == TYPE_INT:
		return int(x)
	if typeof(x) == TYPE_FLOAT and is_equal_approx(x, float(int(x))) and x >= 0.0:
		return int(x)
	return -1


func ritual_state(id: String, day: int) -> String:
	## The three-state grammar of docs/SLICE-OF-LIFE.md, resolved against the live clock day:
	## "done_today" (the object of today is out), "available" (never done, or the dawn
	## rollover opened it again), "done_before" (a habit: done some other day).
	var e = rituals.get(id, null)
	if e == null:
		return "available"
	if int(e["last_day"]) == day:
		return "done_today"
	return "done_before" if int(e["count"]) > 0 else "available"


func ritual_available(id: String, day: int) -> bool:
	## The one availability rule. Day is passed IN by the caller (the world's clock), never
	## read from a wall clock, and never stored: a relaunch on the same saved day reloads
	## the same day, so today's ritual cannot be done twice, and tomorrow it reopens.
	## "done_before" (habit) is still available on a new day: the count changes the prompt
	## (it offers skip), not the gate.
	return ritual_state(id, day) != "done_today"


func can_do(id: String, day: int) -> bool:
	return ritual_available(id, day)


func do_ritual(id: String, day: int) -> bool:
	## Complete today's ritual. False (and no state written) if it is not available: the
	## check and the write are one call so no UI path can double-spend a day.
	if not ritual_available(id, day):
		print("RITUAL refused id=%s state=%s day=%d" % [id, ritual_state(id, day), day])
		return false
	var e = rituals.get(id, {"last_day": 0, "count": 0})
	var count := int(e["count"]) + 1
	rituals[id] = {"last_day": day, "count": count}
	print("RITUAL done id=%s day=%d count=%d" % [id, day, count])
	request_save(0.5)
	return true


func ritual_count(id: String) -> int:
	var e = rituals.get(id, null)
	return 0 if e == null else int(e["count"])


func found_count() -> int:
	return found.size()


func total_count() -> int:
	return Island.DISCOVERABLES.size()


func request_save(delay: float = 4.0) -> void:
	if _locked:
		return
	if not _dirty:
		_dirty = true
		_t = delay
	else:
		_t = minf(_t, delay)


func save_now() -> void:
	_dirty = false
	if game == null or game.player == null:
		return
	if _locked:
		if not _lock_warned:
			_lock_warned = true
			print("SAVE skipped: lane locked, this save belongs to a newer schema and is frozen")
		return
	var p: Vector3 = game.player.global_position
	var data := {
		"schema": SCHEMA,
		"v": 1,                # kept: older builds read this key and ignore unknown ones
		"found": found,
		"met": met,
		"settings": settings,
		"abil": abil,
		"quest": quest,
		"flags": flags,
		"rituals": rituals,
		"fog": Atlas.to_base64(),
		"pos": [p.x, p.y, p.z],
		"time": game.world_time,
		"day": game.day,
	}
	_write_atomic(data)


static func _rel(p: String) -> String:
	## DirAccess.rename works relative to the open directory; the paths in this file are user://.
	return p.trim_prefix("user://")


func _read_text(p: String) -> String:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t


func _quarantine(p: String) -> void:
	## A file we refuse to load is also a file we refuse to delete: it is the only evidence
	## of what happened, so it is renamed aside and kept.
	if not FileAccess.file_exists(p):
		return
	var dst := "%s.corrupt.%d" % [p, int(Time.get_unix_time_from_system())]
	var dir := DirAccess.open("user://")
	if dir != null and dir.rename(_rel(p), _rel(dst)) == OK:
		print("SAVE preserved as %s" % dst.get_file())


static func _raw_schema(text: String) -> int:
	## Read the schema out of possibly-truncated text: even a half-written future save says
	## which build wrote it, and that decides whether starting fresh is allowed at all.
	var rx := RegEx.create_from_string("\"schema\"\\s*:\\s*([0-9]+)")
	var m := rx.search(text)
	return int(m.get_string(1)) if m != null else -1


func _write_atomic(data: Dictionary) -> bool:
	## The whole integrity story is here. Write a temp in the same directory, flush and close
	## it, read it back and re-parse, and only then let one rename replace the live file.
	## The live bytes always exist somewhere at every moment: before the rename in live and
	## (when it was known-good) in .bak, after it in live - never only in flight.
	var txt := JSON.stringify(data)
	if typeof(JSON.parse_string(txt)) != TYPE_DICTIONARY:
		push_warning("Save refused: payload did not validate in memory")
		return false
	var dir := DirAccess.open("user://")
	if dir == null:
		push_warning("Save failed: cannot open user://")
		return false
	var tmp := path() + TMP_SUFFIX
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(txt)
	f.flush()
	f.close()
	# Validate what actually hit the disk, not what we meant to write: a partial write that
	# does not parse back must never reach the live name.
	var back := _read_text(tmp)
	if back != txt or typeof(JSON.parse_string(back)) != TYPE_DICTIONARY:
		dir.remove(_rel(tmp))
		push_warning("Save refused: temp file did not read back intact")
		return false
	# Rotate only a known-good live into .bak (M1 rule: a corrupt payload is never rotated
	# over a valid backup). If this flag is false the old .bak stays untouched.
	if _live_valid and FileAccess.file_exists(path()):
		var c := dir.copy_absolute(path(), path() + BACKUP_SUFFIX)
		if c != OK:
			push_warning("Save warning: backup rotation failed (%s)" % error_string(c))
	if dir.rename(_rel(tmp), _rel(path())) != OK:
		push_warning("Save failed: rename of temp over live file")
		return false
	_live_valid = true
	return true


func _apply(data: Dictionary) -> void:
	## Move a parsed payload into live state. Every field is type-checked: an old save missing
	## a key gets its default, and a hand-edited one cannot push a string where a float or a
	## bool dict belongs. Old saves are expected and are not an error.
	found = _strdict(data.get("found", {}))
	var m = data.get("met", {})
	met = m if typeof(m) == TYPE_DICTIONARY else {}
	var st = data.get("settings", {})
	if typeof(st) == TYPE_DICTIONARY:
		for k in settings.keys():
			if st.has(k) and typeof(st[k]) == typeof(settings[k]):
				settings[k] = st[k]
	abil = _strdict(data.get("abil", {}))
	quest = _strdict(data.get("quest", {}))
	flags = _strdict(data.get("flags", {}))
	rituals = _ritdict(data.get("rituals", {}))
	print("PROGRESS loaded abil=%d quest=%d flags=%d rituals=%d" % [abil.size(), quest.size(), flags.size(), rituals.size()])
	apply_engine_settings()
	# apply_engine_settings switched the locale to the save's `language`; tell the UI so a
	# panel opened before the load (none at boot, but the atlas boot probe opens one later)
	# can never hold stale text. Harmless when the locale did not change. Dynamic
	# reference: this file must compile outside autoload scope (M1 save-test harness).
	var eb := get_node_or_null("/root/EventBus")
	if eb != null:
		eb.emit_signal("locale_changed")
	report_settings("loaded")
	# A fog that is not a string (hand-edited, or a field collision from a future format)
	# is dropped, not cast: String(42) is a hard constructor error, and one bad field in a
	# loadable save must never be fatal.
	var fogv = data.get("fog", "")
	Atlas.from_base64(fogv if typeof(fogv) == TYPE_STRING else "")
	game.world_time = float(data.get("time", 0.0))
	game.day = int(data.get("day", 1))
	var pos = data.get("pos", [])
	if typeof(pos) == TYPE_ARRAY and pos.size() == 3:
		game.player.global_position = Vector3(float(pos[0]), float(pos[1]), float(pos[2]))


func _migrate(data: Dictionary, from: int) -> Dictionary:
	## The migration table. Each step lifts schema N to N+1; the loop applies every step
	## between the file's schema and this build's. Today there is exactly one legacy shape
	## (v1, no schema key) and its payload is already the schema-1 shape, so the lift is a
	## re-stamp. A new format change adds a step here and bumps SCHEMA - the acceptance rule
	## is that every migration path a real file can take is covered by scripts/test.sh.
	var d := data.duplicate(true)
	for s in range(from, SCHEMA):
		match s:
			_:
				pass   # 0 -> 1: every v1 field is already a schema-1 field.
	d["schema"] = SCHEMA
	return d


func _refuse_future(found_schema: int, where: String) -> bool:
	_locked = true
	print("SAVE refused: %s has schema %d, newer than this build's %d - all writes disabled for lane %s"
		% [where, found_schema, SCHEMA, lane()])
	return false


func _recover_from_backup(why: String) -> bool:
	## The live file is gone or unreadable and `.bak` parses: put the island back. The
	## recovered contents are written back to the live name byte-for-byte, and `.bak` is
	## never touched - it is the proof the recovery was faithful, and rotation is off while
	## `_live_valid` is false anyway.
	var bak := path() + BACKUP_SUFFIX
	var btxt := _read_text(bak)
	var bparsed = JSON.parse_string(btxt)
	if typeof(bparsed) != TYPE_DICTIONARY:
		return false
	var bschema := _raw_schema(btxt)
	if bschema > SCHEMA:
		return _refuse_future(bschema, "backup %s" % bak.get_file())
	print("SAVE recovered from backup (%s: %s)" % [why, lane()])
	_apply(_migrate(bparsed, 0 if bschema < 0 else bschema))
	_live_valid = false
	var dir := DirAccess.open("user://")
	var tmp := path() + TMP_SUFFIX
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f != null:
		f.store_string(btxt)
		f.flush()
		f.close()
		if _read_text(tmp) == btxt and dir != null and dir.rename(_rel(tmp), _rel(path())) == OK:
			_live_valid = true
			print("SAVE restored live file from backup lane=%s" % lane())
	return true


func load_game() -> bool:
	if _locked:
		return false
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
		elif FileAccess.file_exists(path() + BACKUP_SUFFIX):
			# Live deleted out from under a valid backup (a manual wipe, an OS purge):
			# same recovery as a corrupt file.
			return _recover_from_backup("live file missing")
		else:
			return false
	var txt := _read_text(path())
	var data = JSON.parse_string(txt) if txt != "" else null
	if typeof(data) == TYPE_DICTIONARY:
		var schema := _raw_schema(txt)
		if schema > SCHEMA:
			# A valid file from a newer build. Its bytes are intact and not ours to judge,
			# so it is neither quarantined nor overwritten - the lane just stops writing.
			return _refuse_future(schema, "save file")
		_apply(_migrate(data, maxi(schema, 0)))
		_live_valid = true
		return true
	# Corrupt live. `.bak` is the previous known-good save by construction, so try it first.
	print("SAVE corrupt lane=%s (%d bytes read, not a save)" % [lane(), txt.length()])
	if FileAccess.file_exists(path() + BACKUP_SUFFIX):
		if _recover_from_backup("live file corrupt"):
			return true
	# Neither copy works. Quarantine every bad file that exists, then start fresh - but
	# only if none of them carries a schema newer than this build, or the fresh writes
	# would shred a future game's island.
	var lschema := _raw_schema(txt)
	var btxt := _read_text(path() + BACKUP_SUFFIX)
	var bschema := _raw_schema(btxt)
	_quarantine(path())
	if FileAccess.file_exists(path() + BACKUP_SUFFIX):
		_quarantine(path() + BACKUP_SUFFIX)
	if lschema > SCHEMA or bschema > SCHEMA:
		return _refuse_future(maxi(lschema, bschema), "quarantined file")
	print("SAVE quarantined both copies; starting fresh lane=%s" % lane())
	return false