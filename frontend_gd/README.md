# CCF Frontend GD (Godot 4.8)

这是 `frontend`（Cocos Creator 3.8.8 TypeScript）的独立 Godot 4.8 GDScript 对齐实现工程。两个工程彼此独立，保持一致的核心分层架构、命名规范与示例功能体验。

## 已对齐能力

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

列表页始终使用本地数据。需要联机时，按[双人房间说明](../README.md)启动本地服务，再点「联机房间」。`RoomClient` 通过 WebSocket 使用 TSRPC 的 JSON 消息格式，支持查询、创建或加入、接收房间更新、退出和手动重连。返回示例页会断开连接。当前使用独立访客，不涉及微信登录。

资源实验室的「释放卡片场景缓存」只清除框架持有的场景引用。已显示的卡片会保留，再次点击会提示没有缓存。点击「异步实例化预制体」可重新加载。JSON 和文本由文件接口直接读取。

## 主要模块对应关系

| Cocos (`frontend/assets`) | Godot 4 (`frontend_gd`) |
| --- | --- |
| `Main.ts` | `scripts/main.gd` (`scenes/main.tscn`) |
| `Core.ts` | `scripts/app.gd` (Autoload `App`) |
| `Core/Scripts/Manager/*` | `scripts/core/*` (`ui_service.gd`, `resource_service.gd`, `bundle_service.gd`, `event_bus.gd`, `storage.gd`, `timer_service.gd`, `language_service.gd`, `audio_service.gd`, `logger.gd`, `crypto_service.gd`) |
| `Core/Scripts/Components/*` | `scripts/core/component_base.gd`, `i18n_base.gd`, `i18n_label.gd`, `i18n_sprite.gd`, `scripts/ui/loading_panel.gd` |
| `Core/Scripts/MVVM/*` | `scripts/core/mvvm/*` (`view_model.gd`, `vm_service.gd`, `vm_bind_base.gd`, `vm_label.gd`, `vm_node_active.gd`, `vm_binder.gd`) |
| `Model/DataManager.ts` | `scripts/model/data_manager.gd` |
| `Bundles/MainBundle/Scripts/MainScene.ts` | `scripts/ui/main_scene.gd` (`scenes/main_scene.tscn`) |
| `Bundles/ExampleBundle/Scripts/Example*.ts` | `scripts/ui/example_*.gd` (`scenes/example_*.tscn`) |
| `Bundles/ExampleBundle/Res/*` | `assets/example/*` 与 `locales/zh.json`, `locales/en.json` |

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
