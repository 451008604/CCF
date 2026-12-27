class_name ResourceService
extends Node

var _cached_resources: Dictionary = {}

func load_resource(path: String) -> Resource:
	if not ResourceLoader.exists(path):
		if App.log:
			App.log.error("资源不存在", path)
		return null
	var resource: Resource = ResourceLoader.load(path)
	if resource != null:
		_cached_resources[path] = resource
	return resource

func load_scene(path: String) -> PackedScene:
	var resource: Resource = load_resource(path)
	return resource as PackedScene

# 只解除框架持有的引用，已挂载的实例和引擎自身的缓存不受影响。
func release_resource(path: String) -> bool:
	return _cached_resources.erase(path)

func release_all() -> void:
	_cached_resources.clear()

func load_resource_async(path: String, on_progress: Callable = Callable()) -> Resource:
	if not ResourceLoader.exists(path):
		if App.log:
			App.log.error("资源不存在", path)
		return null
	var err: Error = ResourceLoader.load_threaded_request(path)
	if err != OK:
		if App.log:
			App.log.error("发起异步加载失败", {"path": path, "error": err})
		return null
	while true:
		var progress_arr: Array = []
		var status: ResourceLoader.ThreadLoadStatus = ResourceLoader.load_threaded_get_status(path, progress_arr)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if on_progress.is_valid():
				var progress_val: float = float(progress_arr[0]) if not progress_arr.is_empty() else 0.0
				on_progress.call(progress_val)
			if not is_inside_tree() or get_tree() == null:
				return null
			await get_tree().process_frame
		elif status == ResourceLoader.THREAD_LOAD_LOADED:
			if on_progress.is_valid():
				on_progress.call(1.0)
			var loaded: Resource = ResourceLoader.load_threaded_get(path)
			if loaded != null:
				_cached_resources[path] = loaded
			return loaded
		else:
			if App.log:
				App.log.error("异步加载资源失败", {"path": path, "status": status})
			return null
	return null

func load_scene_async(path: String, on_progress: Callable = Callable()) -> PackedScene:
	var resource: Resource = await load_resource_async(path, on_progress)
	return resource as PackedScene

func instantiate_scene_async(path: String, on_progress: Callable = Callable()) -> Node:
	var packed_scene: PackedScene = await load_scene_async(path, on_progress)
	if packed_scene == null:
		return null
	return packed_scene.instantiate()

func load_text_async(path: String) -> String:
	if is_inside_tree() and get_tree() != null:
		await get_tree().process_frame
	if not FileAccess.file_exists(path):
		if App.log:
			App.log.error("文本文件不存在", path)
		return ""
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		if App.log:
			App.log.error("文本文件打开失败", path)
		return ""
	return file.get_as_text()

func load_json_async(path: String) -> Variant:
	var content: String = await load_text_async(path)
	if content.is_empty():
		return null
	var parsed: Variant = JSON.parse_string(content)
	if parsed == null and App.log:
		App.log.error("JSON 解析失败", path)
	return parsed

func load_dir_async(dir_path: String) -> Array[Resource]:
	var resources: Array[Resource] = []
	var directory: DirAccess = DirAccess.open(dir_path)
	if directory == null:
		if App.log:
			App.log.error("目录打开失败", dir_path)
		return resources
	for file_name: String in directory.get_files():
		if file_name.ends_with(".import") or file_name.ends_with(".uid"):
			continue
		var path: String = dir_path.path_join(file_name)
		if ResourceLoader.exists(path):
			var resource: Resource = await load_resource_async(path)
			if resource != null:
				resources.append(resource)
	return resources

func load_remote_bytes_async(url: String) -> PackedByteArray:
	if url.is_empty() or not is_inside_tree():
		return PackedByteArray()
	var http: HTTPRequest = HTTPRequest.new()
	add_child(http)
	var err: Error = http.request(url)
	if err != OK:
		if App.log:
			App.log.error("远程请求发起失败", {"url": url, "error": err})
		http.queue_free()
		return PackedByteArray()
	var response: Array = await http.request_completed
	if is_instance_valid(http):
		http.queue_free()
	if response.size() < 4:
		return PackedByteArray()
	var result_code: int = int(response[0])
	var status_code: int = int(response[1])
	var body: PackedByteArray = response[3] as PackedByteArray
	if result_code != HTTPRequest.RESULT_SUCCESS or status_code < 200 or status_code >= 300:
		if App.log:
			App.log.error("远程资源下载失败", {"url": url, "result": result_code, "status": status_code})
		return PackedByteArray()
	return body
