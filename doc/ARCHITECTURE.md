# LinkFlow — 技术方案

> **版本**: v1.2 | **日期**: 2026-05-01 | **基于**: LinkFlow-PRD v1.1

> [!IMPORTANT]
> 本文档中标记为 **强制规约** 的内容为 AI 编码代理的硬性约束，执行任务时必须严格遵守，不得自行变更。

---

## 更新说明 (v1.2)
- §1.2: 补充 Hardened Runtime 启用方式说明
- §2.2: 澄清模块依赖规则，禁止规则从"反向依赖"改为"调用系统 API 的边界"
- §3.2: 增加 Arc 浏览器分发 API 选型行
- §3.3: 正则引擎补充禁止字面量语法约束；存储读取方式与 PRD 保持一致
- §3.5: 明确 Swift Package Manager 本身可用，仅禁止外部依赖包
- §4.3: 补充 MenuBar 图标三种状态与 Idle 的关系
- §5.1: 补充 RuleGroup.ruleIds 维护方说明
- §6.1: 明确 matchedRuleName 在 RecentURL 记录时的取值
- §7.4: 引导流程图增加 NSAlert 预确认步骤
- §8.2 UP-06: 明确 ftp 协议直接走 Fallback
- §9.1 SMK-09: 补充通知形式说明
- §四: 补充 p3-208 与 p2-005 的软依赖关系

---

## 一、项目脚手架（强制规约）

### 1.1 项目创建方式

| 项目 | 规格 |
|---|---|
| **创建工具** | Xcode 15+ → File → New → Project → macOS → App |
| **产品名称** | `LinkFlow` |
| **Bundle ID** | `com.linkflow.app` |
| **语言** | Swift |
| **界面框架** | SwiftUI |
| **生命周期** | AppKit App Delegate (非纯 SwiftUI Lifecycle) |
| **最低部署版本** | macOS 13.0 (Ventura) |
| **签名** | Development 签名 + Hardened Runtime |

### 1.2 Entitlements 配置

```xml
<!-- LinkFlow.entitlements -->
<key>com.apple.security.app-sandbox</key>
<false/>
```

> [!CAUTION]
> **必须关闭沙盒**。LinkFlow 需要读取 `~/Library/Application Support/` 下其他浏览器的 Profile 数据，沙盒模式下无法访问。

**Hardened Runtime 启用方式**：在 Xcode Signing & Capabilities 中勾选 "Hardened Runtime"。本地开发使用 Development 签名即可；导出可分发版本（.app）需要 Developer ID 证书并完成公证 (Notarization)。

### 1.3 Info.plist 必配项

```xml
<!-- 伪装浏览器注册 -->
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleURLName</key><string>LinkFlow URL</string>
        <key>CFBundleURLSchemes</key>
        <array><string>http</string><string>https</string></array>
        <key>CFBundleTypeRole</key><string>Viewer</string>
    </dict>
</array>

<key>CFBundleDocumentTypes</key>
<array>
    <dict>
        <key>CFBundleTypeName</key><string>HTML Document</string>
        <key>LSItemContentTypes</key>
        <array><string>public.html</string><string>public.xhtml</string></array>
        <key>CFBundleTypeRole</key><string>Viewer</string>
    </dict>
</array>

<key>LSMinimumSystemVersion</key>
<string>13.0</string>
```

### 1.4 项目初始化检查清单

- [ ] Xcode 项目创建，Swift 5.9+，macOS 13.0+
- [ ] `LinkFlow.entitlements` 已添加，沙盒已关闭
- [ ] `Info.plist` 含 `CFBundleURLTypes` + `CFBundleDocumentTypes`
- [ ] Hardened Runtime 已启用
- [ ] 构建目标包含 `arm64` + `x86_64` (Universal Binary)
- [ ] 项目可编译通过 (空白状态)

---

## 二、分包设计（强制规约）

### 2.1 目录结构与模块划分

