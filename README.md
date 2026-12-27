# CCF 游戏框架

同一套示例有两种前端实现。只体验列表、弹窗、资源加载或数据绑定时，可以直接打开前端。

| 工程 | 开发环境 | 入口和联机范围 |
| --- | --- | --- |
| [Cocos 前端](frontend/README.md) | Cocos Creator 3.8.8、TypeScript | 打开 `frontend`，运行 `assets/Main.scene`。示例页优先查询房间，无数据时回退到本地卡片。 |
| [Godot 前端](frontend_gd/README.md) | Godot 4.8、GDScript | 打开 `frontend_gd/project.godot`。列表使用本地数据，点击「联机房间」才发起连接。 |
| [后端](backend/README.md) | Node.js、TSRPC | 本地示例提供房间列表、加入、更新和退出。完整服务另有登录和 HTTP 接口。 |

## 在本机体验双人房间

在仓库根目录执行以下命令。首次使用 Cocos 时还需执行 `npm ci --prefix frontend`。

```bash
npm ci --prefix backend
npm run demo --prefix backend
```

1. 运行两个 Godot 游戏实例，分别点击「进入示例」和「联机房间」。
2. 在第一个窗口输入房号，点击「创建或加入」。在第二个窗口点「刷新列表」，选择同一房号并加入。
3. 两边应同时显示「已开局」。退出一方，另一方应回到等待。补齐玩家会重新开局，最后一人退出会删除房间。

示例使用访客身份和内存数据，默认连接 `ws://127.0.0.1:3010`，无需 Redis。仅演示房间流程，未接入账号登录和对局操作界面。完整服务与示例使用同一端口，请分开运行。

## 回归检查

先安装对应工程的 npm 依赖。以下命令均在仓库根目录执行。

| 命令 | 检查内容 |
| --- | --- |
| `npm test --prefix backend` | 自动启动临时服务，检查满员、重复加入、结算、断线、补位和清房。 |
| `node frontend/check.cjs` | 检查 Cocos 预制体节点路径和中英文词条。 |
| `bash tools/check-cocos.sh` | 在临时副本构建 Web Desktop 调试包，检查类型、入口和资源，再用 Chromium 运行页面交互。需要 Python 3，测试离线回退时请关闭本机 3010 端口的房间服务。 |
| `bash tools/check-godot.sh` | 导出 Godot PCK 并从包内运行界面、缓存、延迟加载和双客户端联机测试。脚本自行启动临时后端。 |

两套界面检查通过按钮事件验证逻辑，不检查像素布局。脚本默认使用 macOS 应用目录，可通过 `COCOS_BIN`、`CHROME_BIN`、`GODOT_BIN` 指定可执行文件的绝对路径。临时构建和测试存档会在结束时清理。
