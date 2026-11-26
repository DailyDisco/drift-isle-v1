extends Node
## M2 string spine. strings.csv is the single source of player text; every display
## site resolves a key with tr(KEY). M3 added the `es` column and the additive
## `language` setting (system|en|es) in SaveService.settings. This autoload readies
## after SaveService has loaded the save, so apply_language() runs here once before
## the first paint, and SaveService calls it again on every live switch. English
## remains the fallback locale in project.godot: a missing translation can never
## show a raw key on screen.

const CATALOG := "res://content/i18n/strings.csv"

var rows := 0        # en rows registered
var es_rows := 0     # es rows registered


func _ready() -> void:
	var f := FileAccess.open(CATALOG, FileAccess.READ)
	if f == null:
		_fail("cannot open %s" % CATALOG)
		return
	var head := f.get_csv_line()
	if head.size() != 3 or String(head[0]) != "keys" or String(head[1]) != "en" or String(head[2]) != "es":
		_fail("bad header %s" % str(head))
		return
	var en := Translation.new()
	en.locale = "en"
	var es := Translation.new()
	es.locale = "es"
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() == 1 and String(row[0]).is_empty():
			continue
		if row.size() != 3:
			_fail("bad row %d: %s" % [rows + 2, str(row)])
			return
		if String(row[0]).strip_edges().is_empty() or String(row[1]).is_empty() or String(row[2]).is_empty():
			_fail("bad row %d: %s" % [rows + 2, str(row)])
			return
		en.add_message(String(row[0]), String(row[1]))
		es.add_message(String(row[0]), String(row[2]))
		rows += 1
	f.close()
	TranslationServer.add_translation(en)
	TranslationServer.add_translation(es)
	es_rows = rows
	apply_language()


func apply_language() -> void:
	## Resolve the stored `language` setting to a registered locale and switch now.
	## "system" follows the device language when we ship that tongue, else English.
	## The gate and the M3 acceptance read the SETTINGS line for the stored value and
	## the I18N lines for what is actually active.
	var want := "system"
	# has_method: the M1 save-test harness stubs /root/SaveService as a bare Node while it
	# installs the real script; strings must not crash before that swap lands.
	var ss := get_node_or_null("/root/SaveService")
	if ss != null and ss.has_method("setting"):
		want = String(ss.setting("language"))
	var active := want
	if want == "system":
		# OS.get_locale_language() returns the short code ("es", "en"); probed, not guessed.
		active = "es" if OS.get_locale_language().to_lower().begins_with("es") else "en"
	elif active != "en" and active != "es":
		active = "en"
	TranslationServer.set_locale(active)
	print("SETTINGS language=%s" % want)
	print("I18N en rows=%d locale=%s fallback=en" % [rows, active])
	print("I18N es rows=%d language=%s active=%s" % [es_rows, want, active])


func _fail(why: String) -> void:
	## A broken catalog must never ship as raw keys on screen: stop the boot loudly.
	push_error("I18N: %s" % why)
	get_tree().call_deferred("quit", 1)