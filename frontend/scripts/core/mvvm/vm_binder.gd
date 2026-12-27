class_name VMBinder
extends RefCounted

## 代码式 MVVM 绑定工具（适合在脚本中直接声明绑定）
## 所有绑定均在目标节点触发 tree_exiting 时自动解除，也可通过返回的 Callable 手动释放。


## 将 Label 绑定到指定 ViewModel，同时响应多语言切换事件。
## options 支持：
## - path: String（默认 "*"，支持逗号多路径）
## - i18n_key: String
## - template: String
## - value_is_i18n_key: bool
## - default_text: String
static func bind_label(label: Label, vm: ViewModel, options: Dictionary = {}) -> Callable:
	if label == null or not is_instance_valid(label) or vm == null:
		return func() -> void: pass

	var raw_path: String = str(options.get("path", "*")).strip_edges()
	var watch_path: String = "*" if raw_path.is_empty() else raw_path
	var parts: PackedStringArray = watch_path.split(",", false)
	var query_path: String = parts[0].strip_edges() if parts.size() == 1 else "*"

	var i18n_key: String = str(options.get("i18n_key", ""))
	var template: String = str(options.get("template", ""))
	var value_is_i18n_key: bool = bool(options.get("value_is_i18n_key", false))
	var default_text: String = str(options.get("default_text", ""))

	var render: Callable = func() -> void:
		if not is_instance_valid(label) or label.is_queued_for_deletion():
			return
		var ctx: Dictionary = vm.state
		if not i18n_key.is_empty():
			var fallback: String = default_text if not default_text.is_empty() else i18n_key
			if App != null and App.language != null:
				label.text = App.language.text(i18n_key, ctx, fallback)
			else:
				label.text = fallback
		elif value_is_i18n_key:
			var raw_val: Variant = vm.get_value(query_path)
			var dynamic_key: String = str(raw_val) if raw_val != null else ""
			if dynamic_key.is_empty():
				label.text = default_text
			else:
				var fallback: String = default_text if not default_text.is_empty() else dynamic_key
				if App != null and App.language != null:
					label.text = App.language.text(dynamic_key, ctx, fallback)
				else:
					label.text = fallback
		elif not template.is_empty():
			if App != null and App.language != null:
				label.text = App.language.format_template(template, ctx)
			else:
				label.text = template
		else:
			var raw_val: Variant = vm.get_value(query_path)
			if raw_val != null:
				if raw_val is Dictionary or raw_val is Array:
					label.text = JSON.stringify(raw_val)
				else:
					label.text = str(raw_val)
			else:
				label.text = default_text

	var on_vm_changed: Callable = func(_new_val: Variant, _old_val: Variant, _changed_path: String) -> void:
		render.call()

	var on_lang_changed: Callable = func(_language_code: Variant = null) -> void:
		render.call()

	var state_box: Dictionary = {
		"disposed": false,
		"unwatch": Callable(),
	}

	var unwatch: Callable = vm.watch(watch_path, on_vm_changed, true)
	state_box["unwatch"] = unwatch

	if App != null and App.event_bus != null:
		App.event_bus.subscribe(FrameEvents.LANGUAGE_CHANGED, on_lang_changed)

	var dispose: Callable = func() -> void:
		if bool(state_box["disposed"]):
			return
		state_box["disposed"] = true
		var uw: Callable = state_box["unwatch"]
		if uw.is_valid():
			uw.call()
		state_box["unwatch"] = Callable()
		if App != null and App.event_bus != null:
			App.event_bus.unsubscribe(FrameEvents.LANGUAGE_CHANGED, on_lang_changed)

	label.tree_exiting.connect(dispose, Object.CONNECT_ONE_SHOT)
	return dispose


## 将 CanvasItem 的可见性绑定到 ViewModel 计算条件 predicate.call(val, vm.state)。
static func bind_visible(
	node: CanvasItem,
	vm: ViewModel,
	path: String,
	predicate: Callable
) -> Callable:
	if node == null or not is_instance_valid(node) or vm == null or not predicate.is_valid():
		return func() -> void: pass

	var raw_path: String = path.strip_edges()
	var watch_path: String = "*" if raw_path.is_empty() else raw_path

	var on_vm_changed: Callable = func(val: Variant, _old_val: Variant, _changed_path: String) -> void:
		if not is_instance_valid(node) or node.is_queued_for_deletion():
			return
		if not predicate.is_valid():
			return
		var result: Variant = predicate.call(val, vm.state)
		node.visible = bool(result)

	var state_box: Dictionary = {
		"disposed": false,
		"unwatch": Callable(),
	}

	var unwatch: Callable = vm.watch(watch_path, on_vm_changed, true)
	state_box["unwatch"] = unwatch

	var dispose: Callable = func() -> void:
		if bool(state_box["disposed"]):
			return
		state_box["disposed"] = true
		var uw: Callable = state_box["unwatch"]
		if uw.is_valid():
			uw.call()
		state_box["unwatch"] = Callable()

	node.tree_exiting.connect(dispose, Object.CONNECT_ONE_SHOT)
	return dispose