```
LinkFlow/
├── LinkFlow.xcodeproj
├── LinkFlow/
│   ├── App/                          # 应用入口层
│   │   ├── LinkFlowApp.swift         #   @main, MenuBarExtra 注册
│   │   ├── AppDelegate.swift         #   Apple Events, URL 拦截
│   │   └── Info.plist                #   浏览器注册声明
│   ├── Core/                         # 核心引擎层 (纯逻辑, 无 UI 依赖)
│   │   ├── RouterEngine.swift        #   路由匹配引擎
│   │   ├── BrowserScanner.swift      #   浏览器自动探测
│   │   ├── ProfileParser.swift       #   Chromium Profile 解析
│   │   ├── URLDispatcher.swift       #   URL 分发执行器
│   │   └── DefaultBrowserManager.swift #  默认浏览器管理
│   ├── Models/                       # 数据模型层 (纯数据定义)
│   │   ├── RoutingRule.swift         #   路由规则 + MatchMode
│   │   ├── DetectedBrowser.swift     #   浏览器模型
│   │   ├── BrowserProfile.swift      #   Profile 模型
│   │   ├── AppConfiguration.swift    #   全局配置 + FallbackConfig
│   │   ├── RecentURL.swift           #   最近记录模型
│   │   └── ParsedURL.swift           #   URL 解析结果 (运行时)
│   ├── Storage/                      # 持久化层
│   │   └── RuleStore.swift           #   JSON 读写 + 内存镜像 + 变更通知
│   ├── Views/                        # 表现层 (纯 SwiftUI)
│   │   ├── MenuBar/
│   │   │   ├── MenuBarView.swift
│   │   │   └── RecentURLRow.swift
│   │   ├── Settings/
│   │   │   ├── SettingsWindow.swift
│   │   │   ├── SidebarView.swift
│   │   │   ├── RuleListView.swift
│   │   │   ├── RuleCardView.swift
│   │   │   ├── RuleEditorView.swift
│   │   │   ├── GeneralSettingsView.swift
│   │   │   └── AboutView.swift
│   │   └── Onboarding/
│   │       └── DefaultBrowserGuide.swift
│   ├── DesignSystem/                 # 设计系统
│   │   ├── DesignTokens.swift
│   │   └── ColorExtensions.swift
│   └── Resources/
│       └── Assets.xcassets
├── LinkFlowTests/                    # 单元测试
│   ├── RouterEngineTests.swift
│   ├── URLParsingTests.swift
│   ├── URLDispatcherTests.swift
│   ├── BrowserScannerTests.swift
│   ├── ProfileParserTests.swift
│   └── RuleStoreTests.swift
└── LinkFlowUITests/                  # UI 测试
    └── SmokeTests.swift
```

### 2.2 模块依赖规则

```mermaid
graph TD
    App["App/"] --> Views["Views/"]
    App --> Core["Core/"]
    Views --> Storage["Storage/"]
    Views --> DesignSystem["DesignSystem/"]
    Views --> Models["Models/"]
    Core --> Storage
    Core --> Models
    Storage --> Models

    Models -.->|"禁止反向依赖"| Views
    Models -.->|"禁止反向依赖"| Core
    Storage -.->|"禁止反向依赖"| Views

    style App fill:#4A90D9,color:#fff
    style Core fill:#E8744F,color:#fff
    style Models fill:#70AD47,color:#fff
    style Storage fill:#7B68EE,color:#fff
    style Views fill:#4A90D9,color:#fff
```

**强制依赖方向**: `App → Views/Core → Storage → Models`

| 规则 | 说明 |
|---|---|
| **Models 零依赖** | `Models/` 不得 import 任何项目内其他模块，仅依赖 Foundation |
| **Core 禁止 UI** | `Core/` 不得 import SwiftUI，仅依赖 Foundation + AppKit 系统 API |
| **Views 禁止系统 API** | `Views/` 不得直接调用 NSWorkspace/Process/Launch Services，须通过 Core 层中转 |
| **Storage 单向** | `Storage/` 仅被 Core 和 Views 引用，不得反向引用任何层 |
| **单一职责** | 每个 `.swift` 文件只包含一个主要 struct/class/enum |

> [!NOTE]
> `Views → Core` 是合法的依赖方向（Views 通过 Core 提供的接口调用系统能力），但 Views 不得越过 Core 层直接调用 AppKit/Launch Services 系统 API。

### 2.3 文件命名规范

| 类型 | 命名规则 | 示例 |
|---|---|---|
| 模型 | 名词，PascalCase | `RoutingRule.swift` |
| 引擎/服务 | 名词+功能后缀 | `RouterEngine.swift`, `BrowserScanner.swift` |
| 视图 | 功能+View 后缀 | `RuleCardView.swift`, `SidebarView.swift` |
| 测试 | 被测类名+Tests 后缀 | `RouterEngineTests.swift` |

