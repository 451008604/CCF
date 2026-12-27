# CCF Frontend

基于 Cocos Creator 3.8.8 开发的游戏前端项目，采用 TypeScript 开发，实现了完整的游戏框架设计。

## 回归检查

在仓库根目录运行 `node frontend/check.cjs` 检查预制体和语言包。使用 `bash tools/check-cocos.sh` 构建网页版并验证示例交互。详见[项目说明](../README.md)。

## 项目结构

```
frontend/
├── assets/                # 项目资源目录
│   ├── Bundles/          # 游戏资源包
│   │   ├── MainBundle/   # 主要游戏场景资源
│   │   └── ExampleBundle/  # 框架用法示例
│   ├── Core/             # 核心框架代码
│   │   └── Scripts/      # 框架脚本
│   ├── Model/            # 数据模型
│   └── NetWork/          # 网络通信模块
├── settings/             # 项目配置
└── package.json         # 项目依赖配置
```

## 核心功能模块

项目采用管理器模式设计，主要包含以下核心模块：

### 框架核心 (Core)

- **日志管理器 (LogMgr)**: 统一的日志管理
- **分包管理器 (BundleMgr)**: 处理游戏资源分包加载
- **存储管理器 (StorageMgr)**: 本地数据存储
- **资源管理器 (ResMgr)**: 游戏资源加载和管理
- **音频管理器 (AudioMgr)**: 音效和背景音乐管理
- **事件管理器 (EventMgr)**: 全局事件系统
- **定时器管理器 (TimerMgr)**: 定时任务管理
- **多语言管理器 (LangMgr)**: 国际化支持
- **UI管理器 (UIMgr)**: 场景和弹窗管理
- **网络管理器 (NetWorkMgr)**: 网络通信管理
- **MVVM 管理器 (VMMgr / Core/Scripts/MVVM)**: 支持多语言联动的响应式数据绑定（`ViewModel`、`app.vm`、`VMLabel`、`VMNodeActive`、`VMBinder`）

### 数据管理 (Model)

数据管理器维护了游戏的核心数据模型，包括：

- **房间模型 (RoomModel)**
  - 房间ID
  - 房间状态
  - 用户列表
  - 当前回合
  - 玩家数量等

- **用户模型 (UserModel)**
  - 用户ID
  - 会话标识
  - 用户信息
  - 游戏数据等

### 网络通信

- 使用 TSRPC 实现前后端通信
- 支持房间系统
- 实现了用户认证系统

## 框架用法示例

`assets/Bundles/ExampleBundle` 提供了完整的框架能力示例（全部使用 Cocos `internal` 内置 UI 资源，不依赖外部美术素材）：

- **主示例页 (`ExampleScene`)**：演示 `ComponentBase` 生命周期与事件自动清理、`UIMgr`（多场景切换、弹窗、TOP/CENTER/BOTTOM 多位置提示）、`ResMgr` 异步加载列表项（带竞态保护）、`EventMgr` 跨组件事件、`LangMgr` 多语言切换、`LogMgr` 分级日志、以及 `NetWorkMgr`（TSRPC `RoomList` / `RoomUpdate` 及无服务端回退）。
- **异步资源与能力实验室 (`ExampleSubScene`)**：演示 `ResMgr`（`GetJson`、`GetText`、`loadResDir`、`GetPrefabNode`、`releaseRes`）、**模拟 5 秒远程异步加载挂载（含重复点击竞态丢弃与 2 秒销毁宿主节点的过期挂载拦截）**、`BundleMgr`（`getBundle` 分包进度）、`StorageMgr`（AES 加密本地存储与清除）、`TimerMgr`（倒计时与取消）、`Crypt`（AES / MD5 加解密）、`AudioMgr`（音乐/音效音量持久化）以及多语言切换。
- **MVVM 多语言联动页 (`ExampleMVVMScene`)**：演示 `ViewModel`、`app.vm` 命名注册与晚绑定、`VMLabel`（多语言模板 `{field}` + `{@i18nKey}` 嵌套翻译）、`VMNodeActive`（条件显隐）、`VMBinder`（代码式绑定）以及中英切换实时驱动全页面 UI。
- **示例弹窗 (`ExamplePanel`)**：演示 `btn_close` 自动绑定关闭、通过 `EventMgr` 回传数据，以及弹窗打开状态下直接切换场景自动清理弹窗层。

入口：运行后在主场景点击「进入示例」按钮即可进入示例场景。

## 技术栈

- Cocos Creator 3.8.8
- TypeScript
- TSRPC (网络通信)
- Crypto-ES (加密库)

## 开发环境设置

1. 安装依赖：
```bash
npm install
```

2. 在 Cocos Creator 中打开项目

## 主要功能

- 完整的游戏框架结构
- 多人在线对战支持
- 资源动态加载
- 国际化支持
- 完整的房间系统
- 用户认证和数据同步

## 项目特点

1. **模块化设计**
   - 采用管理器模式，各功能模块独立
   - 清晰的代码结构和职责划分

2. **可扩展性**
   - 支持动态资源加载
   - 灵活的事件系统
   - 易于添加新功能

3. **性能优化**
   - 资源分包加载
   - 统一的资源管理
   - 内存优化

4. **开发便利**
   - 完整的日志系统
   - 统一的错误处理
   - 便捷的调试工具