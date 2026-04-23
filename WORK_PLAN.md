# LinkFlow — 工作计划

> **基于**: LinkFlow-PRD v1.0 (2026-04-22)
> **生成日期**: 2026-04-22
> **修订日期**: 2026-04-22 (交叉审查修订)
> **项目**: macOS 系统级 URL 编排器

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
│   │   ├── DesignTokens.swift             # 设计系统常量
│   │   └── ColorExtensions.swift         # 颜色扩展 (Dark Mode)
│   └── Resources/
│       └── Assets.xcassets                # 图标资源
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
| 1.5 | URL 解析 | `ParsedURL` (内嵌) | 使用 `URLComponents` 解析 URL，构造 `ParsedURL` 结构体，含 scheme/host/path/queryItems/fullDomain；对特殊字符（空格、中文、编码后的字符）做容错处理；解析失败直接走 Fallback | 结构化的 URL 数据供匹配使用 |
| 1.6 | 数据模型定义 | `Models/` 全部 | 实现 `RoutingRule` (含 MatchMode)、`DetectedBrowser`、`BrowserProfile`、`AppConfiguration`、`RecentURL`、`FallbackConfig`、`RuleGroup` | 所有数据模型就绪，支持 Codable |
| 1.7 | RuleStore 持久化 | `RuleStore.swift` | JSON 文件存储到 `~/Library/Application Support/LinkFlow/rules.json`，原子写入，Memory-Mapped 读取，@Observable (macOS 14+) / Combine (macOS 13) 通知机制；**`recentURLs` 实现 FIFO 淘汰策略，最多保存 50 条** | 规则可存储和加载，变更即时生效 |
| 1.8 | RouterEngine 匹配 | `RouterEngine.swift` | 按 priority 排序遍历规则，前缀匹配 + 正则匹配（使用 `try Regex(pattern)` 运行时构造，**不使用字面量语法**，预编译缓存），输出 (DetectedBrowser, BrowserProfile?) 或 Fallback | 匹配延迟 < 5ms |
| 1.9 | URLDispatcher 分发 | `URLDispatcher.swift` | **分发前通过 `FileManager.fileExists(atPath:)` 校验目标浏览器是否存在**，不存在则走 Fallback 并通知用户规则失效；Chromium 系通过 `Process()` + `/usr/bin/open` + `--args --profile-directory=` 参数分发；其他浏览器用 `NSWorkspace.shared.open` | 能打开目标浏览器含 Profile 参数，目标不存在时优雅降级 |
| 1.10 | Fallback 逻辑 | `RouterEngine` + `URLDispatcher` | 未匹配时走 Fallback，默认 Safari，支持用户配置；**启动时校验 Fallback 浏览器是否仍在系统中，若已卸载自动回退到 Safari，同时 Menu Bar 图标展示异常状态** | 未匹配 URL 有兜底处理，Fallback 不可用时自动降级 |
| 1.11 | 硬编码浏览器白名单 | `BrowserScanner` 早期版 | MVP 阶段先用 Bundle ID 硬编码白名单 (Chrome/Edge/Brave/Safari/Arc/Firefox) | 无需自动探测即可完成 MVP |
| 1.12 | 错误处理与边界条件 | 各 Core 模块 | 对照 PRD Section 5.1 的 8 个错误场景逐一实现：URL 解析失败→Fallback、目标浏览器卸载→Fallback+通知、Fallback 不可用→Safari、Profile 目录删除→默认 Profile、正则语法错误→禁止保存、非默认浏览器→引导、连续快速点击→串行队列、权限撤销→重新检测 | 8 个错误场景全部有对应的防御逻辑 |

---

### Phase 2: 浏览器发现系统 — 优先级 P1

