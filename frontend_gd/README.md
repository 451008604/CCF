# CCF Frontend GD (Godot 4.8)

用 Godot 4.8 打开 `project.godot`，按 F5 启动。示例列表、弹窗、资源加载、语言和 MVVM 都可以离线使用。

## 功能

- **启动与六层 UI 架构**：`Main` 启动流程、`LoadingPanel` 进度条、`Background / SceneLayer / MenuLayer / PanelLayer / TipsLayer / TopLayer` 六层管理，带过期异步切换/弹窗防竞态保护与点击穿透控制
- **Core 服务体系**：
  - `LogService` (`App.log`)：统一 `info / warn / error` 日志输出
  - `EventBus` (`App.event_bus`)：发布订阅事件总线，配合 `ComponentBase.listen` 在节点退出场景树时自动注销
  - `UIService` (`App.ui`)：异步 `switch_scene` / `open_panel`、`close_panel`、多位置自定义底色 `show_tips`（`TIPS_TOP / TIPS_CENTER / TIPS_BOTTOM`）与场景切换自动关闭所有弹窗
  - `ResourceService` (`App.resource`)：基于 `ResourceLoader.load_threaded_request` 的异步资源/场景加载与实例化（`load_resource_async` / `load_scene_async` / `instantiate_scene_async` / `load_json_async` / `load_text_async` / `load_dir_async` / `load_remote_bytes_async`）以及 `release_resource` 缓存释放
  - `BundleService` (`App.bundle`)：目录级同步与异步预加载（`preload_directory` / `preload_directory_async`）及进度回调
  - `LanguageService` (`App.language`)：中英文动态切换、`{field}` / `{nested.field}` 模板插值与 `{@i18nKey}` 嵌套词条翻译
  - `StorageService` (`App.storage`)：持久化存储（数值、文本、JSON 字典往返）
  - `TimerService` (`App.timer`)：可取消定时器与失效回调自动清理
  - `AudioService` (`App.audio`)：音乐与音效音量实时更新及持久化
  - `CryptoService`：MD5、签名与 Base64 编解码工具
- **MVVM 响应式模块** (`scripts/core/mvvm/`)：
  - `ViewModel` + `VMService` (`App.vm`)：命名 ViewModel 注册、点路径监听与跨场景状态保留，支持晚绑定（Late-Binding）
  - `VMLabel`：声明式文本绑定，联动 `ViewModel` 与 `LanguageService`（支持 `{field}` 与 `{@i18nKey}` 自动翻译）
  - `VMNodeActive`：声明式节点显隐条件控制（`truthy / falsy / == / != / > / >= / < / <=`）
  - `VMBinder`：代码式绑定（`bind_label` / `bind_visible`），节点退出场景树自动解绑
- **完整示例场景集**（全内置 Godot Control + `StyleBoxFlat`，零外部美术资源依赖）：
  - `main_scene.tscn` (`MainScene`)：主入口页，进入框架示例
  - `example_scene.tscn` (`ExampleScene`)：异步卡片列表、竞态版本号保护、`EventBus` 弹窗回传、多位置提示、语言切换、分级日志
  - `example_panel.tscn` (`ExamplePanel`)：`ComponentBase` 自动绑定 `btn_close`、`EventBus` 发送事件、切换场景自动关闭弹窗演示
  - `example_sub_scene.tscn` (`ExampleSubScene`)：异步资源与框架能力实验室（JSON/Text/目录/预制体异步加载、**5 秒模拟远程异步加载与竞态/销毁拦截**、**5s 加载 + 2s 主动销毁临时宿主节点演练**、目录预加载进度、持久化存储、定时器、加解密、音量持久化、语言切换）
  - `example_mvvm_scene.tscn` (`ExampleMVVMScene`)：MVVM + 多语言联动示例（所有按钮仅修改 ViewModel 状态或语言，脚本零手动刷新 UI 代码）

## 联机与离线示例

按[双人房间说明](../README.md)启动本地服务，进入「联机房间」。地址在 `scripts/core/config.gd` 的 `SERVER_WS_ADDRESS`。列表只显示等待中的房间。留空房号可自动创建，选择列表项可填入房号。

`RoomClient` 管理访客连接、请求序号、心跳和手动重连。它把服务端按座位排列的玩家列表转换成按玩家 ID 查询的字典。房间页通过 `room_changed` 更新座位、回合、选择按钮和分数。返回示例页会断开连接。账号接口通过 `account_received` 返回结果，示例不自动调用。

[protobuf.gd](scripts/core/protobuf.gd) 独立编解码，[nets_socket.gd](scripts/core/nets_socket.gd) 处理帧头、WebSocket 和心跳，[room_client.gd](scripts/core/room_client.gd) 处理请求、应答和房间推送。字段、枚举和消息号映射由 `make proto` 生成。示例和限制见[协议说明](../protocol/README.md)。

资源实验室的「释放卡片场景缓存」只清除框架持有的场景引用。已显示的卡片会保留，再次点击会提示没有缓存。点击「异步实例化预制体」可重新加载。JSON 和文本由文件接口直接读取。

## 运行与检查

在仓库根目录运行 `bash tools/check-godot.sh`，会从临时导出的 PCK 检查界面交互和联机。

使用 Godot 4.8 打开 `frontend_gd/project.godot`，或通过命令行验证：

```bash
/Applications/Godot.app/Contents/MacOS/Godot --path frontend_gd --editor
/Applications/Godot.app/Contents/MacOS/Godot --headless --path frontend_gd --editor --quit
/Applications/Godot.app/Contents/MacOS/Godot --headless --path frontend_gd --quit-after 1
```

## 目录结构

```text
frontend_gd/
├── project.godot
├── assets/
│   └── example/            # 示例 JSON / Text 资源
├── locales/                # zh.json / en.json 多语言词条
├── scenes/
│   ├── main.tscn           # 启动根场景（六层 UI + LoadingPanel）
│   ├── main_scene.tscn     # 主入口页
│   ├── example_scene.tscn  # 列表、事件、提示与语言示例页
│   ├── example_rooms.tscn  # 双人联机房间
│   ├── example_sub_scene.tscn   # 异步资源、5s远程挂载与 Core 能力实验室
│   ├── example_mvvm_scene.tscn  # MVVM + 多语言联动示例页
│   ├── example_panel.tscn  # 示例弹窗
│   └── example_item.tscn   # 示例卡片预制体
└── scripts/
    ├── app.gd              # 全局服务入口 (Autoload)
    ├── main.gd             # 启动引导脚本
    ├── core/               # Core 服务与基础组件
    │   └── mvvm/           # ViewModel / VMService / VMLabel / VMNodeActive / VMBinder
    ├── model/              # 用户与房间数据模型
    └── ui/                 # 加载面板与示例场景脚本
```
