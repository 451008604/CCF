class_name BundleService
extends RefCounted

# Godot 不需要 Cocos 的 Bundle，保留一个按目录预加载的兼容入口。
func preload_directory(directory_path: String) -> Array[Resource]:
	var resources: Array[Resource] = []
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return resources
	for file_name in directory.get_files():
		var path := directory_path.path_join(file_name)
		if ResourceLoader.exists(path):
			var resource := ResourceLoader.load(path)
			if resource:
				resources.append(resource)
	return resources
