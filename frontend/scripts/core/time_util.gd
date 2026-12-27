class_name TimeUtil
extends RefCounted

static func now_seconds() -> int:
	return int(Time.get_unix_time_from_system())
