class_name VMService
extends RefCounted

## 全局命名 ViewModel 注册表（挂载于 App.vm）
## 支持按名称创建/注册/获取 ViewModel，并完整支持晚绑定（View 先于 ViewModel 注册时自动挂载监听）。


class PendingWatch extends RefCounted:
	var path: String = "*"
	var callback: Callable = Callable()
	var immediate: bool = true
	var unsubscribe: Callable = Callable()
	var active: bool = true

	func _init(p_path: String, p_callback: Callable, p_immediate: bool) -> void:
		path = p_path
		callback = p_callback
		immediate = p_immediate


var _vms: Dictionary = {}
var _pending: Dictionary = {}


## 创建并注册命名 ViewModel；若同名已存在，则替换并自动重新衔接已有监听。
func create(vm_name: String, initial_state: Dictionary = {}) -> ViewModel:
	var model: ViewModel = ViewModel.new(initial_state)
	return register(vm_name, model)


## 注册已有 ViewModel 实例，并自动挂载/续订该名称下所有等待或已存在的监听者。
func register(vm_name: String, model: ViewModel) -> ViewModel:
	if vm_name.is_empty() or model == null:
		return model

	_vms[vm_name] = model
	if _pending.has(vm_name):
		var pending_list: Array = _pending[vm_name]
		var snapshot: Array = pending_list.duplicate()
		var stale: Array = []
		for item: Variant in snapshot:
			var rec: PendingWatch = item as PendingWatch
			if rec == null or not rec.active or not rec.callback.is_valid():
				if rec != null and rec.unsubscribe.is_valid():
					rec.unsubscribe.call()
					rec.unsubscribe = Callable()
				stale.append(item)
				continue
			if rec.unsubscribe.is_valid():
				rec.unsubscribe.call()
			rec.unsubscribe = model.watch(rec.path, rec.callback, rec.immediate)

		if not stale.is_empty() and _pending.has(vm_name):
			var live_list: Array = _pending[vm_name]
			for bad: Variant in stale:
				live_list.erase(bad)
			if live_list.is_empty():
				_pending.erase(vm_name)

	return model


## 获取已注册的 ViewModel，不存在时返回 null。
func get_vm(vm_name: String) -> ViewModel:
	if not _vms.has(vm_name):
		return null
	var model: ViewModel = _vms[vm_name] as ViewModel
	return model


## 判断指定名称的 ViewModel 是否已注册。
func has_vm(vm_name: String) -> bool:
	return _vms.has(vm_name)


## 注销指定名称的 ViewModel（保留晚绑定记录以便后续重新注册时自动恢复）。
func unregister(vm_name: String) -> void:
	if _vms.has(vm_name):
		var model: ViewModel = _vms[vm_name] as ViewModel
		if model != null:
			model.clear_watchers()
		_vms.erase(vm_name)

	if _pending.has(vm_name):
		var pending_list: Array = _pending[vm_name]
		for item: Variant in pending_list:
			var rec: PendingWatch = item as PendingWatch
			if rec != null:
				rec.unsubscribe = Callable()


## 读取指定命名 ViewModel 的路径值。
func get_value(vm_name: String, path: String, default_value: Variant = null) -> Variant:
	var model: ViewModel = get_vm(vm_name)
	if model == null:
		return default_value
	return model.get_value(path, default_value)


## 设置指定命名 ViewModel 的路径值。
func set_value(vm_name: String, path: String, value: Variant) -> bool:
	var model: ViewModel = get_vm(vm_name)
	if model == null:
		return false
	return model.set_value(path, value)


## 监听指定命名 ViewModel 的路径变更（支持晚绑定，并在重新注册同名 VM 时自动续订）。
func watch(
	vm_name: String,
	path: String,
	callback: Callable,
	immediate: bool = true
) -> Callable:
	if vm_name.is_empty() or not callback.is_valid():
		return func() -> void: pass

	var record: PendingWatch = PendingWatch.new(path, callback, immediate)
	if not _pending.has(vm_name):
		_pending[vm_name] = []
	var pending_list: Array = _pending[vm_name]
	pending_list.append(record)

	var model: ViewModel = get_vm(vm_name)
	if model != null:
		record.unsubscribe = model.watch(path, callback, immediate)

	return func() -> void:
		record.active = false
		if record.unsubscribe.is_valid():
			record.unsubscribe.call()
		record.unsubscribe = Callable()
		if _pending.has(vm_name):
			var cur_list: Array = _pending[vm_name]
			cur_list.erase(record)
			if cur_list.is_empty():
				_pending.erase(vm_name)
