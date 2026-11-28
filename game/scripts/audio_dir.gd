extends Node
## M9 audio director: the bus layout, the persisted mix, dialogue ducking and the small
## shared one-shots (UI click, dialogue blip). Buses are built at boot rather than shipped
## in a .tres so every entry point (title, world, a relaunch) calls the same idempotent
## `ensure_layout()`, and the AUDIO line prints what the RUNNING process really holds,
## read back from the audio server, not what the settings dictionary claims.
##
## Mix contract (docs/ROADMAP-1.0.md M9, pinned in local://m9-audio-contract.md): five
## buses Master, Music, Ambience, SFX, UI; one persisted level per bus plus a master mute
## in SaveService.settings. A level of 1.0 is unity; -60 dB is the floor so OFF is silence
## rather than a click. Pause is a SEPARATE mute flag OR-ed with the player's mute, so
## resuming can never un-mute a player who muted the island.

const BUSES := ["Music", "Ambience", "SFX", "UI"]
const SLIDER_KEYS := {
	"Music": "vol_music", "Ambience": "vol_amb", "SFX": "vol_sfx", "UI": "vol_ui",
}
const MASTER_KEY := "vol_master"
const MUTE_KEY := "muted"
const DUCK_DB := 6.0          # M9: dialogue pulls the music bed down 6 dB

var _click_stream: AudioStream
var _blip_stream: AudioStream
var _pool: Array = []         # AudioStreamPlayer, one per simultaneous cue
var _pool_i := 0
var _cue_log := {}            # cue id -> plays logged (log the first three, then stop)
var _duck := false            # dialogue ducking active on the Music bus
var _pause_mute := false      # pause half of the Master mute


func _ready() -> void:
	ensure_layout()
	_click_stream = _load("res://audio/click.wav")
	_blip_stream = _load("res://audio/blip.wav")
	# The saved mix reaches the buses on every path that owns settings: the load path,
	# set_setting, reset (all via SaveService routing here) and this boot line.
	if get_node_or_null("/root/SaveService") != null:
		apply_mix("boot")


func ensure_layout() -> void:
	## Append the missing buses in a fixed order, every one sending to Master, so the mix
	## can be set before any listener exists and re-asserted after any scene change.
	for name in BUSES:
		if AudioServer.get_bus_index(name) < 0:
			AudioServer.add_bus()
			var i := AudioServer.get_bus_count() - 1
			AudioServer.set_bus_name(i, name)
			AudioServer.set_bus_send(i, "Master")
	print("AUDIO INIT buses=%d order=%s" % [AudioServer.get_bus_count(), _bus_order()])


func _bus_order() -> String:
	var parts := PackedStringArray()
	for i in AudioServer.get_bus_count():
		parts.append(AudioServer.get_bus_name(i))
	return ",".join(parts)


static func slider_db(v: float) -> float:
	## 1.0 is unity; the floor is -60 dB so OFF is silence and restores without a pop.
	if v <= 0.001:
		return -60.0
	return linear_to_db(clampf(v, 0.001, 1.0))


func _vals() -> Dictionary:
	var ss := get_node_or_null("/root/SaveService")
	return ss.settings if ss != null else {}


func apply_mix(why: String) -> void:
	## Push the persisted settings dictionary onto the live buses, honouring an active
	## duck, then print the AUDIO line with the levels READ BACK from the audio server.
	## That read-back is the whole point: the line cannot claim a level the engine lacks.
	ensure_layout()
	var vals := _vals()
	var mi := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_volume_db(mi, slider_db(float(vals.get(MASTER_KEY, 1.0))))
	AudioServer.set_bus_mute(mi, bool(vals.get(MUTE_KEY, false)) or _pause_mute)
	var mus := AudioServer.get_bus_index("Music")
	AudioServer.set_bus_volume_db(mus, slider_db(float(vals.get(SLIDER_KEYS["Music"], 1.0)))
			- (DUCK_DB if _duck else 0.0))
	for name in ["Ambience", "SFX", "UI"]:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index(name),
				slider_db(float(vals.get(SLIDER_KEYS[name], 1.0))))
	_report(why)


