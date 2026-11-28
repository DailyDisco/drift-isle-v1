extends SceneTree
## M1 save-integrity tests (docs/ROADMAP-1.0.md M1, docs/SAVE-FORMAT.md):
##
##     godot --headless --path game --user-dir <tmp> --script res://tools/test_save.gd
##
## scripts/test.sh is the entry point; it pins --user-dir to a throwaway directory so the
## developer's own desktop saves are never opened - the legacy-adoption case genuinely runs
## as the player lane, and a test that edits the real island is the bug M1 exists to fix.
##
## The autoload is not instantiated under --script (probed: /root/SaveService is null in
## headless script mode), so this file drives its own instance of the real script. What is
## under test is production code, never a copy: the same _write_atomic / load_game the game
## runs on the tablet.

const SaveScript := preload("res://scripts/save_service.gd")

var svc
var game_dict
var n_pass := 0
var n_fail := 0


func _deq(a: Dictionary, b: Dictionary) -> bool:
	## Dictionary == is reference equality in Godot, and a save round trip produces a new
	## instance every time: compare by content, key by key.
	if a.size() != b.size():
		return false
	for k in a.keys():
		if not b.has(k) or a[k] != b[k]:
			return false
	return true


func _init() -> void:
	# Headless runs still print() through the engine, so the outer script can grep the
	# production log lines ("SAVE recovered from backup" etc.) from the run's own output.
	var cases := [
		["round_trip_every_key", "_t_round_trip"],
		["unknown_key_ignored", "_t_unknown_key"],
		["missing_keys_default", "_t_missing_keys"],
		["wrong_types_rejected", "_t_wrong_types"],
		["truncated_recovers_from_backup", "_t_truncated_recovers"],
		["recovery_leaves_backup_untouched", "_t_backup_untouched"],
		["both_corrupt_quarantine_and_fresh", "_t_both_corrupt"],
		["corrupt_live_without_backup_quarantines", "_t_corrupt_no_backup"],
		["future_schema_refused_and_frozen", "_t_future_schema"],
		["future_schema_survives_both_corrupt", "_t_future_in_corrupt_pair"],
		["legacy_accepted_only_on_player_lane", "_t_legacy_lane"],
		["lane_isolation", "_t_lane_isolation"],
		["fog_base64_round_trip", "_t_fog_round_trip"],
		["pos_time_day_round_trip", "_t_pos_time_day"],
		["rituals_typed_and_persist", "_t_rituals"],
		["no_tmp_left_after_success", "_t_no_tmp"],
	]
	for c in cases:
		var name := String(c[0])
		var ok := false
		var detail := ""
		_wipe()
		_reset()
		var r = call(String(c[1]))
		if typeof(r) == TYPE_ARRAY:
			ok = bool(r[0]); detail = String(r[1])
		else:
			ok = bool(r)
		if ok:
			n_pass += 1
		else:
			n_fail += 1
		print("TEST case=%s result=%s %s" % [name, "PASS" if ok else "FAIL", detail])
	print("SAVE TEST n=%d pass=%d fail=%d" % [n_pass + n_fail, n_pass, n_fail])
	_wipe()
	quit(1 if n_fail > 0 else 0)


# -- harness ------------------------------------------------------------------

func _reset() -> void:
	SaveScript.lane_override = "selftest"
	svc = SaveScript.new()
	game_dict = {"player": {"global_position": Vector3(12, 3, 34)}, "world_time": 100.0, "day": 7}
	svc.game = game_dict
	svc._dirty = false
	svc._t = 0.0
	svc._live_valid = false
	svc._locked = false
	svc._lock_warned = false


func _wipe() -> void:
	var d := DirAccess.open("user://")
	if d == null:
		return
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n.begins_with("save"):
			d.remove(n)
		n = d.get_next()
	d.list_dir_end()


func _lane_file(lane := "") -> String:
	## Must mirror SaveScript.lane(): the default lane is the empty override resolved to
	## "player", not the empty string - reading "save_.json" made the legacy case chase a
	## file that never exists.
	var l := String(SaveScript.lane()) if lane == "" else lane
	return "user://save_%s.json" % l


