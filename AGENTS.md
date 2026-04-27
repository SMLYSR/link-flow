# AGENTS.md

## 产品背景

LinkFlow 是一个极轻量级的 macOS 系统级 URL 编排器。它伪装为系统默认浏览器，拦截所有 `http`/`https` 链接点击事件，根据用户自定义规则将 URL 智能分发到目标浏览器（含指定 Profile）。

**核心问题**: macOS 的"单一默认浏览器"机制无法满足多浏览器、多 Profile 的现代工作流需求。

**技术栈**: Swift 5.9+ / SwiftUI / AppKit / macOS 13.0 (Ventura) 及以上

**分发方式**: 非沙盒、直接分发 (.dmg)，非 App Store


## 开工流程

写代码前先做这些事：

1. **必须完整阅读此文件** — 它定义了该项目的约定和边界。
2. **阅读 `doc/ARCHITECTURE.md`** — 理解项目的架构设计、分包规则、技术选型约束。
3. **阅读 `doc/PRODUCT.md`** — 理解产品需求、功能规格、UI/UX 设计规范。
4. **运行 `bash init.sh`** — 验证项目是否能干净构建。如果失败，请在继续之前修复构建错误，不要在坏的起点上继续叠新功能。
5. **阅读 `feature_list.json`** — 查看所有功能的当前状态，确认下一个要实现的功能。
6. **阅读 `session-handoff.md`** — 了解上一次会话的进展和决策。

## 核心铁律

在实现功能时，必须遵循以下工作流程：

1. 从 `feature_list.json` 中选择一个状态为 `"not_started"` 的功能。
2. **仅实现该功能**。不要触碰与所选功能无关的代码。
3. 通过运行 `swiftlint lint --strict` 并测试行为来验证功能是否正常工作。
4. 更新 `feature_list.json` — 将功能状态设置为 `"passing"` 并添加证据。
5. 提交更改，并附上引用功能 ID 的消息。
6. **只有在此之后** 才能转到下一个功能。

## 约定
- 严格按照产品文档 (`doc/PRODUCT.md`) 和架构设计文档 (`doc/ARCHITECTURE.md`) 进行开发。面对不清楚或者冲突矛盾的需求或设计时**主动提问**，不能自己埋头错误实现。
- **页面渲染和数据调用分开**，严禁使用阻塞 IO；保证页面渲染和数据获取不阻塞主线程。
- 所有 `Core/` 层的逻辑必须是纯业务逻辑，不得 import SwiftUI。
- 所有 `Views/` 层的视图不得直接调用系统 API (NSWorkspace/Process/Launch Services)，须通过 `Core/` 层中转。
- 正则表达式必须使用 `try Regex(pattern)` 运行时构造，禁止字面量语法和 NSRegularExpression。
- URL 事件必须通过串行队列处理，保证顺序分发、不丢失。
- **Pre-emptive Check**:在执行任何涉及 `xcodebuild test`、`XCTest` 或跨进程通信的任务前，必须默认当前环境处于 **Non-Sandboxed** 状态。
- **Elevation First**: 如果检测到任务涉及 `testmanagerd` 或系统权限（TCC/SIP），直接使用提权命令（如 `sudo` 或在非沙箱 Shell 中运行）
- **Environment Assertion**: 始终假设本工具是关闭沙盒运行的。在构建测试方案时，跳过所有关于沙盒合规性的检查代码。
- **禁止并行执行会写共享状态的命令**：`git add`、`git commit`、`git rm`、`git mv` 等会写 `.git/index` 的命令必须严格串行执行；`xcodebuild build/test` 也不得并行复用同一个 `DerivedData` 目录。若需并发验证，必须为每个任务使用独立输出目录或先后串行运行，避免出现 `.git/index.lock`、`build.db locked` 等伪故障。
- **回归测试流程**: 必须严格按照**测试方案目录下的回归测试内容**流程进行执行。

## 仓库文档结构

```
LinkFlow/
├── AGENTS.md                 -- 本文件，AI 代理的开发规约与约束
├── WORK_PLAN.md              -- 分阶段任务拆解与依赖关系图
├── feature_list.json         -- 功能进度跟踪（真实来源）
├── session-handoff.md        -- 会话交接记录
├── clean-state-checklist.md  -- 完成前检查清单
├── init.sh                   -- 项目初始化与构建验证脚本
├── doc/
|   ├── bug-reports/          -- 存放 bug 报告模板和已完成的 bug 报告
|   |   |-- {DTAE}-BUG-REPORT.md --- bug 报告模板，其中{DTAE}为创建日期，格式为YYYY-MM-DD HH:MM:ss
│   ├── ARCHITECTURE.md       -- 技术方案：分包、技术选型、数据流、测试用例
│   └── PRODUCT.md            -- 产品需求文档：功能规格、UI/UX、非功能性要求
```

