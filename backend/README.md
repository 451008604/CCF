# Go 房间服务

以下命令在 `backend` 目录运行。

```sh
go run .                          # 本机访客示例
go run . -addr 127.0.0.1:3020     # 自选端口，0 表示由系统分配
go run . -full                    # 另开 HTTP 并读取可选配置
go test -race ./...
```

默认示例只监听回环地址，忽略所有外部配置。完整模式也默认监听本机。两个模式共用 3010 端口，任选其一启动。修改客户端地址请编辑 [config.gd](../frontend_gd/scripts/core/config.gd)。

## 完整模式

| 环境变量 | 用途 |
| --- | --- |
| `HTTP_ADDR` | 静态资源监听地址，默认 `127.0.0.1:3011` |
| `STATIC_DIR` | 已存在的资源目录，默认 `./res`。仅提供其中的普通文件 |
| `TLS_CERT`、`TLS_KEY` | 同时设置证书和私钥路径，启用 WSS 与 HTTPS |
| `WX_APP_ID`、`WX_SECRET` | 同时设置后，`code2Session` 用微信登录码换取 openid |
| `REDIS_URL` | 例如 `redis://127.0.0.1:6379/0`。用 `login.userId` 作键读取 JSON，返回公开资料。未找到时返回空资料 |
| `EXIT_URL` | 实际离开或断线后异步 POST JSON，字段为 `user_id` 和 `code`（房号）。未设置时不通知 |

微信与 Redis 操作走 WebSocket。未配置时返回对应的 Protobuf 错误，房间仍可使用。HTTP 独立提供静态文件。密钥仅由部署环境注入。访客可以自行填写玩家 ID 和资料，查询资料不会验证身份。只在可信环境使用，勿把访客入口直接暴露到公网。

### 容器

```sh
docker build -t ccf-room .
docker run --rm -p 127.0.0.1:3010:3010 -p 127.0.0.1:3011:3011 ccf-room
```

镜像以非特权用户运行完整模式。可只读挂载资源目录到 `/app/res`。证书和私钥请从容器外挂载。

## 协议和生成

在 [protocol](../protocol/README.md) 目录中维护多份 proto3 协议。运行 `make proto`，`cmd/gdschema` 调用 protoc 生成 Go 类型，并用同一次编译的描述符生成 Godot 字段表、枚举和网络消息号映射。`register` 从业务回调推导消息类型，启动时与枚举值上的 `ccf.payload` 核对。添加字段或消息的示例、工具版本和限制见[协议说明](../protocol/README.md)。

已按 `github.com/451008604/nets v1.2.5` 的 `connectionws.go`、`datapack.go` 和 `connectionbase.go` 实现。HTTP 升级后使用 `nets.NewConnectionWS`、连接管理器、路由和 `SendMsg`。显式设置 `ProtocolIsJson=false`。每条 WebSocket 二进制消息携带一个包，前两字节为小端 uint16 消息号，接着两字节是小端 uint16 正文长度，随后是 Protobuf 正文。最大正文 65535 字节。

| 消息号 | 正文 | 行为 |
| --- | --- | --- |
| 1 | Request | serial 配对请求和应答。action 选一个操作，选择 0 也必须写出 idx |
| 2 / 3 | Response / Failure | 成功或失败都带原 serial |
| 4 | RoomUpdate | 独立快照可先于应答到达。只带公开信息，按座号排列 |
| 5 / 6 | Heartbeat | 每 5 秒发送一次，原样回显 nonce。服务端读超时 15 秒 |

## 代码位置

- `internal/server` 管理连接和外部服务。状态变更和快照入队在同一把锁内完成，每条连接独立按序发送。队列满时关闭慢连接。
- `internal/hall` 负责等待列表、房号、唯一入座、补位和退房。为保证最大快照可装入一帧，房间限 2 至 64 人，房号、玩家 ID 和昵称分别限 128 字节，头像地址限 512 字节。等待列表超过一帧会返回错误。
- `internal/game` 保管示例答案和分数。每人每轮选一次，每轮顺移先手，轮数等于座位数。仅更新本局分数，不写回 Redis。
