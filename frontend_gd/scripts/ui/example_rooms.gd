extends CenterContainer

@onready var client: RoomClient = $Client
@onready var number: LineEdit = $Card/Bar/Number
@onready var list: ItemList = $Card/List


func _ready() -> void:
	$Card/Bar/Join.pressed.connect(func(): client.join_room(number.text))
	$Card/Choices/Zero.pressed.connect(func(): client.choose(0))
	$Card/Choices/One.pressed.connect(func(): client.choose(1))
	$Card/Bar/Leave.pressed.connect(client.leave_room)
	$Card/Bar/Refresh.pressed.connect(client.refresh)
	$Card/Back.pressed.connect(func(): App.ui.switch_scene("res://scenes/example_scene.tscn"))
	list.item_selected.connect(func(i: int): number.text = str(list.get_item_metadata(i)))
	client.status_changed.connect(_status)
	client.rooms_received.connect(_rooms)
	client.room_changed.connect(_room)
	client.refresh()


func _status(message: String) -> void:
	$Card/Status.text = message
	var ready := client.online() and not client.busy()
	$Card/Bar/Join.disabled = not ready or not client.room.is_empty()
	$Card/Bar/Leave.disabled = not ready or client.room.is_empty()
	$Card/Bar/Refresh.disabled = client.busy() or not client.room.is_empty()
	number.editable = ready and client.room.is_empty()
	_choices()


func _choices() -> void:
	var active: bool = client.room.get("roomStatus") == RoomClient.Status.PLAYING
	$Card/Choices.visible = active
	var allowed: bool = active and client.room.currentUserId == client.player_id and not client.busy()
	$Card/Choices/Zero.disabled = not allowed
	$Card/Choices/One.disabled = not allowed


func _rooms(rooms: Array) -> void:
	list.clear()
	for room: Dictionary in rooms:
		var index := list.add_item("房间 %s    %d / %d" % [room.roomId, room.users.size(), room.peopleNum])
		list.set_item_metadata(index, room.roomId)
	if rooms.is_empty():
		list.add_item("暂无等待中的房间" if client.online() else "离线，未加载房间列表")
		list.set_item_disabled(0, true)


func _room(room: Dictionary) -> void:
	_choices()
	if room.is_empty():
		$Card/Current.text = "输入相同房号加入同一房间，留空自动建房。"
		return
	var state := "等待玩家"
	match room.roomStatus:
		RoomClient.Status.PLAYING:
			var turn := "轮到你选择" if room.currentUserId == client.player_id else "等待对方选择"
			state = "第 %d 轮 · %s" % [room.round + 1, turn]
		RoomClient.Status.ENDED, RoomClient.Status.DISMISSED:
			state = "已结算 · 退出后可重新建房"
	$Card/Current.text = "房间 %s   ·   %d / %d   ·   %s" % [room.roomId, room.users.size(), room.peopleNum, state]
	list.clear()
	for player: Dictionary in room.users.values():
		var me := "（我）" if player.userId == client.player_id else ""
		list.add_item("座位 %d    %s%s    本局 %+d 分" % [player.pos + 1, player.userName, me, player.changeScore])
		list.set_item_disabled(list.item_count - 1, true)
