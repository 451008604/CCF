class_name JsonUtil
extends RefCounted

static func parse(text: String, default_value: Variant = null) -> Variant:
	var result: Variant = JSON.parse_string(text)
	return default_value if result == null else result

static func stringify(value: Variant) -> String:
	return JSON.stringify(value)
