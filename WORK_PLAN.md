# LinkFlow — 工作计划

> **基于**: LinkFlow-PRD v1.1 (2026-05-01) + doc/DESIGN.md v1.0 (2026-05-01)
> **生成日期**: 2026-04-22
> **修订日期**: 2026-05-01 (交叉审查修订，DESIGN.md 对齐)
> **项目**: macOS 系统级 URL 编排器
>
> **任务跟踪真实来源**: `feature_list.json`（41 个功能，状态：`passing`/`in_progress`/`not_started`/`blocked`）

---

## 一、项目总览

LinkFlow 是一个伪装为默认浏览器的 macOS 应用，通过拦截系统 URL 点击事件，根据用户规则将链接精准路由到指定浏览器及其 Profile。

**技术栈**: Swift 5.9+ / SwiftUI / AppKit / macOS 13.0+

---

## 二、文件结构

```
LinkFlow/
├── LinkFlow.xcodeproj
├── LinkFlow/
│   ├── App/
│   │   ├── LinkFlowApp.swift              # @main 入口, MenuBarExtra 注册
│   │   ├── AppDelegate.swift              # Apple Events 处理, URL 拦截
│   │   └── Info.plist                     # 浏览器注册声明
│   ├── Core/
│   │   ├── RouterEngine.swift             # 路由匹配引擎
│   │   ├── BrowserScanner.swift           # 浏览器自动探测
│   │   ├── ProfileParser.swift            # Chromium Profile 解析
│   │   ├── URLDispatcher.swift            # URL 分发执行器
│   │   └── DefaultBrowserManager.swift    # 默认浏览器状态管理
│   ├── Models/
│   │   ├── RoutingRule.swift              # 路由规则模型
│   │   ├── DetectedBrowser.swift          # 浏览器模型
│   │   ├── BrowserProfile.swift           # Profile 模型
│   │   ├── AppConfiguration.swift         # 全局配置模型
│   │   └── RecentURL.swift                # 最近记录模型
│   ├── Storage/
│   │   └── RuleStore.swift                # JSON 持久化 + 内存镜像
│   ├── Views/
│   │   ├── MenuBar/
│   │   │   ├── MenuBarView.swift          # Popover 内容
│   │   │   └── RecentURLRow.swift         # 最近 URL 行组件
│   │   ├── Settings/
│   │   │   ├── SettingsWindow.swift       # 配置窗口主体
│   │   │   ├── SidebarView.swift          # 侧边栏
│   │   │   ├── RuleListView.swift         # 规则列表
│   │   │   ├── RuleCardView.swift         # 单条规则卡片
│   │   │   ├── RuleEditorView.swift       # 规则编辑表单
│   │   │   ├── GeneralSettingsView.swift  # 通用设置页
│   │   │   └── AboutView.swift            # 关于页
│   │   └── Onboarding/
│   │       └── DefaultBrowserGuide.swift  # 默认浏览器引导
│   ├── DesignSystem/
│   │   ├── DesignTokens.swift             # 设计系统常量（间距/圆角/动画常量）
│   │   ├── ColorExtensions.swift         # 颜色扩展（Light/Dark Mode）
│   │   └── Typography.swift              # 字体层级（Title/Body/Caption/Mono）
│   └── Resources/
│       └── Assets.xcassets                # 图标资源（SF Symbols 渲染）
```

---

## 三、分阶段任务拆解

### Phase 1: 内核开发 (MVP) — 优先级 P0