---

## 三、技术选型（强制规约）

### 3.1 语言与框架

| 类别 | 选型 | 版本要求 | 禁止项 |
|---|---|---|---|
| **语言** | Swift | 5.9+ | **[禁止]** Objective-C 混编 |
| **UI 框架** | SwiftUI | macOS 13+ | **[禁止]** 纯 AppKit 构建 UI |
| **应用生命周期** | AppKit App Delegate | — | **[禁止]** 纯 SwiftUI App Lifecycle |
| **桥接** | `NSApplicationDelegateAdaptor` | — | 用于 SwiftUI ↔ AppDelegate 桥接 |

### 3.2 系统 API 选型

| 功能 | API | 说明 |
|---|---|---|
| URL 事件监听 | `NSAppleEventManager` (kInternetEventClass/kAEGetURL) | 事件驱动，非轮询 |
| 浏览器探测 | `LSCopyApplicationURLsForURL` | 交集过滤法 |
| 非 Chromium 分发 | `NSWorkspace.shared.open(_:withApplicationAt:configuration:)` | 标准系统 API |
| Chromium 含 Profile 分发 | `Process()` + `/usr/bin/open -na` + `--args --profile-directory=` | CLI 参数方式 |
| 默认浏览器检测 | `NSWorkspace.shared.urlForApplication(toOpen:)` | 比对 Bundle URL |
| 开机自启 | `SMAppService.mainApp.register()` (macOS 13+) | 系统推荐方式 |
| Arc 定向分发 | `NSAppleScript` / Apple Events | 优先向当前 Arc Window 的当前 Space 新建 Tab；冷启动时先拉起再注入 |
| Menu Bar | `MenuBarExtra` (macOS 13+) | SwiftUI 原生组件 |

### 3.3 数据与状态管理

| 类别 | 选型 | 禁止项 |
|---|---|---|
| **持久化** | `Codable` + JSON 文件 (原子写入) | **[禁止]** Core Data、SQLite、Realm、UserDefaults(存规则) |
| **存储路径** | `~/Library/Application Support/LinkFlow/rules.json` | **[禁止]** 存到 tmp 或 Documents |
| **状态通知** | `@Observable` (macOS 14+) / `Combine` (macOS 13 兼容) | **[禁止]** NotificationCenter 传递业务数据 |
| **正则引擎** | `try Regex(pattern)` 运行时构造 | **[禁止]** 正则字面量 `/pattern/`，**[禁止]** `NSRegularExpression` |

### 3.4 设计系统

| 类别 | 选型 | 说明 |
|---|---|---|
| **色彩** | 跟随系统 Accent Color + Dark Mode 全适配 | 自定义 `Color` 扩展 |
| **字体** | SF Pro (系统字体) | `.font(.system(..., design: .rounded))` |
| **图标** | SF Symbols，单线型描边 | `.symbolRenderingMode(.monochrome)` |
| **圆角** | 统一 8pt / 12pt | `DesignTokens.cornerRadius` |
| **动画** | `.spring(duration: 0.3)` | `DesignTokens.animationDefault` |

### 3.5 第三方依赖

> **零第三方依赖**。本项目不引入任何 Swift Package Manager / CocoaPods / Carthage 外部依赖包。Apple 原生框架（Foundation、AppKit、SwiftUI、Combine 等）不受此限制。

| 禁止引入的库类型 | 理由 |
|---|---|
| 网络库 (Alamofire 等) | 本项目无网络请求 |
| JSON 解析库 (SwiftyJSON 等) | Foundation `Codable` 足够 |
| UI 组件库 | SwiftUI 原生组件满足需求 |
| 数据库 (GRDB, Realm 等) | JSON 文件即可 |
| 响应式框架 (RxSwift, TCA 等) | Combine / @Observable 足够 |

### 3.6 编码规范

| 规则 | 说明 |
|---|---|
| **访问控制** | 所有公开 API 必须标注 `public/internal/private`，默认 `internal` |
| **错误处理** | 使用 `Result` 或 `throws`，禁止 `try!` / `as!` 强制解包 |
| **并发** | URL 事件使用 `DispatchQueue.serial` 或 `AsyncStream` 串行处理 |
| **命名** | Swift API Design Guidelines，中文注释，英文命名 |
| **协议** | 模型遵循 `Identifiable, Codable, Hashable`（按需） |

---

## 四、架构设计

