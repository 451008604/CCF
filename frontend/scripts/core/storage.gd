class_name StorageService
extends RefCounted

const FILE_PATH := "user://ccf_frontend.cfg"
const SECTION := "data"
var _config := ConfigFile.new()

func _init() -> void:
	_config.load(FILE_PATH)

func set_data(key: String, value: Variant) -> void:
	var stored_value: Variant = value
	if value is Dictionary or value is Array:
		stored_value = JSON.stringify(value)
	_config.set_value(SECTION, key, stored_value)
	var error: Error = _config.save(FILE_PATH)
	if error != OK and App.log:
		App.log.error("数据存储失败", {"key": key, "error": error})

func get_text(key: String, default_value: String = "") -> String:
	var value: Variant = _config.get_value(SECTION, key, default_value)
	return str(value) if value != null else default_value

func get_number(key: String, default_value: float = 0.0) -> float:
	var value: Variant = _config.get_value(SECTION, key, default_value)
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return float(value)
	var text_value: String = str(value)
	return float(text_value) if text_value.is_valid_float() else default_value

func get_json(key: String, default_value: Dictionary = {}) -> Dictionary:
	if not _config.has_section_key(SECTION, key):
		return default_value.duplicate(true)
	var raw: Variant = _config.get_value(SECTION, key, "")
	if raw == null:
		return default_value.duplicate(true)
	if raw is Dictionary:
		return (raw as Dictionary).duplicate(true)
	var text: String = str(raw)
	if text.is_empty():
		return default_value.duplicate(true)
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else default_value.duplicate(true)

func remove_data(key: String) -> void:
	if not _config.has_section_key(SECTION, key):
		return
	_config.erase_section_key(SECTION, key)
	_config.save(FILE_PATH)

func clear_all_data() -> void:
	_config = ConfigFile.new()
	_config.save(FILE_PATH)