**目标**: 完成最小可运行的 URL 拦截与分发功能

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 1.1 | 项目初始化 | `LinkFlow.xcodeproj` | 创建 Xcode 项目，配置 Swift 5.9+，添加 AppKit/SwiftUI 依赖，配置签名和 Hardened Runtime；**配置 `*.entitlements` 文件：关闭沙盒 (`com.apple.security.app-sandbox = NO`)、添加必要权限** | 可编译的空白 macOS 项目（非沙盒） |
| 1.2 | Info.plist 浏览器注册 | `Info.plist` | 配置 `CFBundleURLTypes` (http/https)、`CFBundleDocumentTypes` (public.html)、`LSMinimumSystemVersion: 13.0` | LinkFlow 出现在系统默认浏览器列表中 |
| 1.3 | LinkFlowApp 入口 + AppDelegate URL 拦截 | `LinkFlowApp.swift` + `AppDelegate.swift` | **`LinkFlowApp.swift`**: 使用 `@main` 标记，注册 `NSApplicationDelegateAdaptor` 桥接 AppDelegate，提供最小化窗口；**`AppDelegate.swift`**: 实现 `NSAppleEventManager` 注册 `kInternetEventClass`/`kAEGetURL`，实现 `handleGetURL` 方法 | 应用可启动并接收系统分发的 URL |
| 1.4 | URL 事件串行队列 | `AppDelegate.swift` | 使用 `DispatchQueue.serial` 或 `AsyncStream` 保证 URL 事件顺序处理，防止连续快速点击时丢失或乱序 | 高并发 URL 事件有序处理 |
| 1.5 | URL 解析 | `ParsedURL` (内嵌) | 使用 `URLComponents` 解析 URL，构造 `ParsedURL` 结构体，含 scheme/host/path/queryItems/fullDomain；对特殊字符（空格、中文、编码后的字符）做容错处理；**非 HTTP/HTTPS 协议（如 ftp://）直接走 Fallback，不进行规则匹配**；解析失败直接走 Fallback | 结构化的 URL 数据供匹配使用 |
| 1.6 | 数据模型定义 | `Models/` 全部 | 实现 `RoutingRule` (含 MatchMode)、`DetectedBrowser`、`BrowserProfile`、`AppConfiguration`、`RecentURL`、`FallbackConfig`、`RuleGroup` | 所有数据模型就绪，支持 Codable |
| 1.7 | RuleStore 持久化 | `RuleStore.swift` | JSON 文件存储到 `~/Library/Application Support/LinkFlow/rules.json`，原子写入，Memory-Mapped 读取，@Observable (macOS 14+) / Combine (macOS 13) 通知机制；**recentURLs 实现 FIFO 淘汰策略，限制可配置（默认 50 条，范围 10-200）**；matchedRuleName="__fallback__" 用于 Fallback 路由记录 | 规则可存储和加载，变更即时生效 |
| 1.8 | RouterEngine 匹配 | `RouterEngine.swift` | 按 priority 排序遍历规则，前缀匹配 + 正则匹配（使用 `try Regex(pattern)` 运行时构造，**不使用字面量语法**，预编译缓存）；matchedRuleName 记录命中的规则名或 "__fallback__"；匹配延迟 < 5ms | 匹配延迟 < 5ms |
| 1.9 | URLDispatcher 分发 | `URLDispatcher.swift` | **分发前通过 `FileManager.fileExists(atPath:)` 校验目标浏览器是否存在**，不存在则走 Fallback 并通知用户规则失效；Chromium 系通过 `Process()` + `/usr/bin/open` + `--args --profile-directory=` 参数分发；其他浏览器用 `NSWorkspace.shared.open` | 能打开目标浏览器含 Profile 参数，目标不存在时优雅降级 |
| 1.10 | Fallback 逻辑 | `RouterEngine` + `URLDispatcher` | 未匹配时走 Fallback，默认 Safari，支持用户配置；**启动时校验 Fallback 浏览器是否仍在系统中，若已卸载自动回退到 Safari，同时 Menu Bar 图标展示异常状态** | 未匹配 URL 有兜底处理，Fallback 不可用时自动降级 |
| 1.11 | 硬编码浏览器白名单 | `BrowserScanner` 早期版 | MVP 阶段先用 Bundle ID 硬编码白名单 (Chrome/Edge/Brave/Safari/Arc/Firefox) | 无需自动探测即可完成 MVP |
| 1.12 | 错误处理与边界条件 | 各 Core 模块 | 对照 PRD §5.1 的 8 个错误场景逐一实现：URL 解析失败→Fallback、非HTTP/HTTPS协议→Fallback、目标浏览器卸载→Fallback+通知、Fallback 不可用→Safari、Profile 目录删除→默认 Profile、正则语法错误→禁止保存、非默认浏览器→引导、连续快速点击→串行队列、权限撤销→重新检测 | 8 个错误场景全部有对应的防御逻辑 |

---

### Phase 2: 浏览器发现系统 — 优先级 P1