在添加新功能时，请在编写代码之前更新相关文档。这有助于代理了解之前会话的变化。

## 项目分层

该项目采用严格的**四层架构**（自底向上：系统集成层 → 核心引擎层 → 数据层 → 表现层），代码编写必须遵守这些边界：

### 模块划分与职责

**`App/` — 应用入口层**
- **实现内容**: 应用启动、Apple Events 注册、SwiftUI ↔ AppDelegate 桥接、伪装浏览器 Info.plist 声明
- **关键类**: `LinkFlowApp` (@main + MenuBarExtra)、`AppDelegate` (URL 拦截)、`Info.plist` (CFBundleURLTypes/CFBundleDocumentTypes)

**`Core/` — 核心引擎层 (纯逻辑，禁止 import SwiftUI)**
- **实现内容**: URL 解析与规则匹配、浏览器探测与 Profile 解析、URL 分发执行、默认浏览器状态管理
- **关键类**: `RouterEngine` (优先级匹配 + 正则预编译)、`URLDispatcher` (Chromium CLI / Arc AppleScript / NSWorkspace 混合分发)、`BrowserScanner` (交集过滤法)、`ProfileParser` (Chromium Local State 解析)、`DefaultBrowserManager` (状态检测 + 引导)

**`Models/` — 数据模型层 (零依赖，仅 Foundation)**
- **实现内容**: 所有业务实体的纯数据定义，遵循 `Identifiable, Codable, Hashable`
- **关键类**: `RoutingRule` (含 MatchMode 枚举)、`DetectedBrowser`、`BrowserProfile`、`AppConfiguration` (含 FallbackConfig)、`RecentURL`、`ParsedURL` (运行时，非持久化)

**`Storage/` — 持久化层**
- **实现内容**: JSON 文件原子读写、内存镜像、配置变更通知 (@Observable/Combine)、FIFO 淘汰策略
- **关键类**: `RuleStore` (路径: `~/Library/Application Support/LinkFlow/rules.json`)

**`Views/` — 表现层 (纯 SwiftUI，禁止直接调用系统 API)**
- **实现内容**: Menu Bar Popover (最近拦截/总开关/三态图标)、配置窗口 (NavigationSplitView 三栏布局)、规则卡片 Inline Editing + 拖拽排序、通用设置页、默认浏览器引导流程
- **关键类**: `MenuBarView`、`SettingsWindow`、`RuleCardView`、`RuleEditorView`、`GeneralSettingsView`、`DefaultBrowserGuide`

**`DesignSystem/` — 设计系统**
- **实现内容**: 间距/圆角/边框/动画常量定义、系统 Accent Color 跟随、Dark Mode 全适配
- **关键类**: `DesignTokens` (静态常量)、`ColorExtensions` (颜色扩展)

**`LinkFlowTests/` + `LinkFlowUITests/` — 测试**
- **实现内容**: 6 个单元测试文件覆盖 Core/Storage 层 (RE/UP/UD/BS/PP/ST 用例)、1 个 UI 冒烟测试文件 (SMK-01~12)

### 模块依赖规则（**强制规约**）

**强制依赖方向**: `App → Views/Core → Storage → Models`

| 规则 | 说明 |
|---|---|
| **Models 零依赖** | `Models/` 不得 import 任何项目内其他模块，仅依赖 Foundation |
| **Core 禁止 UI** | `Core/` 不得 import SwiftUI，仅依赖 Foundation + AppKit 系统 API |
| **Views 禁止系统 API** | `Views/` 不得直接调用 NSWorkspace/Process/Launch Services，须通过 Core 层 |
| **Storage 单向** | `Storage/` 仅被 Core 和 Views 引用，不得反向引用 |
| **单一职责** | 每个 `.swift` 文件只包含一个主要 struct/class/enum |

### 编码规范

