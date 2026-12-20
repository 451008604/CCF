class_name ResourceService
extends RefCounted

func load_resource(resource_path: String) -> Resource:
	if not ResourceLoader.exists(resource_path):
		App.log.error("资源不存在", resource_path)
		return null
	return ResourceLoader.load(resource_path)

func load_scene(scene_path: String) -> PackedScene:
	var resource := load_resource(scene_path)
	return resource as PackedScene

func release_resource(_resource_path: String) -> void:
	# Godot 由资源引用计数管理生命周期，此方法保留迁移后的调用位置。
	pass

func release_all() -> void:
	# 不主动清理全局资源，避免正在显示的场景失去引用。
	pass
