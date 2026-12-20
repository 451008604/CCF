class_name HallManager
extends Node

var room_list: VBoxContainer
var status_label: Label
var rooms: Array[Dictionary] = [
	{"room_id": "1001", "name": "新手房", "people": 1, "max_people": 4, "status": "等待中"},
	{"room_id": "1002", "name": "欢乐对战", "people": 2, "max_people": 4, "status": "等待中"},
	{"room_id": "2001", "name": "高手房", "people": 3, "max_people": 8, "status": "等待中"},
]

func setup(list_container: VBoxContainer, status: Label) -> void:
	room_list = list_container
	status_label = status
	refresh_rooms()

func refresh_rooms(filter := "") -> void:
	if room_list == null:
		return
	for child_node in room_list.get_children():
		child_node.queue_free()
	var normalized_filter := filter.strip_edges().to_lower()
	var visible_count := 0
	for room in rooms:
		var room_id := str(room.get("room_id", ""))
		var room_name := str(room.get("name", ""))
		if not normalized_filter.is_empty() and room_id.to_lower().find(normalized_filter) == -1 and room_name.to_lower().find(normalized_filter) == -1:
			continue
		var table := HallTable.new()
		table.setup(room, join_room)
		room_list.add_child(table)
		visible_count += 1
	if visible_count == 0:
		var empty_label := Label.new()
		empty_label.text = App.language.text("no_rooms", "没有找到房间")
		empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty_label.add_theme_color_override("font_color", Color(0.65, 0.69, 0.78))
		room_list.add_child(empty_label)
	_set_status(App.language.text("room_count", "共 {count} 个房间").replace("{count}", str(visible_count)))

func create_room(room_name: String, max_people: int) -> void:
	var next_id := str(3000 + rooms.size() + 1)
	rooms.append({
		"room_id": next_id,
		"name": room_name,
		"people": 1,
		"max_people": max_people,
		"status": "等待中",
	})
	refresh_rooms()
	App.ui.show_tips(App.language.text("room_created_local", "房间已创建，本地演示未连接服务器"))

func search_room(room_id: String) -> void:
	if room_id.is_empty():
		refresh_rooms()
		return
	refresh_rooms(room_id)
	var found := false
	for room in rooms:
		if str(room.get("room_id", "")) == room_id:
			found = true
			break
	if not found:
		App.ui.show_tips(App.language.text("room_not_found", "没有找到这个房间"))

func join_room(room: Dictionary) -> void:
	# 当前只更新本地模型，真正的加入请求留待网络模块迁移。
	App.data.update_room({
		"room_id": str(room.get("room_id", "")),
		"room_status": "game_wait",
		"people_num": int(room.get("people", 0)),
	})
	App.ui.show_tips(App.language.text("join_local", "已选择房间，本地演示未连接服务器"))
	_set_status(App.language.text("selected_room", "已选择房间 {room_id}").replace("{room_id}", str(room.get("room_id", ""))))

func _set_status(message: String) -> void:
	if status_label:
		status_label.text = message