**目标**: 自动探测已安装浏览器，解析 Chromium 系 Profile

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 2.1 | 交集过滤扫描 | `BrowserScanner.swift` | 使用 `LSCopyApplicationURLsForURL` 对比 https scheme 和 public.html 两个列表取交集，过滤 LinkFlow 自身，提取 Bundle ID/名称/图标/路径 | 准确的浏览器列表 |
| 2.2 | Chromium Profile 解析 | `ProfileParser.swift` | 读取各浏览器 `Local State` JSON，解析 `profile.info_cache`，提取 id/name/isDefault/last_used；**容错处理：Local State 文件缺失或 JSON 格式异常时忽略无效 Profile，降级使用浏览器默认 Profile** | Chrome/Edge/Brave 多 Profile 支持 |
| 2.3 | Arc 特殊处理 | `URLDispatcher` | Arc 直接通过 Bundle ID (`company.thebrowser.Browser`) 转发，不解析 Profile | Arc 正常工作 |
| 2.4 | 浏览器状态监听 | `DefaultBrowserManager.swift` | 监听系统默认浏览器变更（通过定时检测或通知），更新内存状态；**在 `applicationDidBecomeActive` 时重新调用 `isDefaultBrowser()` 检测，若权限被撤销则触发引导流程** | 应用状态与系统保持同步 |
| 2.5 | Login Item 注册 (开机自启) | `DefaultBrowserManager.swift` 或新建 `LaunchManager.swift` | 使用 `SMAppService.register()` (macOS 13+) 实现登录时自动启动，提供注册/注销 API 供 UI Toggle 调用 | 开机自启功能可用 |

---

### Phase 3: UI 构建 — 优先级 P1

**目标**: 完整的 Menu Bar + 配置窗口 UI

> **并行说明**: Phase 3 可与 Phase 2 并行开发。但任务 3.2.5 (规则编辑器) 中的浏览器/Profile 选择 Picker **软依赖** Phase 2 的 BrowserScanner 和 ProfileParser。在 Phase 2 未完成时，可先使用 Phase 1 的硬编码白名单数据。

#### 3.1 Menu Bar 模块

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 3.1.1 | MenuBarExtra 入口 | `LinkFlowApp.swift` | 使用 `@main` + `MenuBarExtra` 注册，macOS 13 兼容 | Menu Bar 常驻图标 |
| 3.1.2 | MenuBarView Popover | `MenuBarView.swift` + `RecentURLRow.swift` | 顶部应用名 + 总开关 Toggle；最近 5 条拦截记录（缩略 URL + 命中规则/Fallback + 目标浏览器）；点击记录重新打开 URL；"打开配置..." 和 "退出" 按钮 | 完整的 Popover 交互 |
| 3.1.3 | 图标状态管理 | `MenuBarView` | 活跃(实心+AccentColor) / 暂停(描边灰色) / 异常(小红点: 非默认浏览器或 Fallback 不可用) 三种状态 | 图标随状态变化 |

#### 3.2 配置窗口模块

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 3.2.1 | NavigationSplitView 布局 | `SettingsWindow.swift` | 三栏布局，侧边栏 + 详情区，NavigationSplitView | 完整的分栏式配置界面 |
| 3.2.2 | 侧边栏 | `SidebarView.swift` | 全部规则 / 自定义分组(可扩展) / 通用设置 / 关于 | 分组导航 |
| 3.2.3 | 规则卡片 | `RuleCardView.swift` | Notion Block 风格卡片，显示规则名/匹配模式/模式串/目标浏览器，右侧启用 Toggle | 规则卡片渲染 |
| 3.2.4 | 规则列表 + 拖拽 | `RuleListView.swift` | ForEach 渲染规则卡片，支持拖拽排序调整 priority，Inline Editing 展开 | 拖拽排序优先级 |
| 3.2.5 | 规则编辑器 | `RuleEditorView.swift` | TextField(名称)、SegmentedPicker(前缀/正则)、TextField(模式串)、Dropdown(浏览器, **软依赖 Phase 2**)、Dropdown(Profile)、Dropdown(分组) | 完整编辑表单 |
| 3.2.6 | 正则实时验证 | `RuleEditorView` 内嵌 | 使用 `try Regex(pattern)` 实时校验语法，无效时红色边框 + 错误信息，提供"测试 URL"输入框即时反馈 | 用户配置正则时获得即时反馈 |
| 3.2.7 | 规则分组管理 (CRUD) | `SidebarView.swift` + `RuleStore.swift` | 支持规则分组的创建、重命名、删除、设置图标 (SF Symbol)；规则可在分组间移动 | 完整的分组管理功能 |
| 3.2.8 | 通用设置页 | `GeneralSettingsView.swift` | 默认浏览器状态 + 引导按钮 / Fallback 浏览器 Picker / Fallback Profile Picker / 全局开关 Toggle / 开机自启 Toggle (**调用 Phase 2.5 的 SMAppService API**) / 历史记录上限 Stepper | 完整设置页 |
| 3.2.9 | 关于页 | `AboutView.swift` | 应用名、版本号、图标、简介 | 关于信息展示 |

