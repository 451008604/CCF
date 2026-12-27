extends RefCounted

# 只依赖构造时传入的字段表。空消息合法，调用后用 error 区分失败。
const MAX_DEPTH := 64
const WIRES := {
	"int32": 0, "int64": 0, "uint32": 0, "uint64": 0, "sint32": 0, "sint64": 0,
	"bool": 0, "enum": 0, "fixed64": 1, "sfixed64": 1, "double": 1,
	"string": 2, "bytes": 2, "message": 2, "fixed32": 5, "sfixed32": 5, "float": 5,
}

var error := ""
var _schema: Dictionary
var _data: PackedByteArray
var _at: int


func _init(schema: Dictionary) -> void:
	_schema = schema


func encode(type: String, body: Dictionary) -> PackedByteArray:
	error = ""
	var data := _encode(type, body, 0)
	return data if error.is_empty() else PackedByteArray()


func decode(type: String, data: PackedByteArray) -> Dictionary:
	error = ""
	_data = data
	_at = 0
	var body := _decode(type, data.size(), 0, {})
	_data = PackedByteArray()
	return body if error.is_empty() else {}


static func _varint(data: PackedByteArray, n: int) -> void:
	# 右移时清除符号扩展，保留 uint64 的完整位模式。
	while n < 0 or n >= 128:
		data.append((n & 127) | 128)
		n = (n >> 7) & 0x1ffffffffffffff
	data.append(n)


static func _bytes(data: PackedByteArray, value: PackedByteArray) -> void:
	_varint(data, value.size())
	data.append_array(value)


static func _valid_value(kind: String, value: Variant) -> bool:
	match kind:
		"message": return value is Dictionary
		"string": return value is String
		"bytes": return value is PackedByteArray
		"bool": return value is bool
		"double", "float": return value is float or value is int
		"int32", "sint32", "sfixed32", "enum":
			return value is int and value >= -2147483648 and value <= 2147483647
		"uint32", "fixed32":
			return value is int and value >= 0 and value <= 0xffffffff
		_: return value is int


func _write(data: PackedByteArray, field: Dictionary, value: Variant, depth: int) -> void:
	var kind: String = field.kind
	if not _valid_value(kind, value):
		error = "字段类型或数值越界 %s (%s)" % [field.name, kind]
		return
	var pos := data.size()
	match WIRES[kind]:
		0:
			var n := int(value)
			if kind in ["sint32", "sint64"]:
				n = (n << 1) ^ (n >> 63)
			_varint(data, n)
		1:
			data.resize(pos + 8)
			if kind == "double":
				data.encode_double(pos, value)
			else:
				data.encode_s64(pos, value)
		2:
			match kind:
				"string": _bytes(data, value.to_utf8_buffer())
				"bytes": _bytes(data, value)
				"message": _bytes(data, _encode(field.message, value, depth + 1))
		5:
			data.resize(pos + 4)
			match kind:
				"float": data.encode_float(pos, value)
				"fixed32": data.encode_u32(pos, value)
				"sfixed32": data.encode_s32(pos, value)


func _encode(type: String, body: Dictionary, depth: int) -> PackedByteArray:
	var data := PackedByteArray()
	if depth > MAX_DEPTH or not _schema.has(type):
		error = "消息类型未知或嵌套过深 " + type
		return data
	var fields: Dictionary = _schema[type]
	var groups := {}
	var count := 0
	for number: int in fields:
		var field: Dictionary = fields[number]
		if not body.has(field.name):
			continue
		count += 1
		if field.has("oneof"):
			if groups.has(field.oneof):
				error = "互斥字段重复 " + field.oneof
				return data
			groups[field.oneof] = true
		var value: Variant = body[field.name]
		var tag: int = (number << 3) | WIRES[field.kind]
		if field.has("map"):
			if not value is Dictionary:
				error = "需要字典 " + field.name
				return data
			# map 在线上是重复的 Entry 消息，键和值分别为字段 1 和 2。
			for key: Variant in value:
				_varint(data, tag)
				_write(data, field, {"key": key, "value": value[key]}, depth)
				if not error.is_empty():
					return data
		elif field.has("list"):
			if not value is Array:
				error = "需要数组 " + field.name
				return data
			var packed := PackedByteArray()
			for item: Variant in value:
				if field.has("packed"):
					_write(packed, field, item, depth)
				else:
					_varint(data, tag)
					_write(data, field, item, depth)
				if not error.is_empty():
					return data
			if not packed.is_empty():
				_varint(data, (number << 3) | 2)
				_bytes(data, packed)
		else:
			# 显式传入的零值也要编码，尤其是 optional 和 oneof。
			_varint(data, tag)
			_write(data, field, value, depth)
			if not error.is_empty():
				return data
	if count != body.size():
		error = "包含未定义字段 " + type
	return data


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
	error = "varint 截断或溢出"
	return 0


# 子消息与 packed 字段都只能在自己的长度边界内读取。
func _end(wire: int, limit: int) -> int:
	var size := _read_varint(limit) if wire == 2 else (8 if wire == 1 else 4)
	if size < 0 or size > limit - _at:
		error = "字段长度越界"
		return _at
	return _at + size


