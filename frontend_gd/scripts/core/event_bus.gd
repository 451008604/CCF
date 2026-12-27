class_name EventBus
extends Node

var _listeners: Dictionary = {}

# 只保存有效回调，并允许同一个对象重复监听不同事件。
func subscribe(event_name: StringName, callback: Callable) -> void:
	if not callback.is_valid():
		return
	var callbacks: Array = _listeners.get(event_name, [])
	if not callbacks.has(callback):
		callbacks.append(callback)
	_listeners[event_name] = callbacks

func unsubscribe(event_name: StringName, callback: Callable) -> void:
	if not _listeners.has(event_name):
		return
	var callbacks: Array = _listeners[event_name]
	callbacks.erase(callback)
	if callbacks.is_empty():
		_listeners.erase(event_name)

func emit_event(event_name: StringName, payload: Array = []) -> void:
	# 复制列表，避免回调在广播过程中注销导致遍历失效。
	if not _listeners.has(event_name):
		return
	var current_list: Array = _listeners[event_name]
	var callbacks: Array = current_list.duplicate()
	var has_invalid: bool = false
	for callback: Variant in callbacks:
		if callback is Callable and (callback as Callable).is_valid():
			(callback as Callable).callv(payload)
		else:
			has_invalid = true
	if has_invalid and _listeners.has(event_name):
		var cleaned: Array = []
		for cb: Variant in _listeners[event_name]:
			if cb is Callable and (cb as Callable).is_valid():
				cleaned.append(cb)
		if cleaned.is_empty():
			_listeners.erase(event_name)
		else:
			_listeners[event_name] = cleaned