### 4.1 分层架构总览

采用 **四层架构**，自底向上为：系统集成层 → 核心引擎层 → 数据层 → 表现层。

```mermaid
graph TB
    subgraph Presentation["表现层 (Presentation)"]
        MB["MenuBarExtra + Popover"]
        SW["Settings Window (NavigationSplitView)"]
        OB["Onboarding Guide"]
    end

    subgraph Data["数据层 (Data)"]
        RS["RuleStore<br/>(@Observable / Combine)"]
        JSON["rules.json<br/>~/Library/Application Support/LinkFlow/"]
    end

    subgraph Core["核心引擎层 (Core Engine)"]
        RE["RouterEngine<br/>规则匹配"]
        UD["URLDispatcher<br/>URL 分发"]
        BS["BrowserScanner<br/>浏览器探测"]
        PP["ProfileParser<br/>Profile 解析"]
        DBM["DefaultBrowserManager<br/>默认浏览器管理"]
    end

    subgraph System["系统集成层 (System Integration)"]
        AE["NSAppleEventManager<br/>GURL 事件"]
        LS["Launch Services<br/>浏览器注册"]
        NSW["NSWorkspace / Process<br/>应用启动"]
        SMA["SMAppService<br/>开机自启"]
    end

    MB --> RS
    SW --> RS
    RS --> JSON
    RS --> RE
    RE --> UD
    UD --> NSW
    BS --> LS
    PP --> JSON
    AE --> RE
    DBM --> LS
    OB --> DBM

    style Presentation fill:#4A90D9,color:#fff
    style Core fill:#E8744F,color:#fff
    style Data fill:#70AD47,color:#fff
    style System fill:#7B68EE,color:#fff
```

### 4.2 各层职责

| 层级 | 职责 | 关键类 |
|---|---|---|
| **表现层** | SwiftUI 视图渲染、用户交互 | `MenuBarView`, `SettingsWindow`, `RuleCardView` |
| **数据层** | 配置持久化、内存镜像、变更通知 | `RuleStore`, `AppConfiguration` |
| **核心引擎层** | URL 匹配、浏览器分发、系统探测 | `RouterEngine`, `URLDispatcher`, `BrowserScanner` |
| **系统集成层** | macOS 系统 API 交互 | `NSAppleEventManager`, `NSWorkspace`, `Process` |

### 4.3 应用生命周期

```mermaid
stateDiagram-v2
    [*] --> Launching: 应用启动
    Launching --> Idle: 初始化完成
    
    state Launching {
        [*] --> RegisterAE: 注册 Apple Events
        RegisterAE --> LoadConfig: 加载 rules.json
        LoadConfig --> ScanBrowsers: 扫描浏览器
        ScanBrowsers --> CheckDefault: 检测默认浏览器
        CheckDefault --> [*]
    }

    state Idle {
        [*] --> Suspended: 无事件时挂起
        Suspended --> HandleURL: 收到 GURL 事件
        HandleURL --> Suspended: 分发完成
    }

    Idle --> Configuring: 用户打开配置窗口
    Configuring --> Idle: 关闭窗口释放资源
    Idle --> [*]: 退出
```

> **MenuBar 图标状态**：Idle 状态下，图标根据 `isInterceptionEnabled` 和 `isDefaultBrowser` 显示三种状态之一：
> - **活跃**（实心，随 Accent Color）：启用拦截且为默认浏览器
> - **暂停**（空心描边，灰色）：拦截已关闭
> - **异常**（实心 + 小红点）：非默认浏览器，或 Fallback 不可用

### 4.4 关键设计决策

| 决策项 | 方案 | 理由 |
|---|---|---|
| 架构模式 | MVVM | SwiftUI 原生支持，数据流简单 |
| 正则引擎 | `try Regex(pattern)` 运行时构造 | O(n) 保证，防 ReDoS，macOS 13 兼容 |
| 数据存储 | JSON 文件 | PRD 要求扁平化，≤30MB 内存目标 |
| 状态管理 | `@Observable` (14+) + `Combine` (13) | 兼容最低版本 |
| 分发策略 | Chromium→`Process` CLI / Arc→`NSAppleScript` 优先 + `NSWorkspace` 回退 / 其他→`NSWorkspace` | Arc 目标是复用当前 Space 新建标签页，Profile 参数仅 Chromium CLI 可传递 |

---

## 五、数据建模

