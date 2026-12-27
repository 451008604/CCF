class_name ComponentBase
extends Control

var _subscriptions: Array[Dictionary] = []

func _ready() -> void:
	var close_node: Node = get_node_or_null("btn_close")
	if close_node == null:
		close_node = find_child("btn_close", true, false)
	if close_node is BaseButton:
		bind_button_click(close_node, _on_default_close_pressed)
	_on_ready_after()

func _on_ready_after() -> void:
	pass

func _on_default_close_pressed() -> void:
	if App.ui:
		App.ui.close_panel(self)

func bind_button_click(node_or_path: Variant, callback: Callable) -> void:
	var target: Node = null
	if node_or_path is Node:
		target = node_or_path as Node
	elif node_or_path is NodePath:
		target = get_node_or_null(node_or_path as NodePath)
	elif node_or_path is String:
		target = get_node_or_null(NodePath(node_or_path as String))
	if not (target is BaseButton) or not callback.is_valid():
		return
	var button: BaseButton = target as BaseButton
	if not button.pressed.is_connected(callback):
		button.pressed.connect(callback)
	if not button.has_meta("_ccf_press_anim_bound"):
		button.set_meta("_ccf_press_anim_bound", true)
		var on_down: Callable = func() -> void:
			if is_instance_valid(button):
				button.pivot_offset = button.size * 0.5
				button.scale = Vector2(0.95, 0.95)
		var on_up: Callable = func() -> void:
			if is_instance_valid(button):
				button.scale = Vector2.ONE
		button.button_down.connect(on_down)
		button.button_up.connect(on_up)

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
	for subscription: Dictionary in _subscriptions:
		var ev_name: StringName = subscription["event"]
		var cb: Callable = subscription["callback"]
		App.event_bus.unsubscribe(ev_name, cb)
	_subscriptions.clear()
