# CCF Frontend GD

这是 `frontend` 的 Godot 4 GDScript 重构工程。原项目是 Cocos Creator 3.8.8 TypeScript 工程，两个工程彼此独立。

## 已迁移内容

- Cocos 的 `Main` 启动流程和原有六层 UI 结构
- Core 中的日志、事件、存储、资源、音频、定时器、多语言和 UI 服务
- `DataManager` 的用户模型和房间模型
- 加载进度面板、语言切换、提示消息和大厅基础交互
- 原项目已有的中英文资源内容

## 暂不迁移

`frontend/assets/NetWork`、`NetWorkMgr`、TSRPC 协议和登录请求暂时保留在原项目。大厅现在使用本地演示房间数据，创建、搜索和进入按钮只更新本地状态并提示通信模块尚未接入。

原仓库中的 `Hall*.ts` 只有 `.meta` 文件，没有可逐函数翻译的源码。因此大厅 UI 采用 Godot 控件重新实现，并把可替换的本地数据入口集中在 `scripts/ui/hall_manager.gd`。

## 主要文件对应关系

- `assets/Main.ts` 对应 `scripts/main.gd`
- `Core.ts` 对应 `scripts/app.gd`
- `Core/Scripts/Manager` 对应 `scripts/core` 下的服务脚本
- `Core/Scripts/Components` 对应 `component_base.gd`、`i18n_base.gd`、`i18n_label.gd`、`i18n_sprite.gd` 和 `loading_panel.gd`
- `Model/DataManager.ts` 对应 `scripts/model/data_manager.gd`
- `MainScene.ts` 和大厅组件对应 `scripts/ui` 下的大厅脚本
- `NetWork` 和 `NetWorkMgr` 暂不建立对应脚本

## 运行

使用 Godot 4 打开 `frontend_gd/project.godot`，或执行：

```bash
godot --path frontend_gd --editor
godot --headless --path frontend_gd --editor --quit
godot --headless --path frontend_gd --quit-after 1
```

## 目录

```text
frontend_gd/
├── project.godot
├── scenes/                 # Godot 场景
├── scripts/
│   ├── app.gd              # 全局服务入口
│   ├── main.gd             # 主场景入口
│   ├── core/               # Core 管理器和组件
│   ├── model/              # 用户与房间数据
│   └── ui/                 # 加载面板和大厅界面
└── locales/                # zh/en 本地化文件
```