### 5.1 实体关系图

```mermaid
erDiagram
    AppConfiguration ||--o{ RoutingRule : contains
    AppConfiguration ||--|| FallbackConfig : has
    AppConfiguration ||--o{ RuleGroup : contains
    AppConfiguration ||--o{ RecentURL : logs
    RuleGroup ||--o{ RoutingRule : groups
    RoutingRule }o--|| DetectedBrowser : targets
    RoutingRule }o--o| BrowserProfile : "targets optional"
    DetectedBrowser ||--o{ BrowserProfile : has

    AppConfiguration {
        bool isInterceptionEnabled
    }
    RoutingRule {
        UUID id PK
        string name
        bool isEnabled
        MatchMode matchMode
        string pattern
        string targetBrowserId FK
        string targetProfileId FK
        int priority
    }
    DetectedBrowser {
        string id PK
        string name
        URL path
        Data icon
    }
    BrowserProfile {
        string id PK
        string displayName
        bool isDefault
    }
    FallbackConfig {
        string fallbackBrowserId FK
        string fallbackProfileId FK
    }
    RuleGroup {
        UUID id PK
        string name
        string icon
    }
    RecentURL {
        UUID id PK
        string url
        string matchedRuleName
        string targetBrowserName
        Date timestamp
    }
```

> **注意**：`RuleGroup.ruleIds` 的增删由 `RuleStore` 在规则创建/删除/移动时同步维护。

### 5.2 运行时缓存模型（非持久化）

```swift
/// 解析后的 URL（仅存在于匹配管线中）
struct ParsedURL {
    let originalString: String
    let scheme: String       // "http" 或 "https"
    let host: String         // "github.com"
    let path: String         // "/user/repo/pulls"
    let queryItems: [URLQueryItem]?
    let fullDomain: String   // "https://github.com"
}

/// 正则预编译缓存（RouterEngine 内存中）
struct CompiledRule {
    let rule: RoutingRule
    let compiledRegex: Regex<AnyRegexOutput>?
}
```

### 5.3 数据约束

| 约束 | 规则 |
|---|---|
| `RoutingRule.priority` | 数字越小优先级越高，拖拽排序时自动重算 |
| `RoutingRule.pattern` | regex 模式必须通过 `try Regex()` 校验 |
| `RecentURL` 上限 | FIFO 淘汰，默认 50 条 |
| `FallbackConfig` | 浏览器不存在时回退 Safari |
| `DetectedBrowser.id` | Bundle ID 唯一，排除 LinkFlow 自身 |

---

## 六、数据流转

### 6.1 URL 拦截→分发 主流程

```mermaid
sequenceDiagram
    actor User as 用户
    participant ExtApp as 外部应用
    participant LS as Launch Services
    participant AD as AppDelegate
    participant Q as Serial Queue
    participant RE as RouterEngine
    participant UD as URLDispatcher
    participant RS as RuleStore
    participant TB as 目标浏览器

    User->>ExtApp: 点击链接
    ExtApp->>LS: 请求打开 URL
    LS->>AD: Apple Event (kAEGetURL)
    AD->>Q: 入队 (串行保序)
    Q->>RE: route(url)
    RE->>RE: URLComponents 解析
    alt 解析失败
        RE->>UD: dispatchFallback(rawURL)
    else 解析成功
        RE->>RS: 获取已启用规则 (priority 排序)
        loop 遍历规则
            RE->>RE: 前缀/正则匹配
        end
        alt 命中规则
            RE->>UD: dispatch(url, browser, profile)
        else 未命中
            RE->>UD: dispatchFallback(url)
        end
    end
    UD->>UD: 校验浏览器存在
    alt Chromium + Profile
        UD->>TB: Process + --profile-directory
    else Arc
        alt Arc 已运行
            UD->>TB: AppleScript 新建当前 Space 标签页
        else Arc 未运行
            UD->>TB: NSWorkspace/Launch 拉起 Arc
            UD->>TB: AppleScript 向恢复窗口注入新标签页
        end
    else 其他浏览器
        UD->>TB: NSWorkspace.open()
    end
    UD->>RS: 记录 RecentURL
```

### 6.2 配置变更数据流

