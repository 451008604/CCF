class_name ExampleSubScene
extends ComponentBase

const MAIN_SCENE_PATH := "res://scenes/main_scene.tscn"
const EXAMPLE_SCENE_PATH := "res://scenes/example_scene.tscn"
const PANEL_SCENE_PATH := "res://scenes/example_panel.tscn"
const ITEM_SCENE_PATH := "res://scenes/example_item.tscn"
const DEMO_JSON_PATH := "res://assets/example/demo_config.json"
const DEMO_TEXT_PATH := "res://assets/example/demo_note.txt"
const SCENES_DIR_PATH := "res://scenes"

const BTN_BACK_PATH := NodePath("RootVBox/TopBar/Margin/HBox/btn_back")
const LBL_TITLE_PATH := NodePath("RootVBox/TopBar/Margin/HBox/lbl_title")
const BTN_HOME_PATH := NodePath("RootVBox/TopBar/Margin/HBox/btn_home")

const GRID_PREFIX := "RootVBox/Body/LeftPanel/Margin/Scroll/Grid/"
const LBL_OUTPUT_PATH := NodePath("RootVBox/Body/RightVBox/OutputPanel/Margin/Scroll/lbl_output")
const PREVIEW_SLOT_PATH := NodePath("RootVBox/Body/RightVBox/PreviewPanel/Margin/VBox/preview_slot")

var _load_req_id: int = 0
var _prefab_counter: int = 0
var _timer_id: int = -1
var _timer_remain: int = 0
var _remote_countdown_timer_id: int = -1


func _on_ready_after() -> void:
	bind_button_click(BTN_BACK_PATH, _on_back)
	bind_button_click(BTN_HOME_PATH, _on_home)

	bind_button_click(NodePath(GRID_PREFIX + "btn_load_json"), _on_load_json)
	bind_button_click(NodePath(GRID_PREFIX + "btn_load_text"), _on_load_text)
	bind_button_click(NodePath(GRID_PREFIX + "btn_load_dir"), _on_load_dir)
	bind_button_click(NodePath(GRID_PREFIX + "btn_load_prefab"), _on_load_prefab)
	bind_button_click(NodePath(GRID_PREFIX + "btn_remote_5s"), on_remote_load_5s)
	bind_button_click(NodePath(GRID_PREFIX + "btn_remote_5s_destroy"), on_remote_load_5s_then_destroy)
	bind_button_click(NodePath(GRID_PREFIX + "btn_release_res"), _on_release_res)
	bind_button_click(NodePath(GRID_PREFIX + "btn_bundle_progress"), _on_check_bundle)

	bind_button_click(NodePath(GRID_PREFIX + "btn_storage_add"), _on_storage_add)
	bind_button_click(NodePath(GRID_PREFIX + "btn_storage_clear"), _on_storage_clear)
	bind_button_click(NodePath(GRID_PREFIX + "btn_timer_toggle"), _on_toggle_timer)
	bind_button_click(NodePath(GRID_PREFIX + "btn_crypt_test"), _on_crypt_test)

	bind_button_click(NodePath(GRID_PREFIX + "btn_music_vol"), _on_cycle_music_volume)
	bind_button_click(NodePath(GRID_PREFIX + "btn_effect_vol"), _on_cycle_effect_volume)
	bind_button_click(NodePath(GRID_PREFIX + "btn_lang"), _on_toggle_lang)
	bind_button_click(NodePath(GRID_PREFIX + "btn_open_panel"), _on_open_panel)

	listen(FrameEvents.LANGUAGE_CHANGED, _refresh_lang_title)
	_refresh_lang_title()

	var saved_count: int = int(App.storage.get_number("example_counter", 0.0))
	var music_pct: int = roundi(App.audio.get_music_volume() * 100.0)
	var effect_pct: int = roundi(App.audio.get_effect_volume() * 100.0)
	_set_output(
		"欢迎来到异步资源与框架能力实验室！\n"
		+ "点击左侧按钮体验各项 Core Service 能力。\n\n"
		+ "当前持久化计数: %d\n" % saved_count
		+ "音乐音量: %d%% | 音效音量: %d%%\n" % [music_pct, effect_pct]
		+ "当前语言: %s" % App.language.current_language
	)


func _exit_tree() -> void:
	_stop_timer()
	_clear_remote_countdown()
	super._exit_tree()


func _on_back() -> void:
	await App.ui.switch_scene(EXAMPLE_SCENE_PATH)


func _on_home() -> void:
	await App.ui.switch_scene(MAIN_SCENE_PATH)