**目标**: 自动探测已安装浏览器，解析 Chromium 系 Profile

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 2.1 | 交集过滤扫描 | `BrowserScanner.swift` | 使用 `LSCopyApplicationURLsForURL` 对比 https scheme 和 public.html 两个列表取交集，过滤 LinkFlow 自身，提取 Bundle ID/名称/图标/路径 | 准确的浏览器列表 |
| 2.2 | Chromium Profile 解析 | `ProfileParser.swift` | 读取各浏览器 `Local State` JSON，解析 `profile.info_cache`，提取 id/name/isDefault/last_used；**容错处理：Local State 文件缺失或 JSON 格式异常时忽略无效 Profile，降级使用浏览器默认 Profile** | Chrome/Edge/Brave 多 Profile 支持 |
| 2.3 | Arc 特殊处理 | `URLDispatcher` | **基于 ARCHITECTURE.md §3.2**：Arc 优先通过 `NSAppleScript` / Apple Events 向当前 Arc 窗口的当前 Space 新建标签页；若 Arc 未运行则先拉起，等待恢复窗口后再注入标签页；只有脚本链路失败时才回退 `NSWorkspace.open` | Arc 正常工作 |
| 2.4 | 浏览器状态监听 | `DefaultBrowserManager.swift` | 监听系统默认浏览器变更（通过定时检测或通知），更新内存状态；**在 `applicationDidBecomeActive` 时重新调用 `isDefaultBrowser()` 检测，若权限被撤销则触发引导流程** | 应用状态与系统保持同步 |
| 2.5 | Login Item 注册 (开机自启) | `DefaultBrowserManager.swift` 或新建 `LaunchManager.swift` | 使用 `SMAppService.register()` (macOS 13+) 实现登录时自动启动，提供注册/注销 API 供 UI Toggle 调用 | 开机自启功能可用 |

---

### Phase 3: UI 构建 — 优先级 P1

**目标**: 完整的 Menu Bar + 配置窗口 UI

> **并行说明**: Phase 3 可与 Phase 2 并行开发。但任务 3.2.5 (规则编辑器) 中的浏览器/Profile 选择 Picker **软依赖** Phase 2 的 BrowserScanner 和 ProfileParser。在 Phase 2 未完成时，可先使用 Phase 1 的硬编码白名单数据。
>
> **设计系统前置**: 所有 UI 任务依赖 p3-301（DesignTokens），必须在开始任何 View 实现前先完成设计系统常量定义。

#### 3.0 设计系统（前置任务）

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 3.0.1 | 设计系统常量 | `DesignTokens.swift` | **基于 doc/DESIGN.md §5-§8**：间距基准 4px（space-1:4px ~ space-8:32px）、圆角层级（6/10/14/9999px）、阴影层级（card/popover/modal）、动画常量（80ms~350ms spring curves） | 统一的设计语言基础 |
| 3.0.2 | 颜色扩展 | `ColorExtensions.swift` | Light Mode（#F7F8F8 bg / #FF6B35 accent / #6366F1 secondary）+ Dark Mode（#0F1117 bg / #FF8F5A accent / #818CF8 secondary）；语义色（success/warning/error）；系统 Accent Color 跟随 | Dark Mode 全适配 |
| 3.0.3 | 字体层级 | `Typography.swift` | SF Pro 系统字体栈、Title(18px/600) / Body(14px/400) / Caption(12px/400) / Micro(11px/500) / Mono(12px/400) 层级 | 等宽字体用于 URL/正则展示 |