```mermaid
sequenceDiagram
    participant UI as SwiftUI View
    participant RS as RuleStore
    participant RE as RouterEngine
    participant Disk as rules.json

    UI->>RS: 用户编辑规则
    RS->>RS: 验证合法性
    alt 正则校验失败
        RS-->>UI: 返回错误，红色高亮
    end
    RS->>Disk: 原子写入
    RS->>RE: 通知规则变更
    RE->>RE: 重编译正则缓存 + 重排序
    RS-->>UI: 触发 View 刷新
```

### 6.3 浏览器探测数据流

```mermaid
sequenceDiagram
    participant BS as BrowserScanner
    participant LS as Launch Services
    participant PP as ProfileParser
    participant FS as FileSystem

    BS->>LS: 获取支持 https 的应用 (Set A)
    BS->>LS: 获取支持 public.html 的应用 (Set B)
    BS->>BS: A ∩ B - LinkFlow
    loop 每个浏览器
        alt Chromium 系
            BS->>PP: parseProfiles(dataPath)
            PP->>FS: 读取 Local State JSON
            alt 有效
                PP-->>BS: BrowserProfile 数组
            else 无效
                PP-->>BS: 空数组 (降级默认 Profile)
            end
        end
    end
    BS-->>BS: 返回 DetectedBrowser 列表
```

---

## 七、核心逻辑交互流程

### 7.1 应用启动流程

```mermaid
flowchart TD
    A["@main LinkFlowApp.init()"] --> B["注册 NSApplicationDelegateAdaptor"]
    B --> C["AppDelegate.applicationDidFinishLaunching"]
    C --> D["注册 Apple Events<br/>(kInternetEventClass/kAEGetURL)"]
    D --> E["RuleStore.load()"]
    E --> F["RouterEngine 预编译正则"]
    F --> G["BrowserScanner.scan() 异步"]
    G --> H{"isDefaultBrowser()?"}
    H -->|是| I["活跃图标"]
    H -->|否| J["异常图标 + 引导卡片"]
    I --> K["Idle 挂起"]
    J --> K
```

### 7.2 规则匹配核心算法

```swift
func route(_ url: URL) {
    // Step 1: 解析
    guard let parsed = parseURL(url) else {
        dispatcher.dispatchToFallback(url); return
    }
    // Step 2: 遍历已启用规则 (按 priority 升序)
    for compiled in compiledRules where compiled.rule.isEnabled {
        let matched: Bool
        switch compiled.rule.matchMode {
        case .prefix:
            matched = url.absoluteString.hasPrefix(compiled.rule.pattern)
        case .regex:
            guard let regex = compiled.compiledRegex else { continue }
            matched = (try? regex.firstMatch(in: url.absoluteString)) != nil
        }
        if matched {
            let browser = findBrowser(compiled.rule.targetBrowserId)
            let profile = findProfile(compiled.rule.targetProfileId, in: browser)
            dispatcher.dispatch(url, to: browser, profile: profile)
            ruleStore.logRecentURL(url, rule: compiled.rule.name, browser: browser.name)
            return // 首条命中即退出
        }
    }
    // Step 3: Fallback
    dispatcher.dispatchToFallback(url)
}
```

**性能保障**:
- 正则预编译：规则保存时编译，缓存 `[UUID: Regex]`
- 排序缓存：规则变更时一次排序
- 短路退出：首条命中立即返回
- O(n) 正则：Swift Regex 线性时间保证

### 7.3 URL 分发决策

```mermaid
flowchart TD
    A["dispatch(url, browser, profile)"] --> B{"浏览器存在?"}
    B -->|否| C["标记失效 + Fallback"]
    B -->|是| D{"Chromium + Profile?"}
    D -->|是| E["Process: open -na path --args --profile-directory=id url"]
    D -->|否| F{"Arc?"}
    F -->|是| J{"Arc 正在运行?"}
    J -->|是| K["AppleScript: 当前 Space 新建标签页"]
    J -->|否| L["先拉起 Arc，再向恢复窗口注入标签页"]
    K --> M{"脚本成功?"}
    L --> M
    M -->|否| N["回退 NSWorkspace.open(url, withApplicationAt: path)"]
    F -->|否| O["NSWorkspace.open(url, withApplicationAt: path)"]
    C --> G{"Fallback 存在?"}
    G -->|是| H["打开 Fallback"]
    G -->|否| I["硬回退 Safari + 异常图标"]
```

### 7.4 默认浏览器引导

