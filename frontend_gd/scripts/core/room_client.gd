class_name RoomClient
extends Node

const NetsSocket = preload("res://scripts/core/nets_socket.gd")
const Schema = preload("res://scripts/core/protocol_schema.gd")
const Wire = Schema.ENUMS["ccf.Wire"]
const Status = Schema.ENUMS["ccf.Status"]

signal rooms_received(rooms: Array)
signal room_changed(room: Dictionary)
signal status_changed(message: String)
signal account_received(method: String, data: Dictionary)

var address := ConfigService.SERVER_WS_ADDRESS
var room: Dictionary = {}
var player_id := "guest-%d-%d" % [OS.get_process_id(), randi()]
var heartbeat_count: int:
	get: return _socket.heartbeat_count

var _socket := NetsSocket.new(Schema.SCHEMA, Schema.TYPES)
var _pending := ""
var _serial := 0
var _deadline := 0


func _init() -> void:
	_socket.enable_heartbeat(Wire.PING, Wire.PONG)
	_socket.connected.connect(_connected)
	_socket.received.connect(_receive)


func _enter_tree() -> void:
	_socket.disconnected.connect(_offline)


func _connected() -> void:
	_pending = ""
	refresh()


func busy() -> bool:
	return not _pending.is_empty()


func online() -> bool:
	return _socket.online()


func refresh() -> void:
	if busy():
		return
	if online():
		_send("roomList", {})
		return
	_pending = "connect"
	_deadline = Time.get_ticks_msec() + 5000
	status_changed.emit("正在连接房间服务…")
	_socket.open(address)


func join_room(room_id: String) -> void:
	var guest := {"userId": player_id, "userName": "访客"}
	_send("joinRoom", {"roomId": room_id.strip_edges(), "peopleNum": 2, "userInfo": guest})


func leave_room() -> void:
	if not room.is_empty():
		_send("exitRoom", {})


func choose(idx: int) -> void:
	_send("userSelect", {"idx": idx})


func code_to_session(code: String) -> void:
	_send("code2Session", {"jsCode": code})


func login(user_id: String) -> void:
	_send("login", {"userId": user_id})


func _send(method: String, body: Dictionary) -> void:
	if not online() or busy():
		return
	# 同时只等待一个业务应答，推送和心跳独立处理。
	_serial = (_serial + 1) & 0xffffffff
	_pending = method
	_deadline = Time.get_ticks_msec() + 5000
	status_changed.emit("等待服务器回应…")
	var request := {"serial": _serial}
	request[method] = body
	_socket.send(Wire.REQUEST, request)


func _process(_delta: float) -> void:
	_socket.poll()
	if busy() and Time.get_ticks_msec() >= _deadline:
		disconnect_server()


func disconnect_server() -> void:
	_socket.close()


# 网络按座位传列表，界面仍按玩家 ID 查询。
func _room_data(info: Dictionary) -> Dictionary:
	var users := {}
	for player: Dictionary in info.users:
		if not player.has("profile"):
			return {}
		var profile: Dictionary = player.profile
		profile.merge({"pos": player.pos, "selectIdx": player.selectIdx, "changeScore": player.changeScore})
		users[profile.userId] = profile
	info.users = users
	return info


func _receive(id: int, body: Dictionary) -> void:
	if id == Wire.ROOM_UPDATE:
		var update := _room_data(body.roomInfo) if body.has("roomInfo") else {}
		if update.is_empty():
			disconnect_server()
			return
		if update.users.has(player_id):
			room = update
			room_changed.emit(room)
		return
	if id not in [Wire.RESPONSE, Wire.FAILURE] or not busy() or body.serial != _serial:
		return
	var method := _pending
	_pending = ""
	if id == Wire.FAILURE:
		status_changed.emit(body.message)
		return
	match method:
		"roomList":
			var rooms: Array = body.roomList.map(_room_data)
			if rooms.has({}):
				disconnect_server()
				return
			rooms_received.emit(rooms)
			status_changed.emit("已连接 · 真实房间列表")
		"joinRoom":
			status_changed.emit("已加入房间")
		"userSelect":
			status_changed.emit("已提交选择")
		"exitRoom":
			room = {}
			room_changed.emit(room)
			refresh()
		"code2Session", "login":
			status_changed.emit("已收到用户信息")
			account_received.emit(method, body)


func _offline() -> void:
	_pending = ""
	room = {}
	room_changed.emit(room)
	rooms_received.emit([])
	status_changed.emit("未连接 · 启动本地房间服务后点刷新，返回示例页可用模拟数据")


func _exit_tree() -> void:
	_socket.disconnected.disconnect(_offline)
	_socket.close()
	_pending = ""
	room = {}
