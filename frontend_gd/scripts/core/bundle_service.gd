class_name BundleService
extends RefCounted

# Godot 不需要 Cocos 的 Bundle，保留按目录同步/异步预加载的兼容入口。
func preload_directory(dir_path: String, on_progress: Callable = Callable()) -> Array[Resource]:
	var resources: Array[Resource] = []
	var paths: PackedStringArray = _collect_resource_paths(dir_path)
	var total: int = paths.size()
	if total == 0:
		if on_progress.is_valid():
			on_progress.call(1.0)
		return resources
	for i in range(total):
		var resource: Resource = App.resource.load_resource(paths[i])
		if resource != null:
			resources.append(resource)
		if on_progress.is_valid():
			on_progress.call(float(i + 1) / float(total))
	return resources

func preload_directory_async(dir_path: String, on_progress: Callable = Callable()) -> Array[Resource]:
	var resources: Array[Resource] = []
	var paths: PackedStringArray = _collect_resource_paths(dir_path)
	var total: int = paths.size()
	if total == 0:
		if on_progress.is_valid():
			on_progress.call(1.0)
		return resources
	for i in range(total):
		var file_index: int = i
		var file_progress_cb: Callable = Callable()
		if on_progress.is_valid():
			file_progress_cb = func(p: float) -> void:
				if on_progress.is_valid():
					on_progress.call((float(file_index) + clampf(p, 0.0, 1.0)) / float(total))
		var resource: Resource = await App.resource.load_resource_async(paths[file_index], file_progress_cb)
		if resource != null:
			resources.append(resource)
		if on_progress.is_valid():
			on_progress.call(float(file_index + 1) / float(total))
	return resources

func _collect_resource_paths(dir_path: String) -> PackedStringArray:
	var paths: PackedStringArray = PackedStringArray()
	var directory: DirAccess = DirAccess.open(dir_path)
	if directory == null:
		return paths
	for file_name: String in directory.get_files():
		if file_name.ends_with(".import") or file_name.ends_with(".uid"):
			continue
		var path: String = dir_path.path_join(file_name)
		if ResourceLoader.exists(path):
			paths.append(path)
	return paths
