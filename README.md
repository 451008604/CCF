# CCF 游戏框架

[Godot 4.8 前端](frontend_gd/README.md) 和 [Go 房间服务](backend/README.md) 通过二进制 WebSocket 和 Protobuf 通信。列表、弹窗、MVVM、资源加载和语言切换可离线体验。

## 本机玩一局

1. 安装 Go 1.24.13 或更高版本。在仓库根目录执行 `make run`，也可以执行 `cd backend && go run .`。默认地址是 `ws://127.0.0.1:3010`，无需账号、Redis 或外部服务。
2. 用 Godot 4.8 打开 `frontend_gd/project.godot`，运行两个游戏实例。两个窗口都点「进入示例」和「联机房间」。
3. 第一个窗口点「创建或加入」。第二个窗口点「刷新列表」，选同一房间加入。清空房号后创建会自动分配房号。
4. 根据提示选择 0 或 1。每轮两人共用一个随机答案，猜中加 10 分，猜错减 10 分。第二轮换人先选，两轮后显示本局得分。

中途退出或断线会取消本局。补齐空座后重新开局。结算后的房间关闭，最后一人离开时删除。服务重启会清空所有房间。

## 构建和检查

在仓库根目录运行。生成文件已随工程提供，日常启动无需安装协议生成工具。

| 命令 | 用途 |
| --- | --- |
| `make build` | 编译到 `backend/bin/ccf` |
| `make pack` | 导出不含测试脚本的 `build/ccf.pck` 并检查启动，可用 `godot --main-pack build/ccf.pck` 运行 |
| `make test` | Go 单元测试、真实 WebSocket 测试和本地模拟服务测试 |
| `make race` | 启用 Go 竞态检测 |
| `make test-proto` | 用角色移动消息检查 Go 和 Godot 双向编解码、帧头及错误输入 |
| `make godot` | 运行互通检查，在临时副本导出 PCK，启动临时 Go 服务，从包内跑无头界面和双客户端对局 |
| `make check` | 依次构建、运行 Go 测试和 Godot 检查 |
| `make proto` | 修改 [protocol 目录下的协议](protocol/README.md) 后重新生成 Go 类型、Godot 字段表和消息号映射 |

联调脚本默认使用 `/Applications/Godot.app/Contents/MacOS/Godot`。其他路径可用 `GODOT_BIN=/绝对路径/Godot make godot`。测试使用同一无头进程中的两个独立 WebSocket 连接，通过按钮和界面状态检查结果，不做像素比对。

完整服务、TLS、容器和协议维护见 [backend/README.md](backend/README.md)。
