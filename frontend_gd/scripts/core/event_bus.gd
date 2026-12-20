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
	var callbacks: Array = []
	if _listeners.has(event_name):
		callbacks = _listeners[event_name].duplicate()
	for callback in callbacks:
		if callback is Callable and callback.is_valid():
			callback.callv(payload)