func _report(why: String) -> void:
	var vals := _vals()
	var pct := {}
	for pair in [["Master", MASTER_KEY], ["Music", "vol_music"], ["Ambience", "vol_amb"],
			["SFX", "vol_sfx"], ["UI", "vol_ui"]]:
		pct[pair[0]] = int(round(float(vals.get(pair[1], 1.0)) * 100.0))
	print(("AUDIO why=%s master=%d%% music=%d%% amb=%d%% sfx=%d%% ui=%d%% mute=%d"
			+ " db_master=%.2f db_music=%.2f db_amb=%.2f db_sfx=%.2f db_ui=%.2f") % [
		why, pct["Master"], pct["Music"], pct["Ambience"], pct["SFX"], pct["UI"],
		1 if bool(vals.get(MUTE_KEY, false)) else 0,
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")),
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")),
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambience")),
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")),
		AudioServer.get_bus_volume_db(AudioServer.get_bus_index("UI"))])


func dialogue_duck(on: bool) -> void:
	## M9: while a resident is talking the Music bus drops 6 dB and comes back exactly.
	## The restore INVERTS the live value instead of replaying a captured base, so a
	## slider change made mid-conversation survives: apply_mix keeps re-deriving
	## settings_db - DUCK_DB while the duck is held, and +DUCK_DB unwinds whichever
	## number that produced. The printed dB values are read back from the server, so
	## the line proves the engine moved, not that this function was called.
	if on == _duck:
		return
	_duck = on
	var mi := AudioServer.get_bus_index("Music")
	var was := AudioServer.get_bus_volume_db(mi)
	AudioServer.set_bus_volume_db(mi, was + (DUCK_DB if not on else -DUCK_DB))
	if on:
		print("AUDIO duck=1 base_db=%.2f duck_db=%.2f" % [was,
				AudioServer.get_bus_volume_db(mi)])
	else:
		print("AUDIO duck=0 duck_db=%.2f restored_db=%.2f" % [was,
				AudioServer.get_bus_volume_db(mi)])


func ducking() -> bool:
	return _duck


func set_pause_mute(on: bool) -> void:
	## The pause half of the Master mute, OR-ed with the player's mute setting. The caller
	## (world.set_paused) only calls this on real transitions, so the log line is honest.
	_pause_mute = on
	var muted := bool(_vals().get(MUTE_KEY, false))
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Master"), on or muted)
	print("AUDIO pause=%d" % (1 if on else 0))


func _load(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("missing audio: " + path)
		return null
	return load(path) as AudioStream


func load_wav(path: String) -> AudioStream:
	## Public loader for world-owned streams (footsteps). Callers cache, so the missing
	## -asset warning below fires at most once per path even on a hot footsteps path.
	return _load(path)


func play(bus: String, stream: AudioStream, vol_db := 0.0, pitch := 1.0) -> bool:
	## One-shot on a pooled player so overlapping cues never cut each other off. The pool
	## is bounded: an unbounded player-per-cue is how a footsteps pass dies on a tablet.
	## The bool is "a foot is audible": the FOOT log counts plays, never call attempts,
	## so a saturated pool can never make the log overstate what the mix contains.
	if stream == null:
		return false
	var p: AudioStreamPlayer
	for i in _pool.size():
		var c: AudioStreamPlayer = _pool[(_pool_i + i) % _pool.size()]
		if not c.playing:
			p = c
			_pool_i = (_pool_i + i + 1) % _pool.size()
			break
	if p == null:
		if _pool.size() >= 8:
			return false
		p = AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	p.bus = bus
	p.stream = stream
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()
	return true


func click() -> void:
	play("UI", _click_stream, -4.0)


func ui_open() -> void:
	## A panel opening or closing: the softer sibling of click() (M9). The same click
	## wav at lower gain and a shade lower pitch reads as paper, not a button, so the
	## UI bus tells "page" apart from "press". ui_layer._ui_open_sound calls exactly this.
	play("UI", _click_stream, -9.0, 0.72)


func blip() -> void:
	play("UI", _blip_stream, -6.0)


func cue(path: String, bus := "SFX", vol_db := 0.0, pitch := 1.0) -> bool:
	## A named ambience one-shot with a per-cue log throttle: the first three plays of
	## each cue print an AUDCUE line (the harness asserts those), later plays stay quiet
	## so a 15-minute walk cannot flood logcat.
	var s := _load(path)
	if s == null:
		return false
	var id := path.get_file().get_basename()
	play(bus, s, vol_db, pitch)
	var n := int(_cue_log.get(id, 0)) + 1
	_cue_log[id] = n
	if n <= 3:
		print("AUDCUE %s=%d bus=%s" % [id, n, bus])
	return true