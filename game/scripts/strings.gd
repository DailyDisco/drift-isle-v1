extends Node
## M2 string spine. strings.csv is the single source of English text; every player-facing
## display site resolves a key with tr(KEY). English is the fallback locale set in
## project.godot, so any device locale renders the same English the M0 build shipped.

const CATALOG := "res://content/i18n/strings.csv"

var rows := 0

func _ready() -> void:
	var f := FileAccess.open(CATALOG, FileAccess.READ)
	if f == null:
		_fail("cannot open %s" % CATALOG)
		return
	var head := f.get_csv_line()
	if head.size() != 2 or String(head[0]) != "keys" or String(head[1]) != "en":
		_fail("bad header %s" % str(head))
		return
	var en := Translation.new()
	en.locale = "en"
	while not f.eof_reached():
		var row := f.get_csv_line()
		if row.size() == 1 and String(row[0]).is_empty():
			continue
		if row.size() != 2 or String(row[0]).strip_edges().is_empty() or String(row[1]).is_empty():
			_fail("bad row %d: %s" % [rows + 2, str(row)])
			return
		en.add_message(String(row[0]), String(row[1]))
		rows += 1
	f.close()
	TranslationServer.add_translation(en)
	print("I18N en rows=%d locale=%s fallback=en" % [rows, TranslationServer.get_locale()])


func _fail(why: String) -> void:
	## A broken catalog must never ship as raw keys on screen: stop the boot loudly.
	push_error("I18N: %s" % why)
	get_tree().call_deferred("quit", 1)