func _skip(tag: int, limit: int, depth: int) -> void:
	match tag & 7:
		0: _read_varint(limit)
		1, 2, 5: _at = _end(tag & 7, limit)
		3:
			# 忽略旧版未知 group，但起止字段号必须配对。
			while depth < MAX_DEPTH and _at < limit and error.is_empty():
				var nested := _read_varint(limit)
				if nested < 8 or nested > 0xffffffff:
					break
				if (nested & 7) == 4:
					if (nested >> 3) == (tag >> 3):
						return
					break
				_skip(nested, limit, depth + 1)
			error = "未知 group 未正确结束"
		_: error = "无效的 wire type"


func _scalar(kind: String, limit: int) -> Variant:
	var wire: int = WIRES[kind]
	if wire == 0:
		var n := _read_varint(limit)
		match kind:
			"bool": return n != 0
			"uint32": return n & 0xffffffff
			"int32", "enum": return (n << 32) >> 32
			"sint32": return ((n & 0xffffffff) >> 1) ^ -(n & 1)
			"sint64": return ((n >> 1) & 0x7fffffffffffffff) ^ -(n & 1)
			_: return n
	var pos := _at
	_at = _end(wire, limit)
	if not error.is_empty():
		return null
	match kind:
		"float": return _data.decode_float(pos)
		"double": return _data.decode_double(pos)
		"sfixed32": return _data.decode_s32(pos)
		"fixed32": return _data.decode_u32(pos)
		_: return _data.decode_s64(pos)


func _defaults(type: String) -> Dictionary:
	var body := {}
	for field: Dictionary in _schema[type].values():
		if field.has("map"):
			body[field.name] = {}
		elif field.has("list"):
			body[field.name] = []
		elif not field.has("presence"):
			match field.kind:
				"bytes": body[field.name] = PackedByteArray()
				"string": body[field.name] = ""
				"bool": body[field.name] = false
				"float", "double": body[field.name] = 0.0
				_: body[field.name] = 0
	return body


func _read(field: Dictionary, limit: int, depth: int, previous: Dictionary) -> Variant:
	if WIRES[field.kind] != 2:
		return _scalar(field.kind, limit)
	var end := _end(2, limit)
	if not error.is_empty():
		return null
	if field.kind == "message":
		return _decode(field.message, end, depth + 1, previous)
	var raw := _data.slice(_at, end)
	_at = end
	if field.kind == "bytes":
		return raw
	if not _valid_text(raw):
		error = "字符串包含 NUL 或无效 UTF-8"
		return ""
	# Godot 会把开头的 U+FEFF 当作文件标记去掉，协议字符串要原样保留。
	if raw.size() >= 3 and raw[0] == 0xef and raw[1] == 0xbb and raw[2] == 0xbf:
		return (PackedByteArray([32]) + raw).get_string_from_utf8().substr(1)
	return raw.get_string_from_utf8()


# 先检查再交给引擎，避免非法输入被替换成其他字符，或在 NUL 处截断。
static func _valid_text(raw: PackedByteArray) -> bool:
	var remaining := 0
	var low := 0x80
	var high := 0xbf
	for b: int in raw:
		if remaining > 0:
			if b < low or b > high:
				return false
			remaining -= 1
			low = 0x80
			high = 0xbf
		elif b > 0 and b < 0x80:
			continue
		elif b >= 0xc2 and b <= 0xdf:
			remaining = 1
		elif b >= 0xe0 and b <= 0xef:
			remaining = 2
			low = 0xa0 if b == 0xe0 else 0x80
			high = 0x9f if b == 0xed else 0xbf
		elif b >= 0xf0 and b <= 0xf4:
			remaining = 3
			low = 0x90 if b == 0xf0 else 0x80
			high = 0x8f if b == 0xf4 else 0xbf
		else:
			return false
	return remaining == 0


func _decode(type: String, limit: int, depth: int, body: Dictionary) -> Dictionary:
	if depth > MAX_DEPTH or not _schema.has(type):
		error = "消息类型未知或嵌套过深 " + type
		return {}
	var fields: Dictionary = _schema[type]
	if body.is_empty():
		body = _defaults(type)
	while _at < limit and error.is_empty():
		var tag := _read_varint(limit)
		if tag < 8 or tag > 0xffffffff:
			error = "无效字段号"
			break
		var wire := tag & 7
		var field: Dictionary = fields.get(tag >> 3, {})
		if field.is_empty():
			_skip(tag, limit, depth)
			continue
		var key: String = field.name
		var expected: int = WIRES[field.kind]
		# 可打包列表必须同时接受 packed、逐个编码及两者混用。
		if field.has("list") and expected != 2 and wire == 2:
			var end := _end(2, limit)
			while _at < end and error.is_empty():
				body[key].append(_scalar(field.kind, end))
			continue
		if wire != expected:
			error = "字段编码不匹配 " + key
			break
		# 同一单值消息分段出现时合并，oneof 切换成员时清除旧值。
		var previous := {}
		if field.kind == "message" and field.has("presence"):
			previous = body.get(key, {})
		var value: Variant = _read(field, limit, depth, previous)
		if not error.is_empty():
			break
		if field.has("map"):
			if not value.has("value"):
				value.value = _defaults(_schema[field.message][2].message)
			body[key][value.key] = value.value
		elif field.has("list"):
			body[key].append(value)
		else:
			if field.has("oneof"):
				for other: Dictionary in fields.values():
					if other.get("oneof") == field.oneof:
						body.erase(other.name)
			body[key] = value
	return body
