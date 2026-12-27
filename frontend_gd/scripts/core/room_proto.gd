extends RefCounted

const Schema = preload("res://scripts/core/room_schema.gd")
const Wire = Schema.Wire
const TYPES := {
	Wire.REQUEST: "Request", Wire.RESPONSE: "Response", Wire.FAILURE: "Failure",
	Wire.ROOM_UPDATE: "RoomUpdate", Wire.PING: "Heartbeat", Wire.PONG: "Heartbeat",
}

var _data: PackedByteArray
var _at := 0
var _valid := true


static func frame(id: int, body: Dictionary) -> PackedByteArray:
	var payload := _encode(TYPES[id], body)
	if payload.size() > 65535:
		return PackedByteArray()
	var packet := PackedByteArray([0, 0, 0, 0])
	packet.encode_u16(0, id)
	packet.encode_u16(2, payload.size())
	packet.append_array(payload)
	return packet


static func _varint(data: PackedByteArray, n: int) -> void:
	# GDScript 右移保留符号位，掩码模拟无符号右移。
	while n < 0 or n >= 128:
		data.append((n & 127) | 128)
		n = (n >> 7) & 0x1ffffffffffffff
	data.append(n)


static func _encode(kind: String, body: Dictionary) -> PackedByteArray:
	var data := PackedByteArray()
	var fields: Dictionary = Schema.SCHEMA[kind]
	for number: int in fields:
		var field: Array = fields[number]
		var key: String = field[0]
		if not body.has(key):
			continue
		var values: Array = body[key] if field[2] else [body[key]]
		for value: Variant in values:
			var t: String = field[1]
			if t in ["uint32", "sint32", "sint64"]:
				var n := int(value)
				_varint(data, number << 3)
				_varint(data, n if t == "uint32" else (n << 1) ^ (n >> 63))
			else:
				var bytes: PackedByteArray = value.to_utf8_buffer() if t == "string" else _encode(t, value)
				_varint(data, (number << 3) | 2)
				_varint(data, bytes.size())
				data.append_array(bytes)
	return data


# nets 的服务端每次 SendMsg 发一条完整二进制消息。
func parse(packet: PackedByteArray) -> Dictionary:
	if packet.size() < 4 or packet.decode_u16(2) != packet.size() - 4:
		return {}
	var id := packet.decode_u16(0)
	if not TYPES.has(id):
		return {}
	_data = packet
	_at = 4
	_valid = true
	var body := _decode(TYPES[id], packet.size())
	return {"id": id, "body": body} if _valid else {}


func _read_varint(limit: int) -> int:
	var n := 0
	for shift in range(0, 64, 7):
		if _at >= limit or (shift == 63 and _data[_at] > 1):
			break
		var b := _data[_at]
		_at += 1
		n |= (b & 127) << shift
		if b < 128:
			return n
	_valid = false
	return 0


func _decode(kind: String, limit: int) -> Dictionary:
	var fields: Dictionary = Schema.SCHEMA[kind]
	var body := {}
	# proto3 允许省略零值；optional 和 oneof 需要保留缺失状态。
	for field: Array in fields.values():
		if field[2]:
			body[field[0]] = []
		elif not field[3]:
			body[field[0]] = "" if field[1] == "string" else 0
	while _valid and _at < limit:
		var tag := _read_varint(limit)
		var wire := tag & 7
		var field: Array = fields.get(tag >> 3, [])
		var t: String = "" if field.is_empty() else field[1]
		if tag < 8 or tag > 0xffffffff:
			_valid = false
			break
		var value: Variant
		if wire == 0:
			var n := _read_varint(limit)
			if t == "uint32":
				value = n & 0xffffffff
			elif t in ["sint32", "sint64"]:
				value = ((n >> 1) & 0x7fffffffffffffff) ^ -(n & 1)
			else:
				continue
		elif wire in [1, 2, 5]:
			var size := _read_varint(limit) if wire == 2 else (8 if wire == 1 else 4)
			if size < 0 or size > limit - _at:
				_valid = false
				break
			var end := _at + size
			if wire == 2 and t == "string":
				value = _data.slice(_at, end).get_string_from_utf8()
			elif wire == 2 and Schema.SCHEMA.has(t):
				value = _decode(t, end)
			else:
				_at = end
				continue
			_at = end
		else:
			_valid = false
			break
		if field[2]:
			body[field[0]].append(value)
		else:
			body[field[0]] = value
	return body