func _on_open_panel() -> void:
	await App.ui.open_panel(PANEL_SCENE_PATH)


func _on_load_json() -> void:
	_clear_remote_countdown()
	_load_req_id += 1
	var req_id: int = _load_req_id
	_set_output("正在异步加载 JSON (App.resource.load_json_async)...")
	var data: Variant = await App.resource.load_json_async(DEMO_JSON_PATH)
	if not is_instance_valid(self) or req_id != _load_req_id:
		return
	if data == null:
		_set_output("[ResourceService.load_json_async 失败]\n路径: %s" % DEMO_JSON_PATH)
		return
	App.log.info("load_json_async 加载成功", data)
	_set_output(
		"[ResourceService.load_json_async 成功]\n"
		+ "路径: %s\n" % DEMO_JSON_PATH
		+ JSON.stringify(data, "  ")
	)


func _on_load_text() -> void:
	_clear_remote_countdown()
	_load_req_id += 1
	var req_id: int = _load_req_id
	_set_output("正在异步加载文本 (App.resource.load_text_async)...")
	var content: String = await App.resource.load_text_async(DEMO_TEXT_PATH)
	if not is_instance_valid(self) or req_id != _load_req_id:
		return
	if content.is_empty():
		_set_output("[ResourceService.load_text_async 失败]\n路径: %s" % DEMO_TEXT_PATH)
		return
	App.log.info("load_text_async 加载成功", content)
	_set_output(
		"[ResourceService.load_text_async 成功]\n"
		+ "路径: %s\n\n" % DEMO_TEXT_PATH
		+ content
	)


func _on_load_dir() -> void:
	_clear_remote_countdown()
	_load_req_id += 1
	var req_id: int = _load_req_id
	_set_output("正在批量加载目录 (App.resource.load_dir_async)...")
	var resources: Array[Resource] = await App.resource.load_dir_async(SCENES_DIR_PATH)
	if not is_instance_valid(self) or req_id != _load_req_id:
		return
	var lines: PackedStringArray = PackedStringArray()
	for i: int in range(resources.size()):
		var res: Resource = resources[i]
		var res_path: String = res.resource_path if res != null else "(null)"
		lines.append("%d. %s" % [i + 1, res_path])
	_set_output(
		"[ResourceService.load_dir_async 成功] 共加载 %d 个资源:\n" % resources.size()
		+ "\n".join(lines)
	)


func _on_load_prefab() -> void:
	_clear_remote_countdown()
	_load_req_id += 1
	var req_id: int = _load_req_id
	_set_output("正在异步加载并实例化预制体 (App.resource.instantiate_scene_async)...")
	var node: Node = await App.resource.instantiate_scene_async(ITEM_SCENE_PATH)
	if node == null:
		if is_instance_valid(self) and req_id == _load_req_id:
			_set_output("[ResourceService.instantiate_scene_async 失败]\n无法加载 %s" % ITEM_SCENE_PATH)
		return
	if not is_instance_valid(self) or req_id != _load_req_id:
		node.queue_free()
		return
	var slot: Control = child(PREVIEW_SLOT_PATH) as Control
	if not is_instance_valid(slot):
		node.queue_free()
		return
	_clear_slot(slot)
	_prefab_counter += 1
	var count: int = _prefab_counter
	var item: ExampleItem = node as ExampleItem
	if item != null:
		item.set_data(
			"异步预制体 #%d" % count,
			"由 ResourceService.instantiate_scene_async 异步加载于 %d" % TimeUtil.now_seconds()
		)
	slot.add_child(node)
	_set_output(
		"[ResourceService.instantiate_scene_async 成功]\n"
		+ "已实例化第 %d 次并挂载到下方 preview_slot" % count
	)


func on_remote_load_5s() -> void:
	_clear_remote_countdown()
	_load_req_id += 1
	var req_id: int = _load_req_id
	var slot: Control = child(PREVIEW_SLOT_PATH) as Control
	if is_instance_valid(slot):
		_clear_slot(slot)

	var total_sec: int = 5
	var remain_holder: Array[int] = [total_sec]
	_render_remote_5s_progress(req_id, total_sec, total_sec)
	App.log.info("[Remote5s] 开始模拟远程加载请求 #%d（预计 5 秒后返回）" % req_id)

	_remote_countdown_timer_id = App.timer.add_timer(1.0, total_sec - 1, func() -> void:
		remain_holder[0] -= 1
		if remain_holder[0] <= 0 or not is_instance_valid(self) or req_id != _load_req_id:
			_clear_remote_countdown()
			return
		_render_remote_5s_progress(req_id, total_sec, remain_holder[0])
	)

	var owner_id: int = get_instance_id()
	var slot_id: int = slot.get_instance_id() if is_instance_valid(slot) else 0
	ExampleSubScene._run_remote_load_5s_async(owner_id, slot_id, req_id, float(total_sec))


