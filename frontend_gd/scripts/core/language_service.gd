class_name LanguageService
extends RefCounted

var current_language: String = "zh"
var _language_data: Dictionary = {}
var _template_regex: RegEx = RegEx.new()

func _init() -> void:
	_template_regex.compile("\\{(@?)([\\w.]+)\\}")

func initialize() -> void:
	var saved: String = App.storage.get_text("language")
	var system_language: String = OS.get_locale_language().to_lower()
	var preferred: String = saved if not saved.is_empty() else ("en" if system_language == "en" else "zh")
	load_language(preferred)

func load_language(language_code: String) -> void:
	var target_code: String = language_code
	var path: String = "res://locales/%s.json" % target_code
	if not FileAccess.file_exists(path):
		if App.log:
			App.log.warn("语言文件不存在，使用中文", target_code)
		target_code = "zh"
		path = "res://locales/zh.json"
	if not _language_data.has(target_code):
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file:
			var parsed: Variant = JSON.parse_string(file.get_as_text())
			_language_data[target_code] = parsed if parsed is Dictionary else {}
		else:
			_language_data[target_code] = {}
	current_language = target_code
	App.storage.set_data("language", current_language)
	if App.event_bus:
		App.event_bus.emit_event(FrameEvents.LANGUAGE_CHANGED, [current_language])

func change_language(language_code: String) -> void:
	if language_code == current_language and not _language_data.is_empty():
		return
	load_language(language_code)

func text(key: String, params: Dictionary = {}, default_value: String = "") -> String:
	var raw_values: Variant = _language_data.get(current_language, {})
	var values: Dictionary = raw_values if raw_values is Dictionary else {}
	var raw: String = str(values[key]) if values.has(key) else default_value
	if params.is_empty():
		return raw
	return format_template(raw, params)

func format_template(template: String, data: Dictionary = {}) -> String:
	if template.is_empty() or data.is_empty():
		return template
	var matches: Array[RegExMatch] = _template_regex.search_all(template)
	if matches.is_empty():
		return template
	var result: String = ""
	var last_index: int = 0
	for m: RegExMatch in matches:
		var start_idx: int = m.get_start(0)
		var end_idx: int = m.get_end(0)
		result += template.substr(last_index, start_idx - last_index)
		var full_match: String = m.get_string(0)
		var prefix: String = m.get_string(1)
		var path: String = m.get_string(2)
		var resolved: Dictionary = _resolve_path(data, path)
		if not bool(resolved.get("found", false)):
			result += full_match
		else:
			var val: Variant = resolved.get("value", null)
			if val == null:
				result += full_match
			elif prefix == "@":
				var sub_key: String = str(val)
				result += text(sub_key, {}, sub_key)
			else:
				result += str(val)
		last_index = end_idx
	result += template.substr(last_index)
	return result

func _resolve_path(source: Dictionary, path: String) -> Dictionary:
	if path.is_empty():
		return {"found": false, "value": null}
	if source.has(path):
		return {"found": true, "value": source[path]}
	var parts: PackedStringArray = path.split(".")
	var current: Variant = source
	for part: String in parts:
		if current is Dictionary:
			var current_dict: Dictionary = current
			if not current_dict.has(part):
				return {"found": false, "value": null}
			current = current_dict[part]
		else:
			return {"found": false, "value": null}
	return {"found": true, "value": current}
