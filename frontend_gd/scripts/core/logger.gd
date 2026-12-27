class_name LogService
extends RefCounted

func info(message: String, details: Variant = null) -> void:
	_log("info", message, details)

func warn(message: String, details: Variant = null) -> void:
	_log("warn", message, details)

func error(message: String, details: Variant = null) -> void:
	_log("error", message, details)

func _log(level: String, message: String, details: Variant) -> void:
	var suffix := ""
	if details != null:
		suffix = " | %s" % str(details)
	print("[%s] %s%s" % [level, message, suffix])
