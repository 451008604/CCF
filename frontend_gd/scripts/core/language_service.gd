class_name LanguageService
extends RefCounted

var current_language := "zh"
var _language_data: Dictionary = {}

func initialize() -> void:
	var saved := App.storage.get_text("language")
	var system_language := OS.get_locale_language().to_lower()
	var preferred := saved if not saved.is_empty() else ("en" if system_language == "en" else "zh")
	load_language(preferred)

func load_language(language_code: String) -> void:
	var path := "res://locales/%s.json" % language_code
	if not FileAccess.file_exists(path):
		App.log.warn("语言文件不存在，使用中文", language_code)
		language_code = "zh"
		path = "res://locales/zh.json"
	if not _language_data.has(language_code):
		var file := FileAccess.open(path, FileAccess.READ)
		if file:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			_language_data[language_code] = parsed if parsed is Dictionary else {}
	current_language = language_code
	App.storage.set_data("language", current_language)
	if App.event_bus:
		App.event_bus.emit_event(FrameEvents.LANGUAGE_CHANGED, [current_language])

func change_language(language_code: String) -> void:
	if language_code == current_language and not _language_data.is_empty():
		return
	load_language(language_code)

func text(key: String, default_value := "") -> String:
	var values: Dictionary = _language_data.get(current_language, {})
	return str(values.get(key, default_value))
