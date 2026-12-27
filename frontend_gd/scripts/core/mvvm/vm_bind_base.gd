class_name VMBindBase
extends Node

## MVVM 声明式绑定节点基类
## - 自动订阅命名 ViewModel 的路径变更（支持晚绑定）
## - 可选自动订阅多语言切换事件（FrameEvents.LANGUAGE_CHANGED）
## - 离开场景树（_exit_tree）时自动解绑，防止内存泄漏

@export var vm_name: String = ""
@export var watch_path: String = "*"
@export var auto_refresh_on_lang_change: bool = true

var _unwatch: Callable = Callable()
var _lang_subscribed: bool = false


func _ready() -> void:
	if Engine.is_editor_hint():
		return
	_subscribe_language()
	_bind_vm()


func _exit_tree() -> void:
	_unbind_vm()
	_unsubscribe_language()


## 运行时动态修改绑定目标并重新订阅。
func rebind(new_vm_name: String = "", new_watch_path: String = "") -> void:
	if not new_vm_name.is_empty():
		vm_name = new_vm_name
	if not new_watch_path.is_empty():
		watch_path = new_watch_path
	_unbind_vm()
	_bind_vm()


func get_view_model() -> ViewModel:
	if vm_name.is_empty() or App == null or App.vm == null:
		return null
	return App.vm.get_vm(vm_name)


func refresh_view() -> void:
	if not is_instance_valid(self) or is_queued_for_deletion():
		return
	var effective_path: String = _get_effective_path()
	var val: Variant = null
	if not vm_name.is_empty() and App != null and App.vm != null:
		var query_path: String = _get_query_path(effective_path)
		val = App.vm.get_value(vm_name, query_path)
	_on_view_update(val, val, effective_path)


func _bind_vm() -> void:
	var effective_path: String = _get_effective_path()
	if not vm_name.is_empty() and App != null and App.vm != null:
		_unwatch = App.vm.watch(vm_name, effective_path, _handle_vm_update, true)
	else:
		refresh_view()


func _unbind_vm() -> void:
	if _unwatch.is_valid():
		_unwatch.call()
	_unwatch = Callable()


func _subscribe_language() -> void:
	if not auto_refresh_on_lang_change or _lang_subscribed:
		return
	if App != null and App.event_bus != null:
		App.event_bus.subscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)
		_lang_subscribed = true


func _unsubscribe_language() -> void:
	if not _lang_subscribed:
		return
	if App != null and App.event_bus != null:
		App.event_bus.unsubscribe(FrameEvents.LANGUAGE_CHANGED, _on_language_changed)
	_lang_subscribed = false


func _on_language_changed(_language_code: String = "") -> void:
	refresh_view()


func _handle_vm_update(new_val: Variant, old_val: Variant, path: String) -> void:
	if not is_instance_valid(self) or is_queued_for_deletion():
		return
	_on_view_update(new_val, old_val, path)


func _get_effective_path() -> String:
	var trimmed: String = watch_path.strip_edges()
	return "*" if trimmed.is_empty() else trimmed


func _get_query_path(effective_path: String) -> String:
	var parts: PackedStringArray = effective_path.split(",", false)
	if parts.size() == 1:
		return parts[0].strip_edges()
	return "*"


## 子类重写：根据最新 ViewModel 数据和当前语言刷新视图。
func _on_view_update(_new_val: Variant, _old_val: Variant, _path: String) -> void:
	pass
