class_name ComponentBase
extends Control

var _subscriptions: Array[Dictionary] = []

func listen(event_name: StringName, callback: Callable) -> void:
	if not App.event_bus:
		return
	App.event_bus.subscribe(event_name, callback)
	_subscriptions.append({"event": event_name, "callback": callback})

func child(path: NodePath) -> Node:
	return get_node_or_null(path)

func _exit_tree() -> void:
	if not App.event_bus:
		return
	for subscription in _subscriptions:
		App.event_bus.unsubscribe(subscription.event, subscription.callback)
	_subscriptions.clear()