#### 3.1 Menu Bar 模块

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 3.1.1 | MenuBarExtra 入口 | `LinkFlowApp.swift` | 使用 `@main` + `MenuBarExtra` 注册，macOS 13 兼容 | Menu Bar 常驻图标 |
| 3.1.2 | MenuBarView Popover | `MenuBarView.swift` + `RecentURLRow.swift` | **基于 DESIGN.md §9.1**：320×~400px 动态高度；顶部应用名 + 全局拦截总开关 Toggle；最近 5 条路由记录（URL 等宽截断 + 命中规则名 + 目标浏览器）；点击记录重新打开 URL；"打开配置..." 和 "退出" 按钮 | 完整的 Popover 交互 |
| 3.1.3 | 图标状态管理 | `MenuBarView` | 活跃(实心橙色 AccentColor) / 暂停(描边灰色) / 异常(小红点: 非默认浏览器或 Fallback 不可用) 三种状态 | 图标随状态变化 |
| 3.1.4 | 默认浏览器引导卡片 | `MenuBarView` 内嵌 | **基于 DESIGN.md §9.1.1**：触发条件 `isDefaultBrowser == false` 时显示；橙色渐变背景 (#FFF7ED→#FFFBF5) + 橙色边框 (#FED7AA)；警告图标 + 标题 + 说明文字；"打开系统设置"(主按钮橙色) + "刷新状态"(次要按钮边框) | 新用户引导完成 |

#### 3.2 配置窗口模块

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 3.2.1 | NavigationSplitView 布局 | `SettingsWindow.swift` | **基于 DESIGN.md §9.2**：最小 800×600px，三栏布局 Sidebar(180px fixed) + RuleList(flex:1 min 300px) + Editor(280px fixed)；Notion Block 风格视觉 | 完整的分栏式配置界面 |
| 3.2.2 | 侧边栏 | `SidebarView.swift` | Logo(橙色方块 + "LinkFlow") + 导航项；激活态：左侧 3px 橙色竖条 + 浅紫背景(#EEF2FF)；分组间 1px 分隔线 + 分组标签 | 分组导航 |
| 3.2.3 | 规则卡片 | `RuleCardView.swift` | **基于 DESIGN.md §9.2.1**：bg-surface 纯白 + 1px border-subtle + shadow-card + radius-md(10px)；悬停边框变 accent-primary；选中背景 #FFFBF8；Mode Badge（前缀:蓝底 / 正则:黄底）；目标浏览器橙色 Chip；拖拽手柄/编辑/删除操作 | 规则卡片渲染 |
| 3.2.4 | 规则列表 + 拖拽 | `RuleListView.swift` | ForEach 渲染规则卡片，支持拖拽排序调整 priority，Inline Editing 展开；空状态居中插画 + "添加第一条规则" 引导 | 拖拽排序优先级 |
| 3.2.5 | 规则编辑器 | `RuleEditorView.swift` | **基于 DESIGN.md §9.2.2**：TextField(名称 max 50字符) + SegmentedPicker(前缀/正则) + TextField等宽(模式串实时校验) + 测试URL输入框(实时显示匹配结果) + Dropdown(浏览器软依赖Phase2) + Dropdown(Profile) + Dropdown(分组)；无效正则红色边框+错误提示；有效正则绿色边框+成功标识 | 完整编辑表单 |
| 3.2.6 | 正则实时验证 | `RuleEditorView` 内嵌 | 使用 `try Regex(pattern)` 实时校验语法，无效时红色边框 + 错误信息，提供"测试 URL"输入框即时反馈 | 用户配置正则时获得即时反馈 |
| 3.2.7 | 规则分组管理 (CRUD) | `SidebarView.swift` + `RuleStore.swift` | 支持规则分组的创建、重命名、删除、设置图标 (SF Symbol)；规则可在分组间移动 | 完整的分组管理功能 |
| 3.2.8 | 通用设置页 | `GeneralSettingsView.swift` | **基于 DESIGN.md §3-§4**：默认浏览器状态 + 引导按钮 / Fallback 浏览器 Picker / Fallback Profile Picker / 全局开关 Toggle / 开机自启 Toggle（调用 Phase 2.5 的 SMAppService API）/ 历史记录上限 Stepper(10-200 可配置) | 完整设置页 |
| 3.2.9 | 关于页 | `AboutView.swift` | 应用名、版本号、图标、简介 | 关于信息展示 |

#### 3.3 视觉一致性

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 3.3.1 | Notion 风格视觉统一 | 各 View | **基于 DESIGN.md §9-§10**：极细 1px 边框、内阴影、内凹纸张感、SF Symbols 单线描边(.symbolRenderingMode(.monochrome))、80ms ease-out hover 过渡、Focus 环替代 outline | 与 PRD 风格一致 |

---

### Phase 4: 性能优化与测试 — 优先级 P2

**目标**: 达到非功能性要求的性能指标，完整测试覆盖

| # | 任务 | 具体内容 | 目标 |
|---|---|---|---|
| 4.1 | UI 懒加载 | 配置窗口仅在打开时实例化，关闭时释放资源 | 降低内存占用 |
| 4.2 | 内存占用优化 | Instruments Allocations 验证 | Idle 内存 ≤ 30MB |
| 4.3 | 冷启动优化 | `os_signpost` 打点验证冷启动时间 | 冷启动 ≤ 50ms |
| 4.4 | 多浏览器共存测试 | Chrome + Edge + Safari + Arc + Firefox 同时安装场景 | 探测和分发均正确 |
| 4.5 | 特殊 URL 测试 | 空格、中文、编码字符、超长路径的 URL | 解析和分发均正确 |
| 4.6 | 快速点击压力测试 | 连续 100 次 URL 分发（验证 Phase 1.4 串行队列的正确性） | 无丢失、无卡顿 |
| 4.7 | 双架构测试 | Apple Silicon (M1-M4) + Intel Mac | 两平台验证 |
| 4.8 | 本地签名打包 | 使用本地 Development 签名 + Hardened Runtime | 本地可运行 |

---

### Phase 5: 人工回归测试 — 优先级 P1

**目标**: 人工手动验证核心功能链路，发现问题后手动录入 Bug

> **重要说明**: 此阶段为纯人工执行，不可自动化替代。阶段完成需人工确认所有检查项通过后，将阶段状态标记为 `passing` 方可进入 Phase 6 打包分发。

| # | 任务 | 具体内容 | 目标 |
|---|---|---|---|
| 5.1 | 核心链路冒烟测试 | 人工执行 SMK-01~SMK-05：首次启动引导 / 设为默认浏览器 / 前缀规则分发 / 正则规则分发 / Fallback 分发 | P0 级用例全部通过 |
| 5.2 | 配置管理功能测试 | 人工执行规则 CRUD、拖拽排序、Inline Editing、分组管理 | 配置功能正常 |
| 5.3 | Menu Bar 功能测试 | Popover 显示、图标三态、引导卡片、全局开关 | Menu Bar 交互正常 |
| 5.4 | 边界场景测试 | 人工触发浏览器卸载降级、快速连续点击、非默认浏览器场景 | 防御逻辑正常 |
| 5.5 | UI/UX 验收 | 人工对照 DESIGN.md 验收设计规范 | 视觉符合设计 |
| 5.6 | Bug 录入与修复 | 发现问题后手动录入 Bug，修复后重新验证 | 无阻塞性 Bug |
| 5.7 | 人工签署 | 确认所有 P0/P1 检查项通过，手动将阶段状态改为 passing | 阶段签署完成 |

---

## 四、依赖关系图

```
Phase 1 (P0) — 内核 MVP
├── 1.1  项目初始化 (含 Entitlements 配置)
├── 1.2  Info.plist 配置
├── 1.3  LinkFlowApp 入口 + AppDelegate URL 拦截 ──→ 1.4  URL 事件串行队列
│                                                         ↓
│                                                    1.5  URL 解析
├── 1.6  数据模型定义 ──→ 1.7 RuleStore (含 FIFO 可配置 + matchedRuleName="__fallback__") ──→ 1.8 RouterEngine ──→ 1.9 URLDispatcher (含 Arc AppleScript 链路)
├── 1.11 硬编码白名单 ──→ 1.10 Fallback 逻辑 (含可用性校验)
└── 1.12 错误处理与边界条件 (贯穿以上所有任务)
                                                       ↓
Phase 2 (P1) — 浏览器发现                  完成 Phase 1 后
├── 2.1 浏览器扫描 (替代 1.11)
├── 2.2 Profile 解析 (含容错)
├── 2.3 Arc AppleScript 链路 (NSAppleScript 当前 Space 新建标签页 + 回退机制)
├── 2.4 浏览器状态监听 (含 applicationDidBecomeActive 检测)
└── 2.5 Login Item 注册 (开机自启)
                                                       ↓
Phase 3 (P1) — UI 构建             完成 Phase 1 后可与 Phase 2 并行
│
├── 3.0.x 设计系统（前置，所有 UI 任务依赖此基础）
│   ├── 3.0.1 DesignTokens（间距/圆角/阴影/动画常量）
│   ├── 3.0.2 ColorExtensions（Light/Dark Mode 语义色）
│   └── 3.0.3 Typography（字体层级 + 等宽字体）
│
├── 3.1.x MenuBarExtra ──→ Popover ──→ 图标状态
│         └── 3.1.4 默认浏览器引导卡片
├── 3.2.x 配置窗口布局 ──→ 侧边栏 ──→ 规则卡片/列表/编辑器
│         ├── 3.2.5 规则编辑器 ← 软依赖 Phase 2 (浏览器/Profile Picker)
│         └── 3.2.7 规则分组 CRUD
├── 3.2.8 通用设置页 ← 软依赖 Phase 2.5 (开机自启 API)
├── 3.2.9 关于页
└── 3.3.x Notion 风格视觉统一
         ↓
Phase 4 (P2) — 性能与测试                完成 Phase 2 + 3 后
├── 4.1-4.3 性能优化
└── 4.4-4.8 测试 + 本地签名打包
         ↓
Phase 5 (P1) — 人工回归测试            完成 Phase 4 后
├── 5.1 核心链路冒烟测试 (SMK-01~05)
├── 5.2 配置管理功能测试
├── 5.3 Menu Bar 功能测试
├── 5.4 边界场景测试
├── 5.5 UI/UX 验收
├── 5.6 Bug 录入与修复
└── 5.7 人工签署 → passing 后进入 Phase 6
         ↓
Phase 6 (P2) — 打包分发                  完成 Phase 5 后
└── 6.1 DMG 打包
```

---

## 五、优先级矩阵

| 优先级 | 阶段 | 任务 | 说明 |
|---|---|---|---|
| **P0** | Phase 1 | 所有任务 | MVP 核心链路，无则无法运行 |
| **P1** | Phase 2 | 所有任务 | 提升可用性，自动探测替代硬编码 |
| **P1** | Phase 3 | 所有任务 | 完整产品体验的必备 UI |
| **P1** | Phase 5 | 所有任务 | 人工回归测试，必须人工签署 |
| **P2** | Phase 4 | 所有任务 | 质量保障和打包准备 |
| **P2** | Phase 6 | 所有任务 | 最终打包分发 |

---

## 六、技术决策点

| # | 决策项 | 选项 | 选择 | 理由 |
|---|---|---|---|---|
| 1 | 架构模式 | MVVM vs TCA | **MVVM** | SwiftUI 原生，数据流简单，无需引入 TCA 复杂度 |
| 2 | 正则引擎 | NSRegularExpression vs Swift Regex | **Swift Regex** (运行时 `try Regex(pattern)`) | O(n) 复杂度保证，防御 ReDoS；**注意：使用运行时构造 `try Regex(pattern)`，不使用字面量语法 `/pattern/`，确保 macOS 13 兼容** |
| 3 | 数据存储 | SQLite vs JSON 文件 | **JSON 文件** | PRD 明确要求扁平化 JSON，符合轻量级定位 |
| 4 | 状态管理 | @Published vs @Observable | **@Observable** (macOS 14+) + **Combine** (macOS 13 兼容) | 追随 Apple 最新方向，同时保持最低支持版本兼容 |
| 5 | 窗口 vs MenuBarExtra | 两者都要 | **MenuBarExtra + 独立配置窗口** | MenuBarExtra 是主入口，配置窗口提供完整功能 |
| 6 | URL 分发 | 混合策略 | **Chromium→Process CLI / Arc→AppleScript 优先+NSWorkspace 回退 / 其他→NSWorkspace** | Arc 目标复用当前 Space 新建标签页；Profile 参数仅 Chromium CLI 可传递 |
| 7 | Arc 分发链路 | AppleScript 优先 | **NSAppleScript 新建当前 Space 标签页 → 回退 NSWorkspace** | 优先注入当前 Arc 窗口的当前 Space 新建标签页；冷启动时先拉起再注入；脚本失败时回退 |

---

## 七、验收标准检查清单

基于 PRD v1.1 + doc/DESIGN.md:

### 功能性验收

- [ ] LinkFlow 可在 macOS 系统设置中被选为默认浏览器
- [ ] 外部应用 (邮件/Slack/微信) 中点击链接可被 LinkFlow 正确拦截
- [ ] 前缀匹配和正则匹配均可正确路由 URL
- [ ] 正则匹配命中的规则名记录在 matchedRuleName，Fallback 路由记录为 "__fallback__"
- [ ] 自动探测系统中所有已安装的浏览器 (排除非浏览器应用)
- [ ] 正确解析 Chrome/Edge/Brave 的多 Profile 并支持指定 Profile 打开
- [ ] Arc 浏览器在已运行时可把 URL 打开到当前 Space 的新标签页
- [ ] Arc 浏览器在未运行时可被拉起，并在恢复后的现有窗口中新增标签页打开 URL
- [ ] Arc 脚本链路失败时回退 NSWorkspace.open
- [ ] Fallback 逻辑在无规则匹配时正确执行
- [ ] Fallback 浏览器被卸载时自动回退到 Safari，同时 Menu Bar 图标展示异常状态
- [ ] 浏览器卸载降级通知：异常状态通过 MenuBar 图标旁小红点指示，同时在配置窗口顶部显示横幅提示受影响的规则列表（参考 SMK-09）
- [ ] 连续快速 URL 点击通过串行队列保证顺序分发，无丢失
- [ ] Menu Bar Popover 显示最近路由记录并支持重新打开
- [ ] 配置窗口支持规则的增删改查、拖拽排序和 Inline Editing
- [ ] 规则分组支持创建、重命名、删除
- [ ] 规则编辑中正则表达式实时校验并提供测试功能
- [ ] 配置修改即时生效，无需重启应用
- [ ] 开机自启功能可用 (SMAppService)
- [ ] 最近路由历史上限可配置（范围 10-200，默认 50）

### UI/UX 验收（基于 DESIGN.md）

- [ ] MenuBar Popover 尺寸 320×~400px（最小 360px 高度），动态高度
- [ ] Popover 显示默认浏览器引导卡片（非默认时，橙色渐变背景 + 边框）
- [ ] 图标三态：活跃(实心橙色) / 暂停(描边灰色) / 异常(小红点)
- [ ] Settings 窗口最小 800×600px，三栏布局 Sidebar(180px) + RuleList(flex) + Editor(280px)
- [ ] 规则卡片 Notion Block 风格：bg-surface + 1px border + shadow-card + radius-md
- [ ] 规则卡片悬停边框变为 accent-primary，选中背景 #FFFBF8
- [ ] Mode Badge：前缀(蓝底 #EEF2FF + #6366F1) / 正则(黄底 #FEF3C7 + #D97706)
- [ ] 目标浏览器 Chip：橙色背景 #FFF4ED + #FF6B35
- [ ] 所有 View 支持 Dark Mode，动画 80ms~350ms spring curves
- [ ] SF Symbols 使用 .symbolRenderingMode(.monochrome)

### 非功能性验收

- [ ] Idle CPU 占用 0%，内存 ≤ 30MB
- [ ] 冷启动 ≤ 50ms
- [ ] 连续快速 100 次 URL 分发无丢失
- [ ] 匹配延迟 < 5ms

---

## 八、工作量估算

| 阶段 | 核心文件数 | 主要复杂度 |
|---|---|---|
| Phase 1 | 约 10 个核心文件 | URL 拦截机制 + 路由匹配算法 + 错误处理 |
| Phase 2 | 约 4 个文件 | Launch Services API + JSON 解析 + SMAppService |
| Phase 3 | 约 16 个视图文件 | 设计系统(3) + MenuBar(4) + Settings(9) |
| Phase 4 | 测试脚本 | 性能调优 + 自动化测试 |
| Phase 5 | 人工执行 | 人工回归测试 + Bug 录入 |
| Phase 6 | 1 个打包脚本 | DMG 打包 |

**建议实施顺序**: Phase 1 完整完成后 → Phase 2 + Phase 3 可并行开发（注意软依赖） → Phase 4 → Phase 5（人工签署） → Phase 6

**设计系统文件清单**（基于 doc/DESIGN.md）:
```
DesignSystem/
├── DesignTokens.swift    # 间距/圆角/阴影/动画常量
├── ColorExtensions.swift # Light/Dark Mode 语义色
└── Typography.swift      # 字体层级 + 等宽字体
```
