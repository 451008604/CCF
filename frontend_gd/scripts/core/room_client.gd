class_name RoomClient
extends Node

signal rooms_received(rooms: Array)
signal room_changed(room: Dictionary)
signal status_changed(message: String)

var address := ConfigService.SERVER_WS_ADDRESS
var room: Dictionary = {}
var _peer: WebSocketPeer
var _player_id := "guest-%d-%d" % [OS.get_process_id(), randi()]
var _pending := ""
var _serial := 0
var _deadline := 0
var _heartbeat := 0


func busy() -> bool:
	return not _pending.is_empty()


func online() -> bool:
	return _peer != null and _peer.get_ready_state() == WebSocketPeer.STATE_OPEN


func refresh() -> void:
	if busy():
		return
	if online():
		_send("RoomList", {})
		return
	_peer = WebSocketPeer.new()
	_pending = "connect"
	_deadline = Time.get_ticks_msec() + 5000
	status_changed.emit("正在连接本地房间服务…")
	if _peer.connect_to_url(address) != OK:
		_offline()


func join_room(room_id: String) -> void:
	if not room.is_empty() or room_id.strip_edges().is_empty():
		return
	var guest := {
		"userId": _player_id, "userName": "访客", "token": "", "headImg": "",
		"score": 0, "changeScore": 0, "gold": 0, "pos": 0, "selectIdx": -1,
	}
	_send("JoinRoom", {"roomId": room_id.strip_edges(), "peopleNum": 2, "userInfo": guest})


func leave_room() -> void:
	if not room.is_empty():
		_send("ExitRoom", {})


func _send(method: String, body: Dictionary) -> void:
	if not online() or busy():
		return
	# 单次只允许一个操作，序号用于忽略已过期的应答。
	_serial += 1
	_pending = method
	_deadline = Time.get_ticks_msec() + 5000
	status_changed.emit("等待服务器回应…")
	if _peer.send_text(JSON.stringify([method, body, _serial])) != OK:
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
		refresh()
	# TSRPC 的心跳是单字节二进制包，不能用 JSON 字符串代替。
	if online() and now >= _heartbeat:
		_peer.send(PackedByteArray([0]))
		_heartbeat = now + 5000
	while online() and _peer.get_available_packet_count() > 0:
		var packet := _peer.get_packet()
		if _peer.was_string_packet():
			_receive(JSON.parse_string(packet.get_string_from_utf8()))


func _receive(packet: Variant) -> void:
	if not packet is Array or packet.size() < 2 or not packet[1] is Dictionary:
		return
	var body: Dictionary = packet[1]
	# 房间推送可能先于加入应答到达，独立处理，不清除正在等待的请求。
	if packet[0] == "RoomUpdate" and body.get("roomInfo") is Dictionary:
		var update: Dictionary = body.roomInfo
		if update.get("users", {}).has(_player_id):
			room = update
			room_changed.emit(room)
		return
	if packet.size() != 3 or packet[0] != _pending or packet[2] != _serial:
		return
	var method := _pending
	_pending = ""
	if not body.get("isSucc", false):
		status_changed.emit(str(body.get("err", {}).get("message", "操作失败")))
		return
	match method:
		"RoomList":
			rooms_received.emit(body.res.roomList)
			status_changed.emit("已连接 · 真实房间列表")
		"JoinRoom":
			status_changed.emit("已加入房间")
		"ExitRoom":
			room = {}
			room_changed.emit(room)
			refresh()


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
