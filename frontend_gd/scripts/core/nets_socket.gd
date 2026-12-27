extends RefCounted

const Codec = preload("res://scripts/core/protobuf.gd")

signal connected
signal received(id: int, body: Dictionary)
signal disconnected

var heartbeat_count := 0
var error := ""
var _types: Dictionary
var _codec: Codec
var _peer: WebSocketPeer
var _opening := false
var _ping: int
var _pong: int
var _next_ping: int
var _nonce := 0
var _waiting_pong := false


func _init(schema: Dictionary, types: Dictionary) -> void:
	_types = types
	_codec = Codec.new(schema)


# 可选的 nonce 回显心跳，具体编号由使用方传入。
func enable_heartbeat(ping: int, pong: int) -> void:
	_ping = ping
	_pong = pong


func open(address: String) -> void:
	if _peer != null:
		return
	error = ""
	_peer = WebSocketPeer.new()
	_peer.inbound_buffer_size = 256 * 1024
	_peer.outbound_buffer_size = 256 * 1024
	_opening = true
	if _peer.connect_to_url(address) != OK:
		_fail("连接失败")


func close() -> void:
	if _peer == null:
		return
	_peer.close()
	_peer = null
	disconnected.emit()


func _fail(reason: String) -> void:
	error = reason
	close()


func online() -> bool:
	return _peer != null and _peer.get_ready_state() == WebSocketPeer.STATE_OPEN


func frame(id: int, body: Dictionary) -> PackedByteArray:
	error = ""
	if id < 1 or id > 65535 or not _types.has(id):
		error = "未知消息号"
		return PackedByteArray()
	var payload := _codec.encode(_types[id], body)
	if not _codec.error.is_empty() or payload.size() > 65535:
		error = _codec.error if not _codec.error.is_empty() else "正文过长"
		return PackedByteArray()
	# nets 默认包头是两个小端 uint16，长度只计算正文。
	var packet := PackedByteArray([0, 0, 0, 0])
	packet.encode_u16(0, id)
	packet.encode_u16(2, payload.size())
	packet.append_array(payload)
	return packet


func parse(packet: PackedByteArray) -> Dictionary:
	error = ""
	if packet.size() < 4 or packet.decode_u16(2) != packet.size() - 4:
		error = "包长错误"
		return {}
	var id := packet.decode_u16(0)
	if not _types.has(id):
		error = "未知消息号"
		return {}
	var body := _codec.decode(_types[id], packet.slice(4))
	error = _codec.error
	return {"id": id, "body": body} if error.is_empty() else {}


func send(id: int, body: Dictionary) -> void:
	if not online():
		_fail("连接未就绪")
		return
	var data := frame(id, body)
	if data.is_empty():
		_fail(error)
	elif _peer.send(data, WebSocketPeer.WRITE_MODE_BINARY) != OK:
		_fail("发送失败")


func poll() -> void:
	if _peer == null:
		return
	_peer.poll()
	if _peer.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_fail("连接已关闭")
		return
	if not online():
		return
	var now := Time.get_ticks_msec()
	if _opening:
		_opening = false
		_next_ping = now + 5000
		_waiting_pong = false
		heartbeat_count = 0
		connected.emit()
	# 信号回调可以主动关闭连接，每次读取前重新检查。
	while online() and _peer.get_available_packet_count() > 0:
		var packet := _peer.get_packet()
		if _peer.was_string_packet():
			_fail("只接受二进制消息")
			return
		var msg := parse(packet)
		if msg.is_empty():
			_fail(error)
			return
		if msg.id == _pong:
			if _waiting_pong and msg.body.get("nonce") == _nonce:
				_waiting_pong = false
				heartbeat_count += 1
		else:
			received.emit(msg.id, msg.body)
	if online() and _ping != 0 and now >= _next_ping:
		if _waiting_pong:
			_fail("心跳超时")
			return
		_nonce = (_nonce + 1) & 0xffffffff
		_waiting_pong = true
		_next_ping = now + 5000
		send(_ping, {"nonce": _nonce})
