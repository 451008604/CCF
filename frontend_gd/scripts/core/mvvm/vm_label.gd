class_name VMLabel
extends Label

## 支持多语言切换的 MVVM 文本绑定节点
##
## 四种渲染模式（按优先级）：
## 1. i18n_key 非空：使用 App.language.text(i18n_key, context, fallback)（支持 {field} 与 {@i18nField} 插值）
## 2. value_is_i18n_key 为 true：将监听值作为语言 Key 进行翻译
## 3. template 非空：使用 App.language.format_template(template, context) 进行模板插值
## 4. 直接显示监听值（null 时回退到 default_text）

@export var vm_name: String = ""
@export var watch_path: String = "*"
@export var i18n_key: String = ""
@export var template: String = ""
@export var value_is_i18n_key: bool = false
@export var default_text: String = ""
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


## 运行时动态重新绑定 ViewModel 与监听路径。
func rebind(new_vm_name: String = "", new_watch_path: String = "") -> void:
	if not new_vm_name.is_empty():
		vm_name = new_vm_name
	if not new_watch_path.is_empty():
		watch_path = new_watch_path
	_unbind_vm()
	_bind_vm()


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
		_unwatch = App.vm.watch(vm_name, effective_path, _on_view_update, true)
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


func _on_view_update(new_val: Variant, _old_val: Variant = null, _path: String = "") -> void:
	if not is_instance_valid(self) or is_queued_for_deletion():
		return

	var context: Dictionary = {}
	if not vm_name.is_empty() and App != null and App.vm != null:
		var vm: ViewModel = App.vm.get_vm(vm_name)
		if vm != null:
			context = vm.state

	var rendered: String = ""
	if not i18n_key.is_empty():
		var fallback: String = default_text if not default_text.is_empty() else i18n_key
		if App != null and App.language != null:
			rendered = App.language.text(i18n_key, context, fallback)
		else:
			rendered = fallback
	elif value_is_i18n_key:
		var dynamic_key: String = str(new_val) if new_val != null else ""
		if dynamic_key.is_empty():
			rendered = default_text
		else:
			var fallback: String = default_text if not default_text.is_empty() else dynamic_key
			if App != null and App.language != null:
				rendered = App.language.text(dynamic_key, context, fallback)
			else:
				rendered = fallback
	elif not template.is_empty():
		if App != null and App.language != null:
			rendered = App.language.format_template(template, context)
		else:
			rendered = template
	elif new_val != null:
		if new_val is Dictionary or new_val is Array:
			rendered = JSON.stringify(new_val)
		else:
			rendered = str(new_val)
	else:
		rendered = default_text

	text = rendered


func _get_effective_path() -> String:
	var trimmed: String = watch_path.strip_edges()
	return "*" if trimmed.is_empty() else trimmed


func _get_query_path(effective_path: String) -> String:
	var parts: PackedStringArray = effective_path.split(",", false)
	if parts.size() == 1:
		return parts[0].strip_edges()
	return "*"