#### 3.3 引导与设计系统

| # | 任务 | 文件 | 具体内容 | 产出 |
|---|---|---|---|---|
| 3.3.1 | 设计系统常量 | `DesignTokens.swift` + `ColorExtensions.swift` | 间距(spacingXS~XL)、圆角(cornerRadius/cornerRadiusLG)、边框宽度、动画常量；系统 Accent Color 跟随；Dark Mode 全适配 | 统一的设计语言 |
| 3.3.2 | 默认浏览器引导 | `DefaultBrowserGuide.swift` | 启动检测非默认状态 → 显示引导卡片 → NSAlert 预确认 → 跳转系统设置 deep link (`x-apple.systempreferences:com.apple.Desktop-Settings.extension`) | 新用户引导流程 |
| 3.3.3 | Notion 风格视觉 | 各 View | 极细 1px 边框、内阴影、内凹纸张感、SF Symbols 单线描边 | 与 PRD 风格一致 |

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
| 4.8 | Notarization 公证 | 创建公证脚本，提交 Apple 公证服务（需 Hardened Runtime） | 应用可分发安装 |
| 4.9 | DMG 打包 | 创建 DMG 安装包 | 可分发的最终产物 |

---

## 四、依赖关系图

```
Phase 1 (P0) — 内核 MVP
├── 1.1  项目初始化 (含 Entitlements 配置)
├── 1.2  Info.plist 配置
├── 1.3  LinkFlowApp 入口 + AppDelegate URL 拦截 ──→ 1.4  URL 事件串行队列
│                                                         ↓
│                                                    1.5  URL 解析
├── 1.6  数据模型定义 ──→ 1.7 RuleStore (含 FIFO) ──→ 1.8 RouterEngine ──→ 1.9 URLDispatcher
├── 1.11 硬编码白名单 ──→ 1.10 Fallback 逻辑 (含可用性校验)
└── 1.12 错误处理与边界条件 (贯穿以上所有任务)
                                                       ↓
Phase 2 (P1) — 浏览器发现                             完成 Phase 1 后
├── 2.1 浏览器扫描 (替代 1.11)
├── 2.2 Profile 解析 (含容错)
├── 2.3 Arc 特殊处理
├── 2.4 浏览器状态监听 (含 applicationDidBecomeActive 检测)
└── 2.5 Login Item 注册 (开机自启)
         ↓
Phase 3 (P1) — UI 构建                  完成 Phase 1 后可与 Phase 2 并行
├── 3.1.x MenuBarExtra ──→ Popover ──→ 图标状态
├── 3.2.x 配置窗口布局 ──→ 侧边栏 ──→ 规则卡片/列表/编辑器
│         ├── 3.2.5 规则编辑器 ← 软依赖 Phase 2 (浏览器/Profile Picker)
│         └── 3.2.7 规则分组 CRUD
├── 3.2.8 通用设置页 ← 软依赖 Phase 2.5 (开机自启 API)
├── 3.2.9 关于页
└── 3.3.x 设计系统 ──→ 引导流程 ──→ Notion 视觉
         ↓
Phase 4 (P2) — 性能与测试                完成 Phase 2 + 3 后
├── 4.1-4.3 性能优化
└── 4.4-4.9 测试 + 公证 + 打包分发
```

---

## 五、优先级矩阵

| 优先级 | 阶段 | 任务 | 说明 |
|---|---|---|---|
| **P0** | Phase 1 | 所有任务 | MVP 核心链路，无则无法运行 |
| **P1** | Phase 2 | 所有任务 | 提升可用性，自动探测替代硬编码 |
| **P1** | Phase 3 | 所有任务 | 完整产品体验的必备 UI |
| **P2** | Phase 4 | 所有任务 | 质量保障和分发准备 |