func _render_remote_5s_progress(req_id: int, total_sec: int, remain: int) -> void:
	_set_output(
		"[模拟远程异步加载 #%d] 预计耗时 %d 秒，剩余 %d 秒...\n" % [req_id, total_sec, remain]
		+ "• 保持当前页面：5 秒后自动挂载到下方 preview_slot\n"
		+ "• 5 秒内再次点击：测试并发竞态（旧请求将被丢弃）\n"
		+ "• 5 秒内切换场景：测试销毁节点后的过期挂载拦截（看控制台）"
	)


static func _run_remote_load_5s_async(owner_id: int, slot_id: int, req_id: int, delay_sec: float) -> void:
	var tree: SceneTree = App.get_tree()
	if tree == null:
		return
	await tree.create_timer(delay_sec).timeout
	var node: Node = await App.resource.instantiate_scene_async(ITEM_SCENE_PATH)
	var owner_obj: Object = instance_from_id(owner_id)
	var owner: ExampleSubScene = owner_obj as ExampleSubScene if is_instance_valid(owner_obj) else null
	var slot_obj: Object = instance_from_id(slot_id) if slot_id != 0 else null
	var slot: Control = slot_obj as Control if is_instance_valid(slot_obj) else null

	if node == null:
		if owner != null and req_id == owner._load_req_id:
			owner._clear_remote_countdown()
			owner._set_output("[模拟远程异步加载 #%d 失败]\n无法实例化场景" % req_id)
		return

	# 关键保护 1：宿主场景/挂载槽已销毁，必须释放新实例并中止挂载
	if owner == null or slot == null:
		node.queue_free()
		App.log.warn("[Remote5s] 请求 #%d 在 5 秒后返回，但目标节点已销毁，已拦截过期挂载" % req_id)
		return

	# 关键保护 2：已有更新的加载请求，丢弃过期结果，防止慢请求覆盖快请求
	if req_id != owner._load_req_id:
		node.queue_free()
		App.log.warn("[Remote5s] 请求 #%d 在 5 秒后返回，已被新请求 #%d 覆盖，已丢弃" % [req_id, owner._load_req_id])
		return

	owner._clear_remote_countdown()
	owner._clear_slot(slot)
	var item: ExampleItem = node as ExampleItem
	if item != null:
		item.set_data(
			"5s 远程资源 #%d" % req_id,
			"模拟远程加载 5 秒后挂载成功 (%d)" % TimeUtil.now_seconds()
		)
	slot.add_child(node)
	App.log.info("[Remote5s] 请求 #%d 5 秒后成功挂载到 preview_slot" % req_id)
	App.ui.show_tips("远程资源 #%d 挂载成功" % req_id)
	owner._set_output(
		"[模拟远程异步加载 #%d 成功]\n" % req_id
		+ "历经 5 秒异步加载，节点校验 is_instance_valid 与版本号通过，已挂载到下方 preview_slot。"
	)


func on_remote_load_5s_then_destroy() -> void:
	_clear_remote_countdown()
	_load_req_id += 1
	var req_id: int = _load_req_id
	var slot: Control = child(PREVIEW_SLOT_PATH) as Control
	if not is_instance_valid(slot):
		return
	_clear_slot(slot)

	var temp_host := Control.new()
	temp_host.name = "TempRemoteHost_%d" % req_id
	slot.add_child(temp_host)
	var owner_id: int = get_instance_id()
	var host_id: int = temp_host.get_instance_id()

	var elapsed_holder: Array[int] = [0]
	_render_remote_destroy_state(req_id, 0, true)
	App.log.info("[Remote5sDestroy] 请求 #%d 创建临时宿主节点并开始 5 秒远程加载" % req_id)

	_remote_countdown_timer_id = App.timer.add_timer(1.0, 4, func() -> void:
		elapsed_holder[0] += 1
		var elapsed: int = elapsed_holder[0]
		var host_obj: Object = instance_from_id(host_id)
		var host_node: Control = host_obj as Control if is_instance_valid(host_obj) else null
		if elapsed == 2 and host_node != null:
			host_node.queue_free()
			App.log.warn("[Remote5sDestroy] 请求 #%d 第 2 秒主动销毁临时宿主节点" % req_id)
		if not is_instance_valid(self) or req_id != _load_req_id:
			_clear_remote_countdown()
			return
		var alive: bool = host_node != null and not host_node.is_queued_for_deletion()
		_render_remote_destroy_state(req_id, elapsed, alive)
	)

	ExampleSubScene._run_remote_load_5s_then_destroy_async(owner_id, host_id, req_id)


