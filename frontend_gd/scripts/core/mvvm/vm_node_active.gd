class_name VMNodeActive
extends VMBindBase

## MVVM 节点显隐绑定组件
## 根据 ViewModel 指定路径的值与条件（truthy/falsy/==/!=/>/>=/</<=）自动切换目标 CanvasItem 的 visible。
## Godot 中 CanvasItem.visible = false 不会触发 _exit_tree()，因此保持订阅并可反复显隐切换。

@export var target_path: NodePath
@export var compare_op: String = "truthy"
@export var compare_value: String = ""
@export var invert: bool = false


func _init() -> void:
	auto_refresh_on_lang_change = false


func _on_view_update(new_val: Variant, _old_val: Variant, _path: String) -> void:
	var target: CanvasItem = _resolve_target()
	if target == null or not is_instance_valid(target) or target.is_queued_for_deletion():
		return

	var matched: bool = _evaluate(new_val)
	target.visible = (not matched) if invert else matched


func _resolve_target() -> CanvasItem:
	if not target_path.is_empty():
		var node: Node = get_node_or_null(target_path)
		if node is CanvasItem:
			return node as CanvasItem
		return null

	var parent_node: Node = get_parent()
	if parent_node is CanvasItem:
		return parent_node as CanvasItem
	return null


func _evaluate(val: Variant) -> bool:
	var op: String = compare_op.strip_edges().to_lower()
	if op.is_empty() or op == "truthy":
		return _is_truthy(val)
	if op == "falsy":
		return not _is_truthy(val)

	match op:
		"==", "===":
			return _equals(val, compare_value)
		"!=", "!==":
			return not _equals(val, compare_value)
		">":
			var lhs: float = _to_number(val)
			var rhs: float = _to_number(compare_value)
			if is_nan(lhs) or is_nan(rhs):
				return false
			return lhs > rhs
		">=":
			var lhs: float = _to_number(val)
			var rhs: float = _to_number(compare_value)
			if is_nan(lhs) or is_nan(rhs):
				return false
			return lhs >= rhs
		"<":
			var lhs: float = _to_number(val)
			var rhs: float = _to_number(compare_value)
			if is_nan(lhs) or is_nan(rhs):
				return false
			return lhs < rhs
		"<=":
			var lhs: float = _to_number(val)
			var rhs: float = _to_number(compare_value)
			if is_nan(lhs) or is_nan(rhs):
				return false
			return lhs <= rhs
		_:
			return _is_truthy(val)


func _is_truthy(val: Variant) -> bool:
	if val == null:
		return false
	if val is bool:
		return val as bool
	if val is int:
		return (val as int) != 0
	if val is float:
		var f: float = val as float
		return f != 0.0 and not is_nan(f)
	if val is String or val is StringName:
		return not str(val).is_empty()
	if val is Array:
		return not (val as Array).is_empty()
	if val is Dictionary:
		return not (val as Dictionary).is_empty()
	return bool(val)


func _equals(val: Variant, raw_target: String) -> bool:
	var trimmed_target: String = raw_target.strip_edges()
	if val == null:
		var lower_null: String = trimmed_target.to_lower()
		return lower_null.is_empty() or lower_null == "null"
	if val is bool:
		var lower_bool: String = trimmed_target.to_lower()
		var target_bool: bool = (lower_bool == "true" or lower_bool == "1")
		return (val as bool) == target_bool
	if val is int or val is float:
		if trimmed_target.is_valid_float():
			return float(val) == trimmed_target.to_float()
		return str(val) == raw_target
	return str(val) == raw_target


func _to_number(val: Variant) -> float:
	if val is int or val is float:
		return float(val)
	if val is bool:
		return 1.0 if (val as bool) else 0.0
	if val is String or val is StringName:
		var trimmed: String = str(val).strip_edges()
		if trimmed.is_valid_float():
			return trimmed.to_float()
	return NAN