func _read(p: String) -> String:
	var f := FileAccess.open(p, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t


func _write(p: String, s: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f != null:
		f.store_string(s)
		f.close()


func _exists(p: String) -> bool:
	return FileAccess.file_exists(p)


func _files_prefixed(prefix: String) -> Array:
	var out := []
	var d := DirAccess.open("user://")
	if d == null:
		return out
	d.list_dir_begin()
	var n := d.get_next()
	while n != "":
		if n.begins_with(prefix):
			out.append(n)
		n = d.get_next()
	d.list_dir_end()
	return out


func _seed_rich_state() -> void:
	svc.found = {"dock_head": true, "lighthouse": true, "maren": true}
	svc.met = {"res_maren": true, "res_pell": true}
	svc.settings = {"text": 1.18, "joy": 1.2, "right_hand": true,
		"reduced_motion": true, "fps30": true}
	svc.abil = {"swim": true, "lantern": true}
	svc.quest = {"res_pell/fish_for_the_pot": true}
	svc.flags = {"ending_seen": true}
	svc.rituals = {"harbor_soup": {"last_day": 80, "count": 3}}
	game_dict.player.global_position = Vector3(104.5, 2.25, 88.125)
	game_dict.world_time = 4211.75
	game_dict.day = 81
	Atlas.ensure()
	Atlas.reveal_world(105.0, 95.0, 4.0)


# -- cases --------------------------------------------------------------------

func _t_round_trip():
	_seed_rich_state()
	svc.save_now()
	var raw = JSON.parse_string(_read(_lane_file()))
	if typeof(raw) != TYPE_DICTIONARY:
		return [false, "written file does not parse"]
	for k in ["schema", "found", "met", "settings", "abil", "quest", "flags", "rituals", "fog", "pos", "time", "day"]:
		if not raw.has(k):
			return [false, "missing key on disk: " + k]
	if int(raw.schema) != SaveScript.SCHEMA:
		return [false, "schema not stamped"]
	# Blow the in-memory state away and load it back from disk.
	var p0: Vector3 = game_dict.player.global_position
	_reset()
	if not svc.load_game():
		return [false, "load_game returned false on a healthy save"]
	var ok: bool = (
		_deq(svc.found, {"dock_head": true, "lighthouse": true, "maren": true})
		and _deq(svc.met, {"res_maren": true, "res_pell": true})
		and absf(float(svc.settings.text) - 1.18) < 1e-9
		and bool(svc.settings.right_hand) and bool(svc.settings.fps30)
		and _deq(svc.abil, {"swim": true, "lantern": true})
		and _deq(svc.quest, {"res_pell/fish_for_the_pot": true})
		and _deq(svc.flags, {"ending_seen": true})
		and _deq(svc.rituals.get("harbor_soup", {}), {"last_day": 80, "count": 3}))
	if not ok:
		return [false, "state did not round trip"]
	return [true, ""]


func _t_unknown_key():
	_write(_lane_file(), '{"schema": 1, "zzz_future": {"nested": 1}, "found": {"dock_head": true}, "day": 3}')
	if not svc.load_game():
		return [false, "load refused a valid save with an unknown key"]
	if svc.found.size() != 1:
		return [false, "found not read"]
	svc.save_now()
	var raw := _read(_lane_file())
	return [not raw.contains("zzz_future"), "unknown key must not survive a re-save"]


func _t_missing_keys():
	_write(_lane_file(), '{"schema": 1}')
	if not svc.load_game():
		return [false, "load refused a minimal schema-1 save"]
	var ok: bool = (svc.found.is_empty() and svc.met.is_empty() and svc.abil.is_empty()
		and svc.flags.is_empty() and absf(float(svc.settings.text) - 1.0) < 1e-9
		and int(game_dict.day) == 1 and absf(float(game_dict.world_time)) < 1e-9)
	return [ok, "missing keys must fall back to defaults, not crash"]


func _t_wrong_types():
	game_dict.player.global_position = Vector3(9, 9, 9)
	_write(_lane_file(), '{"schema": 1, "settings": {"text": "big", "fps30": 1}, '
		+ '"found": [1, 2], "abil": {"climb": "yes"}, "pos": "nope", "fog": 42}')
	if not svc.load_game():
		return [false, "load refused instead of rejecting the bad fields"]
	var ok: bool = (svc.found.is_empty() and svc.abil.is_empty()
		and absf(float(svc.settings.text) - 1.0) < 1e-9
		and not bool(svc.settings.fps30)
		and game_dict.player.global_position == Vector3(9, 9, 9))
	return [ok, "typed fields must be rejected field-by-field, not taken or fatal"]


func _t_truncated_recovers():
	_seed_rich_state()
	svc.save_now()
	var full := _read(_lane_file())
	_reset()
	# A kill mid-write truncates the live file; the .bak holds the previous known-good copy.
	_write(_lane_file() + ".bak", full)
	_write(_lane_file(), full.substr(0, full.length() / 2))
	if not svc.load_game():
		return [false, "truncated live did not recover from backup"]
	var ok: bool = (svc.found.size() == 3 and svc.met.size() == 2 and int(game_dict.day) == 81)
	if not ok:
		return [false, "recovered state incomplete"]
	var relive = JSON.parse_string(_read(_lane_file()))
	if typeof(relive) != TYPE_DICTIONARY:
		return [false, "live file not restored to parseable bytes after recovery"]
	return [true, ""]


func _t_backup_untouched():
	_seed_rich_state()
	svc.save_now()
	var full := _read(_lane_file())
	_reset()
	_write(_lane_file() + ".bak", full)
	var bak_md5_before := full.md5_text()
	_write(_lane_file(), "tru")            # corrupt live, valid backup
	if not svc.load_game():
		return [false, "no recovery from backup"]
	if _read(_lane_file() + ".bak").md5_text() != bak_md5_before:
		return [false, "recovery rotated a corrupt payload over the valid backup"]
	if _read(_lane_file()) != full:
		return [false, "live was not restored byte-for-byte from the backup"]
	# And the repaired live keeps working: the next autosave must still rotate normally.
	svc.save_now()
	return [_read(_lane_file() + ".bak").md5_text() == full.md5_text(), ""]


func _t_both_corrupt():
	_seed_rich_state()
	svc.save_now()
	_reset()
	# The corrupt pair replaces everything the healthy save left behind: neither copy parses,
	# so both must be renamed aside byte-for-byte and the game must start fresh without one.
	_write(_lane_file(), "{}not json at all")
	_write(_lane_file() + ".bak", "garbage not json")
	if svc.load_game():
		return [false, "both corrupt must not load"]
	var quarantined := _files_prefixed("save_selftest.json")
	var kept_live := false
	var kept_bak := false
	for f in quarantined:
		if String(f).contains(".corrupt."):
			if String(f).begins_with("save_selftest.json.corrupt."):
				kept_live = _read("user://" + String(f)) == "{}not json at all"
			elif String(f).begins_with("save_selftest.json.bak.corrupt."):
				kept_bak = _read("user://" + String(f)) == "garbage not json"
	var clean_live: bool = not _exists(_lane_file()) and not _exists(_lane_file() + ".bak")
	return [kept_live and kept_bak and clean_live,
		"both corrupt must quarantine %s" % str(quarantined)]


func _t_corrupt_no_backup():
	_write(_lane_file(), "half a save {\"found\": ")
	if svc.load_game():
		return [false, "corrupt live without backup must not load"]
	var q := _files_prefixed("save_selftest.json.corrupt.")
	if q.is_empty():
		return [false, "corrupt file was not preserved as .corrupt.*"]
	return [_read("user://" + String(q[0])) == "half a save {\"found\": ", ""]


func _t_future_schema():
	var future := '{"schema": 999, "found": {"dock_head": true}, "day": 3}'
	_write(_lane_file(), future)
	if svc.load_game():
		return [false, "a newer schema must never load into an older build"]
	# Autosave attempts (the debounced timer, a discovery, a pause) must all leave bytes alone.
	svc.request_save(0.0)
	svc.mark_found("something_new")
	svc.save_now()
	return [_read(_lane_file()) == future, "future-schema bytes must survive every write path"]


func _t_future_in_corrupt_pair():
	# Both copies unreadable, but the truncated live one still says which build wrote it:
	# starting fresh would shred a future game's island, so the lane must lock instead.
	var future_head := '{"schema": 999, "found": {"do'
	_write(_lane_file(), future_head)
	_write(_lane_file() + ".bak", "complete garbage")
	if svc.load_game():
		return [false, "future schema in corrupt pair must not load"]
	svc.save_now()
	var still := _files_prefixed("save_selftest.json")
	for f in still:
		if String(f).contains(".corrupt.") and _read("user://" + String(f)) == future_head:
			return [not _exists(_lane_file()), "quarantined future bytes must be frozen"]
	return [false, "future-schema copy was not quarantined: %s" % str(still)]


func _t_legacy_lane():
	var legacy := '{"v": 1, "found": {"dock_head": true}, "fog": "", "pos": [1, 2, 3], "time": 5.0, "day": 9}'
	_write("user://save.json", legacy)
	# A test lane must never adopt the player's legacy island.
	if svc.load_game():
		return [false, "test lane adopted the legacy save"]
	if _exists(_lane_file()):
		return [false, "adoption wrote a file into a test lane"]
	# The player lane adopts it, keeps the legacy file, and stamps the schema on next save.
	SaveScript.lane_override = ""
	if not svc.load_game():
		return [false, "player lane refused the legacy save"]
	if svc.found.size() != 1 or int(game_dict.day) != 9:
		return [false, "legacy content not loaded"]
	if _read("user://save.json") != legacy:
		return [false, "legacy file was eaten, not adopted"]
	svc.save_now()
	var raw = JSON.parse_string(_read(_lane_file()))
	return [typeof(raw) == TYPE_DICTIONARY and int(raw.schema) == SaveScript.SCHEMA,
		"migrated save must carry the explicit schema"]


func _t_lane_isolation():
	svc.found = {"only_a": true}
	svc.save_now()
	var a_bytes := _read(_lane_file())
	_reset()
	SaveScript.lane_override = "selftest_b"
	if svc.load_game():
		return [false, "lane B loaded lane A's save"]
	svc.found = {"only_b": true}
	svc.save_now()
	return [_read(_lane_file("selftest")) == a_bytes, "lane B's save must not touch lane A"]


func _t_fog_round_trip():
	Atlas.ensure()
	Atlas.reveal_world(105.0, 95.0, 4.0)
	svc.save_now()
	var raw = JSON.parse_string(_read(_lane_file()))
	if typeof(raw) != TYPE_DICTIONARY:
		return [false, "save does not parse"]
	var fog := String(raw.fog)
	if fog.is_empty():
		return [false, "fog key empty after reveal"]
	# Wipe the static fog and load from the save exactly like a cold boot would.
	Atlas.img = null
	Atlas.texture = null
	Atlas.from_base64(fog)
	var c: Vector2i = Island.world_to_map(105.0, 95.0)
	var revealed := Atlas.img.get_pixel(c.x, c.y)
	var far := Atlas.img.get_pixel(2, 2)
	var ok := revealed.a < 0.01 and far.a > 0.5
	return [ok, "revealed pixel a=%.3f far pixel a=%.3f" % [revealed.a, far.a]]


func _t_rituals():
	## M11 (docs/SLICE-OF-LIFE.md): the rituals key is additive, typed and honest about the
	## day boundary. The whole availability grammar lives in the service, so this is the
	## case that proves a relaunch cannot repeat today's ritual.
	svc.rituals = {"harbor_soup": {"last_day": 80, "count": 3}}
	svc.save_now()
	var raw = JSON.parse_string(_read(_lane_file()))
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("rituals", null)) != TYPE_DICTIONARY:
		return [false, "rituals key missing on disk"]
	_reset()
	if not svc.load_game():
		return [false, "load failed"]
	var ok: bool = (
		svc.ritual_state("harbor_soup", 80) == "done_today"
		and svc.ritual_state("harbor_soup", 81) == "done_before"
		and svc.ritual_state("harbor_soup", 82) == "done_before"
		and svc.ritual_state("never_done", 80) == "available"
		and not svc.can_do("harbor_soup", 80)
		and svc.can_do("harbor_soup", 81)
		and svc.ritual_count("harbor_soup") == 3)
	if not ok:
		return [false, "availability grammar wrong after a reload"]
	# Doing it spends the day, then refusing is a no-op that writes nothing.
	if not svc.do_ritual("harbor_soup", 81):
		return [false, "do_ritual refused an available day"]
	if svc.can_do("harbor_soup", 81) or svc.ritual_count("harbor_soup") != 4:
		return [false, "count/last_day did not advance"]
	if svc.do_ritual("harbor_soup", 81):
		return [false, "the same day could be done twice"]
	svc.save_now()
	_reset()
	if not svc.load_game():
		return [false, "reload after do_ritual failed"]
	if svc.ritual_count("harbor_soup") != 4 or svc.ritual_state("harbor_soup", 81) != "done_today":
		return [false, "count did not survive the relaunch"]
	# A hand-edited entry of the wrong shape is dropped, never coerced.
	var bad := {"harbor_soup": {"last_day": "81", "count": 4}, "peat_fire": {"last_day": 5, "count": 1}}
	svc.rituals = bad
	svc.save_now()
	_reset()
	if not svc.load_game():
		return [false, "reload after a hand-edited rituals key failed"]
	if svc.rituals.has("harbor_soup"):
		return [false, "a string last_day was coerced instead of dropped"]
	if svc.ritual_count("peat_fire") != 1:
		return [false, "a well-formed sibling entry was dropped with the bad one"]
	return [true, ""]


func _t_pos_time_day():
	game_dict.player.global_position = Vector3(-101.25, 3.5, 77.8125)
	game_dict.world_time = 91023.25
	game_dict.day = 379
	svc.save_now()
	var want_pos: Vector3 = game_dict.player.global_position
	var want_t: float = game_dict.world_time
	var want_d: int = game_dict.day
	_reset()
	if not svc.load_game():
		return [false, "load failed"]
	var ok: bool = (game_dict.player.global_position == want_pos
		and float(game_dict.world_time) == want_t and int(game_dict.day) == want_d)
	return [ok, "pos/time/day must round trip exactly (JSON float precision is full)"]


func _t_no_tmp():
	_seed_rich_state()
	svc.save_now()
	var left := _files_prefixed("save_selftest.json" + SaveScript.TMP_SUFFIX)
	if not left.is_empty():
		return [false, "temp file left behind: %s" % str(left)]
	# Recovery path must clean its temp too.
	svc.save_now()
	_reset()
	_write(_lane_file(), "corrupt")
	svc.load_game()
	left = _files_prefixed("save_selftest.json" + SaveScript.TMP_SUFFIX)
	return [left.is_empty(), "recovery left a temp file: %s" % str(left)]