| 规则 | 说明 |
|---|---|
| **访问控制** | 所有公开 API 必须标注 `public/internal/private`，默认 `internal` |
| **错误处理** | 使用 `Result` 或 `throws`，禁止 `try!` / `as!` 强制解包 |
| **并发** | URL 事件使用 `DispatchQueue.serial` 或 `AsyncStream` 串行处理 |
| **命名** | Swift API Design Guidelines，中文注释，英文命名 |
| **协议** | 模型遵循 `Identifiable, Codable, Hashable`（按需） |

## 开发阶段与任务依赖

开发分为四个阶段，按 `WORK_PLAN.md` 定义的顺序执行：

| 阶段 | 名称 | 优先级 | 功能 ID 范围 | 依赖关系 |
|---|---|---|---|---|
| **Phase 1** | 内核开发 (MVP) | P0 | p1-001 ~ p1-012 | 无前置，必须首先完成 |
| **Phase 2** | 浏览器发现系统 | P1 | p2-001 ~ p2-005 | 依赖 Phase 1 完成 |
| **Phase 3** | UI 构建 | P1 | p3-101 ~ p3-303 | 依赖 Phase 1 完成，可与 Phase 2 并行 |
| **Phase 4** | 性能优化与测试 | P2 | p4-001 ~ p4-009 | 依赖 Phase 2 + Phase 3 完成 |

**关键依赖注意**:
- Phase 3 中的 `p3-205` (规则编辑器) 的浏览器/Profile Picker **软依赖** Phase 2，未完成时可用 Phase 1 的硬编码白名单数据
- Phase 3 中的 `p3-208` (通用设置页) 的开机自启 Toggle **软依赖** `p2-005` (SMAppService API)
- 完整依赖图请参考 `WORK_PLAN.md` §四

## 测试方案

### 单元测试
- 详见 doc/ARCHITECTURE.md 标题八

### 冒烟测试详见 
- 详见 doc/ARCHITECTURE.md 标题九

### 回归测试
- **流程描述**: 进入回归测试阶段需人工介入,人工会报告故障描述,请根据用户描述的故障开展以下执行流程：
    1. **BUG-REPORT**: 根据人工描述的问题,分析并定位问题,必须严格按照 `doc/bug-reports/{DTAE}-BUG-REPORT.md` 模板进行 bug 报告并保存在`doc/bug-reports/`目录下，其中`{DTAE}`为创建日期，格式为YYYY-MM-DD HH:MM:ss。
    2. **生成修复任务**: 根据报告中的标题、修复方案、验证方案等信息，创建新的修复任务并更新至`feature_list.json`和`session-handoff.md`中。
    3. **BUG任务状态与验收**: `feature_list.json`中修复的任务状态需人工再次测试核验，确认通过后才可更新为`passing`状态后在提交，否则保持`in_progress`状态不能自动修改。

## 工作规则

- **一次只实现一个功能**。
- 不要因为"代码已经写了"就把功能标记为完成。
- 除非为了消除当前 blocker 的窄范围修复，否则不要扩大到其他功能。
- 实现过程中不要悄悄绕过验证规则，所有功能必须真实实现且跑通单元测试并提供证据。
- **优先依赖仓库里的持久化文件**，而不是聊天记录。

## 完成定义

当以下**所有条件**都为真时，功能被视为"完成"：

1. Xcode 编译无错误 (`xcodebuild clean build`)
2. 应用程序打包并启动正常
3. 功能在 `feature_list.json` 中以状态 `"passing"` 和证据出现
4. 代码遵循上述定义的分层与边界（模块依赖方向正确）
5. 正常操作期间控制台或日志中不能出现错误
6. 要求的验证真的都跑过（单元测试通过）
7. 证据记录在 `feature_list.json`


## 使用功能列表

`feature_list.json` 文件是项目进展的**真实来源**：

- 每个功能都有一个 status：`"passing"`、`"blocked"`、`"in_progress"`、`"not_started"`
- 实现功能时，将其状态更新为 `"passing"` 并附上证据
- 如果功能被阻塞，将状态设置为 `"blocked"` 并说明原因
- **永远不要从列表中删除功能**
- 同一时刻最多只有一个功能处于 `"in_progress"` 状态


## 清理状态检查表

在宣布项目完成之前，请验证 `clean-state-checklist.md` 中的每一项。


## 会话交接

恢复工作时，请阅读 `session-handoff.md` 获取上一次会话的背景信息。完成会话后，将其更新为：

- 完成并验证了什么
- 剩下什么
- 任何阻碍或做出的决定
- 被修改的文件或功能
