extends Node

# 等待实际 UI 状态，避免在慢机器上依赖固定帧数。
func until(condition: Callable, description: String, timeout := 3000) -> void:
	var end := Time.get_ticks_msec() + timeout
	while not condition.call():
		if Time.get_ticks_msec() > end:
			push_error("检查超时 " + description)
			get_tree().quit(1)
			return
		await get_tree().process_frame


func node(key: String) -> Node:
	return $Main.find_child(key, true, false)


func press(key: String) -> void:
	await until(func(): return node(key) is Button, key)
	(node(key) as Button).pressed.emit()
	await get_tree().process_frame


func _ready() -> void:
	App.language.change_language("zh")
	await press("btn_start")
	await until(func(): return node("list") != null and node("list").get_child_count() == 3, "示例列表")
	await press("btn_create")
	await press("btn_confirm")
	await until(func(): return node("list").get_child_count() == 4 and App.ui.panel_layer.get_child_count() == 0, "弹窗新增")
	await press("btn_mvvm_scene")
	await press("btn_add_gold")
	await press("btn_damage")
	await press("btn_damage")
	await press("btn_vip")
	await press("btn_lang")
	await until(func(): return "Gold: 600" in node("lbl_hero_card").text and node("vip_badge").visible and node("low_hp_warn").visible, "语言、数据联动和徽章")
	await press("btn_back")
	await press("btn_sub_scene")
	await press("btn_load_json")
	await until(func(): return "load_json_async 成功" in node("lbl_output").text, "JSON")
	await press("btn_load_text")
	await until(func(): return "load_text_async 成功" in node("lbl_output").text, "文本")
	await press("btn_release_res")
	await until(func(): return "已释放卡片" in node("lbl_output").text, "首次释放")
	await press("btn_release_res")
	await until(func(): return "没有缓存" in node("lbl_output").text, "重复释放")
	await press("btn_load_prefab")
	await until(func(): return node("preview_slot").get_child_count() == 1, "重新加载")
	await press("btn_release_res")
	await until(func(): return "已释放卡片" in node("lbl_output").text and node("preview_slot").get_child_count() == 1, "保留实例")
	await press("btn_remote_5s_destroy")
	await until(func(): return "过期挂载拦截成功" in node("lbl_output").text, "延迟加载", 8000)
	await press("btn_remote_5s")
	await press("btn_home")
	await get_tree().create_timer(5.3).timeout
	await until(func(): return node("btn_start") != null and node("preview_slot") == null, "退出后不挂载")
	await press("btn_start")
	await check_rooms()
	print("CCF_SMOKE_OK")
	get_tree().quit()


func check_rooms() -> void:
	var address := OS.get_environment("CCF_TEST_WS")
	# 场景进入树时先指定临时服，避免触发默认地址的连接。
	get_tree().node_added.connect(func(added: Node):
		if added is RoomClient:
			added.address = address
	)
	await press("btn_rooms")
	await until(func(): return node("Client") != null and node("Client").online() and not node("Client").busy(), "房间列表")
	var first: RoomClient = node("Client")
	await press("Join")
	await until(func(): return first.room.get("roomStatus") == 0 and not first.busy(), "创建房间")
	var second := RoomClient.new()
	add_child(second)
	var rooms: Array = []
	second.rooms_received.connect(func(items: Array): rooms.assign(items))
	second.refresh()
	await until(func(): return rooms.size() == 1 and rooms[0].roomId == "1001", "第二个客户端获取房间")
	second.join_room("1001")
	await until(func(): return first.room.get("roomStatus") == 1 and second.room.get("roomStatus") == 1 and not second.busy(), "双端开局通知")
	second.leave_room()
	await until(func(): return first.room.get("roomStatus") == 0 and second.room.is_empty() and not second.busy(), "离开后等待")
	second.join_room("1001")
	await until(func(): return first.room.get("roomStatus") == 1, "再次开局")
	second.queue_free()
	await until(func(): return first.room.get("roomStatus") == 0, "断线后等待")
	await press("Leave")
	await until(func(): return first.room.is_empty() and not first.busy(), "退出空房")
	# 强制关闭连接，验证断网不会把旧列表当作在线数据，并可手动重连。
	first._peer.close()
	await until(func(): return "未连接" in node("Status").text and node("Join").disabled, "断网提示")
	await press("Refresh")
	await until(func(): return first.online() and not first.busy() and not node("Join").disabled, "重新连接")
	await press("Back")
	await until(func(): return node("btn_rooms") != null, "返回示例页")
	print("CCF_ROOMS_OK")