func _render_remote_destroy_state(req_id: int, elapsed: int, alive: bool) -> void:
	var status_line: String = (
		"临时宿主节点存活中（第 2 秒将主动 queue_free）"
		if alive
		else "临时宿主节点已于第 2 秒销毁（is_instance_valid = false），等待第 5 秒回调..."
	)
	_set_output(
		"[5s 远程加载 + 2s 毁节点演练 #%d] 已耗时 %d/5 秒\n" % [req_id, elapsed]
		+ status_line
	)


static func _run_remote_load_5s_then_destroy_async(owner_id: int, host_id: int, req_id: int) -> void:
	var tree: SceneTree = App.get_tree()
	if tree == null:
		return
	await tree.create_timer(5.0).timeout
	var node: Node = await App.resource.instantiate_scene_async(ITEM_SCENE_PATH)
	var owner_obj: Object = instance_from_id(owner_id)
	var owner: ExampleSubScene = owner_obj as ExampleSubScene if is_instance_valid(owner_obj) else null
	var host_obj: Object = instance_from_id(host_id)
	var temp_host: Control = host_obj as Control if is_instance_valid(host_obj) else null

	if node == null:
		if owner != null and req_id == owner._load_req_id:
			owner._clear_remote_countdown()
			owner._set_output("[演练失败 #%d]\n无法实例化场景" % req_id)
		return

	# 检查临时宿主节点是否已销毁
	if temp_host == null or temp_host.is_queued_for_deletion():
		node.queue_free()
		App.log.warn("[Remote5sDestroy] 请求 #%d 第 5 秒返回，检测到临时宿主节点已销毁，已释放实例并阻止挂载" % req_id)
		if owner != null and req_id == owner._load_req_id:
			owner._clear_remote_countdown()
			owner._set_output(
				"[过期挂载拦截成功 #%d]\n" % req_id
				+ "• 第 0 秒：创建临时宿主节点并启动 5 秒远程异步加载\n"
				+ "• 第 2 秒：临时宿主节点被销毁 (is_instance_valid = false)\n"
				+ "• 第 5 秒：异步资源返回，校验失败 -> 已释放新实例并阻止挂载，无异常报错！"
			)
			App.ui.show_tips("第 5 秒回调已安全拦截过期挂载")
		return

	temp_host.add_child(node)


func _clear_remote_countdown() -> void:
	if _remote_countdown_timer_id >= 0:
		App.timer.remove_timer(_remote_countdown_timer_id)
		_remote_countdown_timer_id = -1


func _clear_slot(slot: Node) -> void:
	if not is_instance_valid(slot):
		return
	for slot_child: Node in slot.get_children():
		slot.remove_child(slot_child)
		slot_child.queue_free()


func _on_release_res() -> void:
	# JSON 是直接读取的文本。用列表和预览实际加载过的场景演示释放。
	var released := App.resource.release_resource(ITEM_SCENE_PATH)
	var message := "已释放卡片场景的框架缓存" if released else "卡片场景没有缓存"
	App.ui.show_tips(message)
	_set_output(message + "\n" + ITEM_SCENE_PATH
		+ "\n已显示的卡片会保留。点击「异步实例化预制体」可重新加载。")


func _on_check_bundle() -> void:
	_clear_remote_countdown()
	_load_req_id += 1
	var req_id: int = _load_req_id
	var progress_logs: PackedStringArray = PackedStringArray()
	_set_output("正在预加载场景目录 (App.bundle.preload_directory_async)...")
	var loaded: Array[Resource] = await App.bundle.preload_directory_async(
		SCENES_DIR_PATH,
		func(progress: float) -> void:
			progress_logs.append("%d%%" % roundi(progress * 100.0))
	)
	if not is_instance_valid(self) or req_id != _load_req_id:
		return
	var progress_text: String = " -> ".join(progress_logs) if not progress_logs.is_empty() else "直接命中缓存"
	_set_output(
		"[BundleService.preload_directory_async 成功]\n"
		+ "目录路径: %s\n" % SCENES_DIR_PATH
		+ "目录资源总数: %d\n" % loaded.size()
		+ "本次进度回调: %s" % progress_text
	)


