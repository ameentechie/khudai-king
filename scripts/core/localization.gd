extends RefCounted

const SUPPORTED_LANGUAGES := ["en", "hi", "ml", "ar"]

var language := "en"
var _messages: Dictionary = {}


func _init(locale: String = "en") -> void:
	set_language(locale)


func set_language(locale: String) -> void:
	language = locale if SUPPORTED_LANGUAGES.has(locale) else "en"
	var path := "res://data/locales/%s.json" % language
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_messages = {}
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	_messages = parsed if parsed is Dictionary else {}


func text(key: String) -> String:
	return str(_messages.get(key, key))


func is_rtl() -> bool:
	return language == "ar"
