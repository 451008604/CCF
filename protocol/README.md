# 修改协议

在仓库根目录执行 `make proto`。本机验证使用 protoc 22.2、protoc-gen-go v1.26.0 和 Go 1.24.13。可用 `go install google.golang.org/protobuf/cmd/protoc-gen-go@v1.26.0` 安装 Go 插件。确保 protoc 和插件都在 PATH 中。

生成器递归读取这里的 `.proto`，通过同一次 protoc 编译生成 [Go 类型](../backend/pb) 和 [Godot 表](../frontend_gd/scripts/core/protocol_schema.gd)。表包含字段、枚举和消息号对应的完整类型名。生成文件直接随工程维护，无需手改。

## 加字段或消息

1. 加字段时选一个未用过的字段号。例如在 [Profile](room.proto) 中加 `optional bool online = 6;`。保留旧编号，删字段时用 `reserved`。子消息不用分配网络编号。
2. 增加能独立发送的消息时，在枚举值上写一次完整类型名。可以在已有 Wire 中加一项，也可以新建文件。以下是 `protocol/chat.proto` 的示例。

```proto
syntax = "proto3";
package chat;
option go_package = "ccf/pb/chat";

import "nets.proto";

enum Wire {
  UNUSED = 0;
  SAY = 101 [(ccf.payload) = "chat.Say"];
}

message Say {
  string text = 1;
}
```

3. 运行 `make proto`。各文件从 protocol 根目录开始引用，Go 包用 `ccf/pb` 或它的子包。网络编号在全项目中唯一，范围为 1 至 65535。多个编号可以用同一消息类型，见 [心跳](room.proto)。
4. 接业务。Go 服务在 [ws.go](../backend/internal/server/ws.go) 的启动流程中用 `register(chat.Wire_SAY, s.say)` 注册接收函数。导入 `ccf/pb/chat`，函数参数为 `(nets.IConnection, *chat.Say)`。只有注册过的业务才会被服务处理。客户端用 `socket.send(Schema.ENUMS["chat.Wire"].SAY, {"text": "你好"})` 发送。
5. 运行 `make test-proto` 做互通检查，或用 `make check` 连同房间联调一起跑。文件改名或删除后，确认并移除旧文件对应的 `.pb.go`，生成器不会主动删文件。

## 单独复用

只处理 Protobuf 时，使用 [protobuf.gd](../frontend_gd/scripts/core/protobuf.gd) 和生成的字段表。以下示例使用已有的[角色移动测试协议](check/move.proto)。

```gdscript
const Schema = preload("res://scripts/core/protocol_schema.gd")
const Codec = preload("res://scripts/core/protobuf.gd")

func example() -> void:
    var codec := Codec.new(Schema.SCHEMA)
    var data := codec.encode("check.Move", {"position": {"x": 1.25, "y": -3.5}, "running": true})
    if not codec.error.is_empty():
        push_error(codec.error)
        return
    var move := codec.decode("check.Move", data)
    if codec.error.is_empty():
        print(move.position.x, move.running)
```

需要网络时，用 [nets_socket.gd](../frontend_gd/scripts/core/nets_socket.gd) 的 `NetsSocket.new(Schema.SCHEMA, Schema.TYPES)`。连接 `connected`、`received(id, body)`、`disconnected` 信号后调用 `open(address)`，在每帧调用 `poll()`，连上后用 `send(id, body)`。可用 `enable_heartbeat(ping, pong)` 启用 nonce 回显心跳。每个 WebSocket 二进制帧包含小端 uint16 消息号、小端 uint16 正文长度和最多 65535 字节的正文。现成用法见 [room_client.gd](../frontend_gd/scripts/core/room_client.gd)。

## 数据约定与限制

- 面向 proto3。消息和 map 用 Dictionary，字段名采用 Protobuf JSON 名，如 `user_id` 对应 `userId`。列表用 Array，数值列表可读 packed、unpacked 和两者混用。枚举用整数，bytes 用 PackedByteArray。
- 普通标量缺失时解码为零值，列表和 map 为空。缺失的子消息、optional 和 oneof 成员没有对应键，用 `has()` 区分缺失与显式 0。传入的零值会写出。oneof 编码只能指定一项，解码时最后出现的成员生效。
- GDScript int 为有符号 64 位。uint64 和 fixed64 保留全部比特，超过 2⁶³−1 的值显示为负数，最大值对应 -1。32 位整数编码时检查范围。float 按单精度取整，double 用双精度。字符串要求有效 UTF-8，不支持内嵌 NUL，二进制内容用 bytes。
- 空消息合法，每次操作后检查 `error`。未知字段解码时跳过，重新编码不会保留。编码拒绝未知键，解码拒绝已知字段的错误线型、越界长度和截断数据。嵌套深度上限 64，单个编解码器实例按顺序使用。
- [互通检查](../tools/godot/protocol.gd) 使用临时文件交换完整二进制帧，由 Go 标准 Protobuf 核对 Godot 改写后的消息。301 号只用于测试，没有在游戏服务注册。没有做完整 Protobuf 一致性认证，未覆盖 proto2、Editions 和自定义正文扩展。