func _on_storage_add() -> void:
	var next_count: int = int(App.storage.get_number("example_counter", 0.0)) + 1
	var profile: Dictionary = {
		"count": next_count,
		"updatedAt": TimeUtil.now_seconds(),
	}
	App.storage.set_data("example_counter", next_count)
	App.storage.set_data("example_profile", profile)

	var read_count: int = int(App.storage.get_number("example_counter", 0.0))
	var read_profile: Dictionary = App.storage.get_json("example_profile", {})
	_set_output(
		"[StorageService 持久化存储]\n"
		+ "example_counter = %d\n" % read_count
		+ "example_profile = %s\n" % JSON.stringify(read_profile)
		+ "重启应用后数值仍会保留。"
	)


func _on_storage_clear() -> void:
	App.storage.remove_data("example_counter")
	App.storage.remove_data("example_profile")
	App.ui.show_tips("已清除示例本地存储")
	_set_output(
		"[StorageService.remove_data 已执行]\n"
		+ "当前 example_counter = %d" % int(App.storage.get_number("example_counter", 0.0))
	)


func _on_toggle_timer() -> void:
	if _timer_id >= 0:
		_stop_timer()
		_set_output("[TimerService] 已手动取消定时任务 (remove_timer)")
		return
	_timer_remain = 10
	_set_output("[TimerService] 倒计时已启动：剩余 %d 秒（再次点击可取消）" % _timer_remain)
	_timer_id = App.timer.add_timer(1.0, 10, _on_timer_tick)


func _on_timer_tick() -> void:
	if not is_instance_valid(self):
		_stop_timer()
		return
	_timer_remain -= 1
	if _timer_remain <= 0:
		_timer_id = -1
		_set_output("[TimerService] 倒计时结束，任务已自动移除！")
		App.ui.show_tips("定时任务完成")
	else:
		_set_output("[TimerService] 倒计时运行中：剩余 %d 秒" % _timer_remain)


func _stop_timer() -> void:
	if _timer_id >= 0:
		App.timer.remove_timer(_timer_id)
		_timer_id = -1


func _on_crypt_test() -> void:
	var plain: String = "Hello CCF @%d" % TimeUtil.now_seconds()
	var secret_key: String = "demo-secret"
	var encoded: String = CryptoService.encode_text(plain)
	var decoded: String = CryptoService.decode_text(encoded)
	var md5_val: String = CryptoService.md5(plain)
	var sign_val: String = CryptoService.md5_sign(plain, secret_key)
	_set_output(
		"[CryptoService 加解密与签名测试]\n"
		+ "原文: %s\n" % plain
		+ "Base64 编码: %s\n" % encoded
		+ "解码还原: %s\n" % decoded
		+ "MD5: %s\n" % md5_val
		+ "MD5 Sign: %s" % sign_val
	)


func _on_cycle_music_volume() -> void:
	var cur: float = App.audio.get_music_volume()
	var next_vol: float = 0.0 if cur >= 0.99 else (0.5 if cur < 0.49 else 1.0)
	App.audio.set_music_volume(next_vol)
	_set_output(
		"[AudioService] 音乐音量已切换为 %d%%\n" % roundi(next_vol * 100.0)
		+ "该设置已通过 StorageService 自动持久化，并实时同步播放器音量。"
	)


func _on_cycle_effect_volume() -> void:
	var cur: float = App.audio.get_effect_volume()
	var next_vol: float = 0.0 if cur >= 0.99 else (0.5 if cur < 0.49 else 1.0)
	App.audio.set_effect_volume(next_vol)
	_set_output(
		"[AudioService] 音效音量已切换为 %d%%\n" % roundi(next_vol * 100.0)
		+ "该设置已通过 StorageService 自动持久化，并实时同步播放器音量。"
	)


func _on_toggle_lang() -> void:
	var next_lang: String = "zh" if App.language.current_language == "en" else "en"
	App.language.change_language(next_lang)
	if not is_instance_valid(self):
		return
	var lang_name: String = App.language.text("example_lang_name", {}, next_lang)
	var sub_title: String = App.language.text("example_sub_title", {}, "异步资源与框架能力实验室")
	_set_output(
		"[LanguageService] 语言已切换为: %s\n" % lang_name
		+ "标题词条: %s" % sub_title
	)


func _refresh_lang_title(_lang: String = "") -> void:
	if not is_instance_valid(self):
		return
	var title: String = App.language.text("example_sub_title", {}, "异步资源与框架能力实验室")
	var title_label: Label = child(LBL_TITLE_PATH) as Label
	if title_label != null:
		title_label.text = title


func _set_output(text: String) -> void:
	if not is_instance_valid(self):
		return
	var output_label: Label = child(LBL_OUTPUT_PATH) as Label
	if output_label != null:
		output_label.text = text
