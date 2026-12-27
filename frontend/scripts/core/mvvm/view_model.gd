class_name ViewModel
extends RefCounted

## 响应式 ViewModel
## 通过显式状态字典与点路径读写实现响应式通知，支持精确路径、父路径、通配符 "*" 与逗号多路径监听。


class WatchEntry extends RefCounted:
	var callback: Callable
	var active: bool = true

	func _init(cb: Callable) -> void:
		callback = cb


var state: Dictionary = {}
var _watchers: Dictionary = {}


func _init(initial_state: Dictionary = {}) -> void:
	state = initial_state.duplicate(true)


## 按点路径读取属性值，支持 "" / "*" 返回完整 state，以及 "hero.level" 等嵌套路径。
func get_value(path: String, default_value: Variant = null) -> Variant:
	var trimmed: String = path.strip_edges()
	if trimmed.is_empty() or trimmed == "*":
		return state

	var parts: PackedStringArray = trimmed.split(".", false)
	var cur: Variant = state
	for part: String in parts:
		if cur is Dictionary:
			var dict: Dictionary = cur
			if not dict.has(part):
				return default_value
			cur = dict[part]
		else:
			return default_value
	return cur


## 按点路径设置属性值（自动创建中间 Dictionary），值未变化时跳过通知，否则通知精确路径、父路径和 "*"。
func set_value(path: String, value: Variant) -> bool:
	var trimmed: String = path.strip_edges()
	if trimmed.is_empty() or trimmed == "*":
		return false

	var parts: PackedStringArray = trimmed.split(".", false)
	if parts.is_empty():
		return false

	var cur: Dictionary = state
	for i: int in range(parts.size() - 1):
		var segment: String = parts[i]
		if not cur.has(segment) or not (cur[segment] is Dictionary):
			cur[segment] = {}
		cur = cur[segment]

	var leaf_key: String = parts[parts.size() - 1]
	var had_key: bool = cur.has(leaf_key)
	var old_val: Variant = cur[leaf_key] if had_key else null
	if had_key and typeof(old_val) == typeof(value) and old_val == value:
		return true

	cur[leaf_key] = value
	var normalized_path: String = ".".join(parts)
	_notify(normalized_path, value, old_val)
	return true


## 批量更新多个字段（支持点路径键名）。
func patch(values: Dictionary) -> void:
	for key: Variant in values.keys():
		set_value(str(key), values[key])


## 监听路径变更，支持单路径、逗号分隔多路径（"heroName,level,gold"）或 "*"。
## 返回取消订阅 Callable；单次通知过程中自动去重并清理失效回调。
func watch(path: String, callback: Callable, immediate: bool = true) -> Callable:
	if not callback.is_valid():
		return func() -> void: pass

	var paths: Array[String] = _normalize_paths(path)
	var entry: WatchEntry = WatchEntry.new(callback)
	for key: String in paths:
		if not _watchers.has(key):
			_watchers[key] = []
		var list: Array = _watchers[key]
		list.append(entry)

	if immediate:
		var init_path: String = paths[0] if paths.size() == 1 else "*"
		var init_val: Variant = get_value(init_path)
		if entry.active and entry.callback.is_valid():
			entry.callback.call(init_val, init_val, init_path)

	var unsub_paths: Array[String] = paths.duplicate()
	return func() -> void:
		entry.active = false
		for key: String in unsub_paths:
			if not _watchers.has(key):
				continue
			var list: Array = _watchers[key]
			list.erase(entry)
			if list.is_empty():
				_watchers.erase(key)


## 清空当前 ViewModel 的所有监听者。
func clear_watchers() -> void:
	for key: Variant in _watchers.keys():
		var list: Array = _watchers[key]
		for item: Variant in list:
			var entry: WatchEntry = item as WatchEntry
			if entry != null:
				entry.active = false
	_watchers.clear()


func _normalize_paths(path: String) -> Array[String]:
	var trimmed: String = path.strip_edges()
	if trimmed.is_empty() or trimmed == "*":
		return ["*"]

	var result: Array[String] = []
	var raw_parts: PackedStringArray = trimmed.split(",", false)
	for raw: String in raw_parts:
		var cleaned: String = raw.strip_edges()
		if not cleaned.is_empty() and not result.has(cleaned):
			result.append(cleaned)

	if result.is_empty():
		return ["*"]
	return result


func _notify(changed_path: String, new_val: Variant, old_val: Variant) -> void:
	var notified: Dictionary = {}

	# 1. 精确路径匹配
	_emit_for(changed_path, new_val, old_val, changed_path, notified)

	# 2. 父路径匹配（如监听 "hero"，当 "hero.level" 变更时触发）
	var parts: PackedStringArray = changed_path.split(".", false)
	for i: int in range(parts.size() - 1, 0, -1):
		var parent_parts: PackedStringArray = parts.slice(0, i)
		var parent_path: String = ".".join(parent_parts)
		var parent_val: Variant = get_value(parent_path)
		_emit_for(parent_path, parent_val, parent_val, changed_path, notified)

	# 3. 通配符 "*" 匹配
	_emit_for("*", state, state, changed_path, notified)


func _emit_for(
	watch_key: String,
	val: Variant,
	prev: Variant,
	changed_path: String,
	notified: Dictionary
) -> void:
	if not _watchers.has(watch_key):
		return

	var list: Array = _watchers[watch_key]
	var snapshot: Array = list.duplicate()
	var invalid_entries: Array = []

	for item: Variant in snapshot:
		var entry: WatchEntry = item as WatchEntry
		if entry == null or not entry.active or not entry.callback.is_valid():
			invalid_entries.append(item)
			continue
		if notified.has(entry):
			continue
		notified[entry] = true
		entry.callback.call(val, prev, changed_path)

	if not invalid_entries.is_empty() and _watchers.has(watch_key):
		var live_list: Array = _watchers[watch_key]
		for bad: Variant in invalid_entries:
			live_list.erase(bad)
		if live_list.is_empty():
			_watchers.erase(watch_key)