```mermaid
flowchart TD
    A["启动 / BecomeActive"] --> B{"isDefaultBrowser?"}
    B -->|是| C["缓存状态，隐藏引导"]
    B -->|否| D["显示引导卡片"]
    D --> E["点击「设为默认」"]
    E --> F["NSAlert 预确认"]
    F -->|确认| G["Deep Link → 系统设置"]
    F -->|取消| D
```

---

## 八、单元测试用例

### 8.1 RouterEngine 测试

| 用例 ID | 测试场景 | 输入 | 预期输出 |
|---|---|---|---|
| RE-01 | 前缀匹配命中 | URL=`https://github.com/user/repo`, Rule=prefix `https://github.com` | 命中该规则 |
| RE-02 | 前缀匹配未命中 | URL=`https://gitlab.com/repo`, Rule=prefix `https://github.com` | 未命中，走 Fallback |
| RE-03 | 正则匹配命中 | URL=`https://jira.company.com/PR-123`, Rule=regex `.*jira.*PR-\d+` | 命中该规则 |
| RE-04 | 正则匹配未命中 | URL=`https://google.com`, Rule=regex `.*jira.*` | 未命中 |
| RE-05 | 优先级排序 | URL 同时匹配 Rule A(priority=2) 和 Rule B(priority=1) | 命中 Rule B |
| RE-06 | 禁用规则跳过 | URL 匹配 Rule A 但 isEnabled=false | 跳过 A，继续匹配 |
| RE-07 | 空规则列表 | 任意 URL，无规则 | Fallback |
| RE-08 | 无效正则容错 | 编译失败的正则 | 跳过该规则 |

### 8.2 URL 解析测试

| 用例 ID | 测试场景 | 输入 | 预期输出 |
|---|---|---|---|
| UP-01 | 标准 HTTPS | `https://github.com/user/repo` | scheme=https, host=github.com, path=/user/repo |
| UP-02 | 带查询参数 | `https://google.com/search?q=test&lang=zh` | queryItems=[q:test, lang:zh] |
| UP-03 | 中文 URL | `https://zh.wikipedia.org/wiki/测试` | 正确解析，不崩溃 |
| UP-04 | 编码字符 | `https://example.com/path%20with%20spaces` | path=/path with spaces |
| UP-05 | 空字符串 | `""` | 返回 nil，走 Fallback |
| UP-06 | 非 HTTP 协议 | `ftp://files.example.com` | scheme=ftp，但 LinkFlow 仅处理 http/https，ftp 协议直接走 Fallback，不进行规则匹配 |

### 8.3 URLDispatcher 测试

| 用例 ID | 测试场景 | 预期行为 |
|---|---|---|
| UD-01 | Chrome + Profile 分发 | 调用 Process + `--profile-directory=Profile 1` |
| UD-02 | Safari 分发 (无 Profile) | 调用 NSWorkspace.open |
| UD-03 | Arc 已运行时复用当前 Space | 调用 AppleScript 在当前 Space 新建并选中新标签页 |
| UD-04 | Arc 未运行时冷启动注入 | 先拉起 Arc，再向恢复后的窗口注入新标签页 |
| UD-05 | 目标浏览器已卸载 | 回退 Fallback + 日志记录 |
| UD-06 | Arc 脚本链路失败 | 回退 NSWorkspace.open + 日志记录 |
| UD-07 | Fallback 也不可用 | 硬回退 Safari |

### 8.4 BrowserScanner 测试

| 用例 ID | 测试场景 | 预期行为 |
|---|---|---|
| BS-01 | 扫描交集过滤 | 仅返回同时支持 https 和 public.html 的应用 |
| BS-02 | 排除 LinkFlow 自身 | 结果不包含 LinkFlow Bundle ID |
| BS-03 | 非浏览器被过滤 | 如 Xcode（支持 html 但不是浏览器）被排除 |

### 8.5 ProfileParser 测试

| 用例 ID | 测试场景 | 预期行为 |
|---|---|---|
| PP-01 | 正常 Chrome Profile | 解析出 Default + Profile 1 + Profile 2 |
| PP-02 | Local State 不存在 | 返回空数组 |
| PP-03 | JSON 格式异常 | 返回空数组，不崩溃 |
| PP-04 | Edge Profile 路径 | 使用 Microsoft Edge 专属路径 |

### 8.6 RuleStore 测试

