class_name RoomClient
extends Node

const Proto = preload("res://scripts/core/room_proto.gd")
const Wire = Proto.Wire
const Status = Proto.Schema.Status

signal rooms_received(rooms: Array)
signal room_changed(room: Dictionary)
signal status_changed(message: String)
signal account_received(method: String, data: Dictionary)

var address := ConfigService.SERVER_WS_ADDRESS
var room: Dictionary = {}
var player_id := "guest-%d-%d" % [OS.get_process_id(), randi()]
var heartbeat_count := 0
var _peer: WebSocketPeer
var _proto := Proto.new()
var _pending := ""
var _serial := 0
var _deadline := 0
var _heartbeat := 0
var _nonce := 0
var _waiting_pong := false


func busy() -> bool:
	return not _pending.is_empty()


func online() -> bool:
	return _peer != null and _peer.get_ready_state() == WebSocketPeer.STATE_OPEN


func refresh() -> void:
	if busy():
		return
	if online():
		_send("roomList", {})
		return
	_peer = WebSocketPeer.new()
	_peer.inbound_buffer_size = 256 * 1024
	_pending = "connect"
	_deadline = Time.get_ticks_msec() + 5000
	status_changed.emit("正在连接房间服务…")
	if _peer.connect_to_url(address) != OK:
		_offline()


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
	var data := Proto.frame(Wire.REQUEST, request)
	if data.is_empty() or _peer.send(data, WebSocketPeer.WRITE_MODE_BINARY) != OK:
		_offline()


func _process(_delta: float) -> void:
	if _peer == null:
		return
	_peer.poll()
	var now := Time.get_ticks_msec()
	if _peer.get_ready_state() == WebSocketPeer.STATE_CLOSED or (busy() and now >= _deadline):
		_offline()
		return
	if not online():
		return
	if _pending == "connect":
		_pending = ""
		_heartbeat = now + 5000
		_waiting_pong = false
		heartbeat_count = 0
		refresh()
	while online() and _peer.get_available_packet_count() > 0:
		var packet := _peer.get_packet()
		var msg := _proto.parse(packet)
		if _peer.was_string_packet() or msg.is_empty():
			_offline()
			return
		_receive(msg.id, msg.body)
	if online() and now >= _heartbeat:
		_nonce = (_nonce + 1) & 0xffffffff
		if _waiting_pong or _peer.send(Proto.frame(Wire.PING, {"nonce": _nonce}), WebSocketPeer.WRITE_MODE_BINARY) != OK:
			_offline()
			return
		_waiting_pong = true
		_heartbeat = now + 5000


# 网络按座位传列表，界面仍按玩家 ID 查询。
func _room_data(info: Dictionary) -> Dictionary:
	var users := {}
	for player: Dictionary in info.users:
		var profile: Dictionary = player.profile
		profile.merge({"pos": player.pos, "selectIdx": player.selectIdx, "changeScore": player.changeScore})
		users[profile.userId] = profile
	info.users = users
	return info


func _receive(id: int, body: Dictionary) -> void:
	if id == Wire.PONG:
		if _waiting_pong and body.nonce == _nonce:
			_waiting_pong = false
			heartbeat_count += 1
		return
	if id == Wire.ROOM_UPDATE:
		var update := _room_data(body.roomInfo)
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
			rooms_received.emit(body.roomList.map(_room_data))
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
	_close()
	_pending = ""
	room = {}
	room_changed.emit(room)
	rooms_received.emit([])
	status_changed.emit("未连接 · 启动本地房间服务后点刷新，返回示例页可用模拟数据")


func _close() -> void:
	if _peer != null:
		_peer.close()
		_peer = null


func _exit_tree() -> void:
	_close()
