extends SceneTree

const Schema = preload("res://scripts/core/protocol_schema.gd")
const Codec = preload("res://scripts/core/protobuf.gd")
const NetsSocket = preload("res://scripts/core/nets_socket.gd")
const MOVE = Schema.ENUMS["check.Wire"].MOVE

var codec := Codec.new(Schema.SCHEMA)
var socket := NetsSocket.new(Schema.SCHEMA, Schema.TYPES)
var failed := false


func expect(ok: bool, detail: String) -> void:
	if not ok:
		failed = true
		push_error(detail)


func _initialize() -> void:
	interop()
	fields()
	invalid()
	quit(1 if failed else 0)


func interop() -> void:
	var path := OS.get_environment("CCF_CHECK_DIR")
	var packet := FileAccess.get_file_as_bytes(path.path_join("go_move.bin"))
	var msg := socket.parse(packet)
	expect(not msg.is_empty() and msg.id == MOVE, "Go 帧解码失败 " + socket.error)
	if msg.is_empty():
		return
	var move: Dictionary = msg.body
	expect(move.running and move.position == {"x": 1.25, "y": -3.5}, "Go 浮点坐标和奔跑状态")
	expect(move.trail[0] == {"x": 0.0, "y": 0.0} and move.trail[1].x == -2.0, "嵌套列表默认值")
	expect(move.marks["起点"].x == 8.0 and move.marks[""].y == 0.0, "消息 map")
	expect(move.tick == 0 and move.id == 0 and not move.has("name"), "optional 和 oneof 显式零")
	var data: Dictionary = move.data
	expect(data.steps == [-2147483648, 0, -1, 2147483647], "ZigZag 列表")
	expect(data.modes == [-1, 0, 1, 77] and data.mode == -1, "枚举及未知枚举值")
	expect(data.clocks == [0, -1] and data.unsigned == -1, "无符号 64 位模式")
	expect(data.signed == ~0x7fffffffffffffff and data.delta == data.signed, "最小有符号整数")
	expect(data.names[-1] == "左" and data.flags[false] == 0, "整型与布尔键")
	expect(data.blob == PackedByteArray([0, 128, 255]) and data.labels == ["", "中文", "\ufeff🚀"], "字节与字符串列表")
	expect(data.ready == false and data.note == "" and data.speed == 1.0 / 3.0, "显式空串、false 和 double")
	move.position.x = -9.75
	move.running = false
	move.erase("id")
	move.name = "终点"
	data.signed = 0x7fffffffffffffff
	var reply := socket.frame(MOVE, move)
	expect(not reply.is_empty(), "Godot 编码失败 " + socket.error)
	var file := FileAccess.open(path.path_join("gd_move.bin"), FileAccess.WRITE)
	file.store_buffer(reply)
	file.close()


func fields() -> void:
	var empty := codec.decode("check.Move", PackedByteArray())
	expect(empty == {"running": false, "trail": [], "marks": {}}, "缺失字段的默认值")
	expect(codec.encode("ccf.UserSelect", {"idx": 0}) == PackedByteArray([8, 0]), "选择 0 必须写出")
	expect(codec.encode("ccf.UserSelect", {}).is_empty() and codec.error.is_empty(), "允许合法空消息")
	# 先写未打包 sint32，再追加两段 packed，最后再写一个未打包值。
	var mixed := PackedByteArray([8, 1, 10, 2, 0, 2, 10, 1, 3, 8, 4])
	expect(codec.decode("check.Scalars", mixed).steps == [-1, 0, 1, -2, 2], "混合 packed 解码")
	expect(codec.encode("check.Scalars", {"steps": [-1, 1]}) == PackedByteArray([10, 2, 1, 2]), "默认 packed 编码")
	var clocks := codec.encode("check.Scalars", {"clocks": [1, 2]})
	expect(clocks.size() == 18 and clocks[0] == 17 and clocks[9] == 17, "显式 unpacked 编码")
	var packed_clocks := PackedByteArray([18, 8, 1, 0, 0, 0, 0, 0, 0, 0])
	expect(codec.decode("check.Scalars", packed_clocks).clocks == [1], "unpacked 字段也接受 packed")
	var target := codec.decode("check.Move", PackedByteArray([56, 1, 50, 0]))
	expect(target.name == "" and not target.has("id"), "oneof 后出现者生效")
	var split := PackedByteArray([10, 5, 13, 0, 0, 128, 63, 10, 5, 21, 0, 0, 0, 64])
	expect(codec.decode("check.Move", split).position == {"x": 1.0, "y": 2.0}, "合并重复子消息")
	var unknown := PackedByteArray([72, 1, 81, 0, 0, 0, 0, 0, 0, 0, 0, 90, 1, 0, 99, 8, 2, 100, 109, 0, 0, 0, 0, 16, 1])
	expect(codec.decode("check.Move", unknown).running, "跳过未知字段")
	expect(codec.decode("check.Move", PackedByteArray([34, 0])).marks[""].x == 0.0, "map 缺失值")
	expect(codec.decode("check.Move", PackedByteArray([16, 1, 16, 0])).running == false, "单值覆盖")


func invalid() -> void:
	for bytes: Array in [[0], [255], [192, 175], [237, 160, 128], [240, 128, 128], [244, 144, 128, 128]]:
		var raw := PackedByteArray([50, bytes.size()])
		raw.append_array(PackedByteArray(bytes))
		codec.decode("check.Move", raw)
		expect(not codec.error.is_empty(), "不能无损表示的字符串 " + str(bytes))
	for bytes: Array in [[0], [16, 128], [16, 255,255,255,255,255,255,255,255,255,2], [10, 3, 13, 1, 2], [10, 8], [79], [99, 108], [16, 128, 128], [42, 0]]:
		codec.decode("check.Move", PackedByteArray(bytes))
		expect(not codec.error.is_empty(), "错误输入未拒绝 " + str(bytes))
	for bytes: Array in [[10, 1, 128, 8, 1], [114, 3, 0, 0, 0]]:
		codec.decode("check.Scalars", PackedByteArray(bytes))
		expect(not codec.error.is_empty(), "packed 越界")
	for body: Dictionary in [{"id": 1, "name": "x"}, {"running": 1}, {"tick": -1}, {"position": 0}, {"trail": [1]}, {"marks": {1: {}}}, {"typo": 1}]:
		codec.encode("check.Move", body)
		expect(not codec.error.is_empty(), "无效输入 " + str(body))
	for bytes: Array in [[1], [1, 0, 3, 0], [255, 255, 0, 0], [1, 0, 1, 0, 0]]:
		expect(socket.parse(PackedByteArray(bytes)).is_empty() and not socket.error.is_empty(), "无效 nets 帧")
	var maximum := socket.frame(MOVE, {"name": "x".repeat(65531)})
	expect(maximum.size() == 65539 and socket.parse(maximum).body.name.length() == 65531, "最大帧")
	expect(socket.frame(MOVE, {"name": "x".repeat(65532)}).is_empty(), "超长帧")
	expect(socket.frame(0, {}).is_empty(), "保留消息号")
	expect(socket.parse(socket.frame(MOVE, {})).body.running == false, "错误恢复")