| 用例 ID | 测试场景 | 预期行为 |
|---|---|---|
| ST-01 | 保存+加载 | 写入 JSON → 重新读取，数据一致 |
| ST-02 | 原子写入 | 写入过程中断不损坏文件 |
| ST-03 | FIFO 淘汰 | 超过 50 条时自动删除最旧记录 |
| ST-04 | 空文件初始化 | rules.json 不存在时创建默认配置 |
| ST-05 | 变更通知 | 修改规则后 RouterEngine 收到更新通知 |

---

## 九、主流程冒烟测试用例

> 冒烟测试覆盖端到端主流程，验证核心链路可用性。

### 9.1 冒烟用例清单

| 用例 ID | 场景 | 前置条件 | 操作步骤 | 预期结果 | 优先级 |
|---|---|---|---|---|---|
| **SMK-01** | **首次启动引导** | 全新安装，非默认浏览器 | 1. 启动 LinkFlow | MenuBar 出现图标(异常状态)，显示引导卡片 | P0 |
| **SMK-02** | **设为默认浏览器** | LinkFlow 已启动 | 1. 点击引导卡片按钮 2. 确认 NSAlert 3. 在系统设置中确认 | LinkFlow 成为默认浏览器，图标变为活跃状态 | P0 |
| **SMK-03** | **前缀规则分发** | 已配置规则: `https://github.com` → Chrome(工作) | 1. 在邮件中点击 `https://github.com/user/repo` | Chrome 以"工作" Profile 打开该 URL | P0 |
| **SMK-04** | **正则规则分发** | 已配置规则: `.*jira.*PR-\d+` → Edge(企业) | 1. 点击 `https://jira.company.com/PR-456` | Edge 以"企业" Profile 打开该 URL | P0 |
| **SMK-05** | **Fallback 分发** | Fallback=Safari，无匹配规则 | 1. 点击 `https://random-site.com` | Safari 打开该 URL | P0 |
| **SMK-06** | **最近记录显示** | 已完成 SMK-03/04/05 | 1. 点击 MenuBar 图标 | Popover 显示最近拦截的 URL 记录 | P1 |
| **SMK-07** | **规则 CRUD** | 打开配置窗口 | 1. 添加新规则 2. 编辑规则 3. 拖拽排序 4. 删除规则 | 所有操作正常，配置即时生效 | P0 |
| **SMK-08** | **全局开关** | 开关设为关闭 | 1. 点击任意链接 | 所有 URL 直接走 Fallback 浏览器 | P1 |
| **SMK-09** | **浏览器卸载降级** | 规则指向已卸载的浏览器 | 1. 卸载目标浏览器 2. 点击匹配该规则的 URL | 自动走 Fallback；异常状态通过 MenuBar 图标旁小红点指示，同时在配置窗口顶部显示横幅提示受影响的规则列表 | P1 |
| **SMK-10** | **快速连续点击** | 已配置多条规则 | 1. 5 秒内连续点击 10 个不同 URL | 所有 URL 按顺序正确分发，无丢失 | P1 |
| **SMK-11** | **正则实时验证** | 打开规则编辑器 | 1. 输入无效正则 `[invalid` 2. 输入有效正则 `.*test.*` | 无效时红色提示，有效时正常保存 | P1 |
| **SMK-12** | **Dark Mode 适配** | 系统切换到深色模式 | 1. 查看 MenuBar 2. 打开配置窗口 | 所有 UI 元素正确适配深色模式 | P2 |

### 9.2 冒烟测试执行流程

```mermaid
flowchart LR
    A["SMK-01<br/>首次启动"] --> B["SMK-02<br/>设为默认"]
    B --> C["SMK-07<br/>配置规则"]
    C --> D["SMK-03<br/>前缀分发"]
    D --> E["SMK-04<br/>正则分发"]
    E --> F["SMK-05<br/>Fallback"]
    F --> G["SMK-06<br/>最近记录"]
    G --> H["SMK-08<br/>全局开关"]
    H --> I["SMK-10<br/>压力测试"]
    I --> J["SMK-09<br/>降级"]
    J --> K["SMK-11<br/>正则验证"]
    K --> L["SMK-12<br/>Dark Mode"]

    style A fill:#E8744F,color:#fff
    style D fill:#4A90D9,color:#fff
    style F fill:#70AD47,color:#fff
    style I fill:#7B68EE,color:#fff
```

> **通过标准**: SMK-01 ~ SMK-05 (P0) 全部通过即视为冒烟测试通过，P1/P2 用例为补充验证。