---

## 六、技术决策点

| # | 决策项 | 选项 | 选择 | 理由 |
|---|---|---|---|---|
| 1 | 架构模式 | MVVM vs TCA | **MVVM** | SwiftUI 原生，数据流简单，无需引入 TCA 复杂度 |
| 2 | 正则引擎 | NSRegularExpression vs Swift Regex | **Swift Regex** (运行时 `try Regex(pattern)`) | O(n) 复杂度保证，防御 ReDoS；**注意：使用运行时构造 `try Regex(pattern)`，不使用字面量语法 `/pattern/`，确保 macOS 13 兼容** |
| 3 | 数据存储 | SQLite vs JSON 文件 | **JSON 文件** | PRD 明确要求扁平化 JSON，符合轻量级定位 |
| 4 | 状态管理 | @Published vs @Observable | **@Observable** (macOS 14+) + **Combine** (macOS 13 兼容) | 追随 Apple 最新方向，同时保持最低支持版本兼容 |
| 5 | 窗口 vs MenuBarExtra | 两者都要 | **MenuBarExtra + 独立配置窗口** | MenuBarExtra 是主入口，配置窗口提供完整功能 |
| 6 | 分发架构 | 单一方式 vs 混合策略 | **混合策略 — Chromium 系用 `Process` + CLI 参数，其他浏览器用 `NSWorkspace`** | Chromium 原生支持 `--profile-directory=`，必须通过 CLI 参数传递；非 Chromium 浏览器用 NSWorkspace 更可靠 |
| 7 | Profile 参数传递 | Chrome CLI 参数 vs LSSharedFileList | **CLI 参数** | Chromium 原生支持 `--profile-directory=`，无需 Hack |

---

## 七、验收标准检查清单

基于 PRD Section 8:

- [ ] LinkFlow 可在 macOS 系统设置中被选为默认浏览器
- [ ] 外部应用 (邮件/Slack/微信) 中点击链接可被 LinkFlow 正确拦截
- [ ] 前缀匹配和正则匹配均可正确路由 URL
- [ ] 自动探测系统中所有已安装的浏览器 (排除非浏览器应用)
- [ ] 正确解析 Chrome/Edge/Brave 的多 Profile 并支持指定 Profile 打开
- [ ] Arc 浏览器可正常接收转发的 URL
- [ ] Fallback 逻辑在无规则匹配时正确执行
- [ ] Fallback 浏览器被卸载时自动回退到 Safari
- [ ] 目标浏览器被卸载时走 Fallback 并通知用户
- [ ] 连续快速 URL 点击通过串行队列保证顺序分发
- [ ] Menu Bar Popover 显示最近拦截历史并支持重新打开
- [ ] 配置窗口支持规则的增删改查、拖拽排序和 Inline Editing
- [ ] 规则分组支持创建、重命名、删除
- [ ] 规则编辑中正则表达式实时校验并提供测试功能
- [ ] 配置修改即时生效，无需重启应用
- [ ] 开机自启功能可用 (SMAppService)
- [ ] Dark Mode 全面适配
- [ ] Idle CPU 占用 0%，内存 ≤ 30MB
- [ ] 连续快速 100 次 URL 分发无丢失

---

## 八、工作量估算

| 阶段 | 核心文件数 | 主要复杂度 |
|---|---|---|
| Phase 1 | 约 10 个核心文件 | URL 拦截机制 + 路由匹配算法 + 错误处理 |
| Phase 2 | 约 4 个文件 | Launch Services API + JSON 解析 + SMAppService |
| Phase 3 | 约 13 个视图文件 | SwiftUI NavigationSplitView + 拖拽 + 分组 CRUD |
| Phase 4 | 测试 + 打包脚本 | 性能调优 + 公证流程 |

**建议实施顺序**: Phase 1 完整完成后 → Phase 2 + Phase 3 可并行开发（注意软依赖） → Phase 4 收尾
