# LinkFlow — 产品需求文档 (PRD)

> **版本**: v1.1
> **日期**: 2026-05-01
> **更新说明**: 修正 matchedRuleName 语义、增加 RuleGroup 维护逻辑、补充 URL 解析失败行为、明确 DesignTokens 设计原则、统一术语（"拦截"→"路由"）、说明 Arc 不解析 Profile 原因、可配置历史记录上限、明确默认浏览器检测触发时机。  
> **目标读者**: AI 编码代理  
> **源文件**: [架构优化与技术规范研究报告](file:///Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow%EF%BC%9AmacOS-%E7%B3%BB%E7%BB%9F%E7%BA%A7-URL-%E5%88%86%E5%8F%91%E5%B7%A5%E5%85%B7%E7%9A%84%E6%9E%B6%E6%9E%84%E4%BC%98%E5%8C%96%E4%B8%8E%E6%8A%80%E6%9C%AF%E8%A7%84%E8%8C%83%E7%A0%94%E7%A9%B6%E6%8A%A5%E5%91%8A.md)

---

## 1. 产品概述

### 1.1 产品定位

| 维度 | 描述 |
|---|---|
| **产品名称** | LinkFlow |
| **平台** | macOS 13.0 (Ventura) 及以上 |
| **语言/框架** | Swift 5.9+ / SwiftUI / AppKit |
| **一句话描述** | 一个极轻量级的 macOS 系统级 URL 编排器，伪装为默认浏览器，根据用户自定义规则将链接精准路由到指定浏览器及其 Profile |

### 1.2 核心问题

macOS 的"单一默认浏览器"机制无法满足多浏览器、多 Profile 的现代工作流需求。用户在日常工作中使用多个浏览器处理不同任务（开发调试用 Chrome、个人事务用 Safari、项目管理用 Arc），但每次点击外部链接只能跳转到单一默认浏览器。

### 1.3 解决方案

LinkFlow 注册自身为系统"默认浏览器"（伪装浏览器 / Pseudo-Browser），拦截所有 `http` / `https` 链接点击事件，根据用户配置的规则集，将 URL 智能分发到目标浏览器（含指定 Profile）。

### 1.4 技术架构总览

```mermaid
graph TD
    A["用户点击外部链接<br/>(邮件/Slack/微信/文档)"] --> B["macOS Launch Services"]
    B --> C["LinkFlow (默认浏览器)"]
    C --> D["URL 捕获<br/>Apple Events / GURL"]
    D --> E["URL 解析<br/>URLComponents"]
    E --> F["规则匹配引擎"]
    F -->|"匹配成功"| G["分发到目标浏览器<br/>NSWorkspace + Profile 参数"]
    F -->|"未匹配"| H["Fallback 兜底浏览器"]
    
    style C fill:#4A90D9,color:#fff
    style F fill:#E8744F,color:#fff
```

---

## 2. 功能需求

### F1: 伪装浏览器注册

> **目标**: 使 macOS 将 LinkFlow 识别为合法的浏览器应用，允许用户在系统设置中将其设为默认浏览器。

#### F1.1 Info.plist 静态声明

**必须配置的 `Info.plist` 字段：**

```xml
<!-- URL Schemes 注册 -->
<key>CFBundleURLTypes</key>
<array>
    <dict>
        <key>CFBundleURLName</key>
        <string>LinkFlow URL</string>
        <key>CFBundleURLSchemes</key>
        <array>
            <string>http</string>
            <string>https</string>
        </array>
        <key>CFBundleTypeRole</key>
        <string>Viewer</string>
    </dict>
</array>

<!-- 文档类型注册 (提升系统识别优先级) -->
<key>CFBundleDocumentTypes</key>
<array>
    <dict>
        <key>CFBundleTypeName</key>
        <string>HTML Document</string>
        <key>LSItemContentTypes</key>
        <array>
            <string>public.html</string>
            <string>public.xhtml</string>
        </array>
        <key>CFBundleTypeRole</key>
        <string>Viewer</string>
    </dict>
</array>

<!-- 最低系统版本 -->
<key>LSMinimumSystemVersion</key>
<string>13.0</string>
```

> [!IMPORTANT]
> 不需要内嵌 WebView 做兜底渲染。LinkFlow 的本质是转发器，不是内容渲染器。

#### F1.2 默认浏览器引导流程

**状态检测逻辑：**

```swift
// 检测 LinkFlow 是否为当前默认浏览器
func isDefaultBrowser() -> Bool {
    guard let defaultBrowserURL = NSWorkspace.shared.urlForApplication(
        toOpen: URL(string: "https://example.com")!
    ) else { return false }
    
    let myBundleURL = Bundle.main.bundleURL
    return defaultBrowserURL == myBundleURL
}
```

**引导行为规格：**

| 步骤 | 行为 | 实现细节 |
|---|---|---|
| 1. 启动自检 | 每次应用启动时检查默认浏览器状态 | 调用 `isDefaultBrowser()`，结果缓存到 `UserDefaults` |
| 2. 非默认提示 | 若非默认，在主界面展示醒目引导卡片 | SwiftUI 视图，包含"设为默认浏览器"按钮 |
| 3. 预确认弹窗 | 点击按钮后先弹出 `NSAlert` 说明 | 告知用户"接下来系统将弹出确认窗口，请点击确认" |
| 4. 跳转系统设置 | 打开系统设置的默认浏览器页面 | 使用深层链接 URL（见下表） |
| 5. 状态缓存 | 仅在以下时机重新检测：① 应用激活时 (`applicationDidBecomeActive`)、② 用户主动触发检测时。LinkFlow **不主动轮询**系统默认浏览器状态，以避免触发苹果的频率限制 |

**系统设置深层链接：**

| macOS 版本 | Deep Link URL |
|---|---|
| macOS 13+ (Ventura/Sonoma/Sequoia) | `x-apple.systempreferences:com.apple.Desktop-Settings.extension` |
| macOS 12 及更早 | `x-apple.systempreferences:com.apple.preference.general` |

> [!NOTE]
> 本项目最低支持 macOS 13，因此实际只需实现 macOS 13+ 的深层链接。保留旧版 URL 作为文档参考。

---

### F2: URL 拦截与生命周期

> **目标**: 捕获系统分发的每一个 URL 点击事件，完成解析，并传入路由引擎。

#### F2.1 事件捕获

```swift
// 在 AppDelegate 中注册 Apple Events 处理
func applicationDidFinishLaunching(_ notification: Notification) {
    NSAppleEventManager.shared().setEventHandler(
        self,
        andSelector: #selector(handleGetURL(event:replyEvent:)),
        forEventClass: AEEventClass(kInternetEventClass),
        andEventID: AEEventID(kAEGetURL)
    )
}

@objc func handleGetURL(event: NSAppleEventDescriptor, replyEvent: NSAppleEventDescriptor) {
    guard let urlString = event.paramDescriptor(forKeyword: keyDirectObject)?.stringValue,
          let url = URL(string: urlString) else { return }
    
    // 进入路由引擎
    RouterEngine.shared.route(url)
}
```

#### F2.2 URL 解析规格

**输入**: 原始 URL 字符串  
**输出**: 结构化 `ParsedURL` 对象

```swift
struct ParsedURL {
    let originalString: String   // 原始 URL 字符串
    let scheme: String           // "http" 或 "https"
    let host: String             // 例如 "github.com"
    let path: String             // 例如 "/user/repo/pulls"
    let queryItems: [URLQueryItem]? // 查询参数
    let fullDomain: String       // scheme + host，例如 "https://github.com"
}
```

**解析实现要求：**
- 使用 `URLComponents` 进行解析
- 对特殊字符（空格、中文、编码后的字符）做容错处理
- 对解析失败的 URL，**将原始 `absoluteString` 直接传递给 Fallback 浏览器**，不走规则匹配

---

### F3: 浏览器自动探测系统

> **目标**: 自动扫描系统中安装的真正浏览器，并识别 Chromium 系浏览器的 Profile。

#### F3.1 浏览器扫描算法 — "交集过滤法"

```mermaid
graph LR
    A["探测源 A<br/>支持 https 方案的应用"] --> C["取交集 A ∩ B"]
    B["探测源 B<br/>支持 public.html 的应用"] --> C
    C --> D["精细验证<br/>检查 web-browser 权利声明"]
    D --> E["最终浏览器列表"]
    
    style C fill:#5B9BD5,color:#fff
    style E fill:#70AD47,color:#fff
```

**扫描步骤：**

| 步骤 | 操作 | API / 方法 |
|---|---|---|
| 1 | 获取所有支持 `https` scheme 的应用列表 | `LSCopyApplicationURLsForURL(_:_:)` 或等效现代 API |
| 2 | 获取所有支持 `public.html` content type 的应用列表 | `LSCopyApplicationURLsForURL(_:_:)` 传入 `.html` 文件 URL |
| 3 | 对两个列表取交集 | 按 Bundle ID 比对 |
| 4 | （可选）检查应用 `Info.plist` 中是否含 `com.apple.developer.web-browser` 权利声明 | 读取 `Info.plist` 验证 |
| 5 | 排除自身 (`LinkFlow` 的 Bundle ID) | 过滤条件 |
| 6 | 提取浏览器信息 (名称、图标、Bundle ID、路径) | `Bundle` API |

**输出数据模型：**

```swift
struct DetectedBrowser: Identifiable, Codable, Hashable {
    let id: String              // Bundle ID, e.g. "com.google.Chrome"
    let name: String            // 显示名称, e.g. "Google Chrome"
    let path: URL               // 应用路径, e.g. /Applications/Google Chrome.app
    let icon: Data?             // 应用图标 (NSImage -> PNG Data)
    var profiles: [BrowserProfile]  // 可用的配置文件列表
}
```

#### F3.2 Chromium 系 Profile 自动解析

**支持的浏览器及其用户数据路径：**

| 浏览器 | Bundle ID | 用户数据目录 |
|---|---|---|
| Google Chrome | `com.google.Chrome` | `~/Library/Application Support/Google/Chrome/` |
| Microsoft Edge | `com.microsoft.edgemac` | `~/Library/Application Support/Microsoft Edge/` |
| Brave Browser | `com.brave.Browser` | `~/Library/Application Support/BraveSoftware/Brave-Browser/` |
| Arc | `company.thebrowser.Browser` | *(不解析 Profile；优先注入当前 Space 的新标签页)* |

**Profile 解析流程：**

```
1. 拼接路径: {用户数据目录}/Local State
2. 读取并解析 JSON
3. 访问 profile.info_cache 字典
4. 遍历每个 key (e.g. "Default", "Profile 1", "Profile 2")
   → 提取 name (显示名称)
   → 提取 last_used (最后活跃时间)
5. 构造 BrowserProfile 数组
```

**Profile 数据模型：**

```swift
struct BrowserProfile: Identifiable, Codable, Hashable {
    let id: String              // 目录名, e.g. "Profile 1"
    let displayName: String     // 用户自定义名称, e.g. "工作"
    let isDefault: Bool         // 是否为默认 Profile
}
```

**分发时携带 Profile 参数：**

```swift
func openInBrowser(_ url: URL, browser: DetectedBrowser, profile: BrowserProfile?) {
    if browser.id == "company.thebrowser.Browser" {
        // Arc: 优先向当前窗口的当前 Space 新建标签页
        if arcDispatcher.openInCurrentSpace(url) == false {
            // Arc 未运行时先拉起，等待恢复窗口后再注入标签页
            arcDispatcher.launchAndOpenInRestoredWindow(url)
        }
    } else if let profile = profile {
        // Chromium 系: 使用命令行参数指定 Profile
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        task.arguments = [
            "-na", browser.path.path,
            "--args",
            "--profile-directory=\(profile.id)",
            url.absoluteString
        ]
        try? task.run()
    } else {
        // Safari / Firefox 等: 直接使用 NSWorkspace
        NSWorkspace.shared.open(
            [url],
            withApplicationAt: browser.path,
            configuration: NSWorkspace.OpenConfiguration()
        )
    }
}
```

> [!TIP]
> **Arc 浏览器的特殊处理**: LinkFlow 不解析 Arc Profile，但会优先通过 Arc 的脚本接口把 URL 打开到“当前 Arc 窗口的当前 Space”中的新标签页；如果 Arc 尚未运行，则先拉起 Arc，等待其恢复已有窗口后再把 URL 注入为新标签页；只有当脚本链路失败时，才回退到普通应用打开。

> [!IMPORTANT]
> **Arc 自动化授权**: 首次使用 Arc 专用分发时，macOS 可能弹出“允许 LinkFlow 控制 Arc”的自动化权限提示。产品需要把这视为预期行为，并在失败时提供回退路径。

---

### F4: 路由引擎 (Router Engine)

> **目标**: 在极短时间内 (<5ms) 完成 URL 到目标浏览器的匹配决策。

#### F4.1 规则数据模型

```swift
struct RoutingRule: Identifiable, Codable {
    let id: UUID
    var name: String              // 规则名称, e.g. "GitHub → Chrome"
    var isEnabled: Bool           // 是否启用
    var matchMode: MatchMode      // 匹配模式
    var pattern: String           // 匹配模式串
    var targetBrowserId: String   // 目标浏览器 Bundle ID
    var targetProfileId: String?  // 目标 Profile ID (可选)
    var priority: Int             // 优先级 (数字小 = 优先级高)
    
    enum MatchMode: String, Codable, CaseIterable {
        case prefix  // 前缀匹配
        case regex   // 正则匹配
    }
}
```

#### F4.2 匹配算法

**匹配流程：**

```
输入: ParsedURL
输出: (DetectedBrowser, BrowserProfile?) 或 Fallback

1. 从内存规则库加载所有已启用规则, 按 priority 升序排列
2. 遍历规则列表:
   a. 若 matchMode == .prefix:
      → 检查 url.absoluteString.hasPrefix(rule.pattern)
   b. 若 matchMode == .regex:
      → 使用预编译的 NSRegularExpression / Regex 进行匹配
   c. 若匹配成功:
      → 根据 targetBrowserId 和 targetProfileId 查找浏览器
      → 执行分发, 结束流程
3. 若所有规则均未命中:
   → 执行 Fallback 逻辑
```

**性能要求：**

| 指标 | 目标值 |
|---|---|
| 单次匹配延迟 | < 5ms |
| 正则表达式编译时机 | 规则保存时预编译，缓存在内存中 |
| 正则安全性 | 使用 Swift Regex（O(n) 复杂度保证），防御 ReDoS |

#### F4.3 Fallback（兜底）策略

```swift
struct FallbackConfig: Codable {
    var fallbackBrowserId: String    // 默认兜底浏览器 Bundle ID
    var fallbackProfileId: String?   // 兜底浏览器的 Profile (可选)
}
```

**规则：**
- 默认 Fallback 浏览器为 Safari (`com.apple.Safari`)
- 用户可以在设置中修改 Fallback 浏览器
- 若 Fallback 浏览器已被卸载，自动回退到 Safari

#### F4.4 配置即时生效机制

```mermaid
sequenceDiagram
    participant UI as SwiftUI 配置页
    participant Store as RuleStore (@Observable)
    participant Engine as RouterEngine
    participant Disk as JSON 文件
    
    UI->>Store: 用户修改规则
    Store->>Disk: 持久化到 JSON 文件
    Store->>Engine: 通过 @Published / Combine 通知更新
    Engine->>Engine: 重新编译正则缓存, 更新内存规则
    Note over Engine: 即时生效，无需重启
```

**实现要求：**
- 数据持久化：使用 `Codable` + JSON 文件存储，路径为 `~/Library/Application Support/LinkFlow/rules.json`
- 内存镜像：`RouterEngine` 在内存中维持活跃规则副本
- 变更通知：使用 Swift `Observation` 框架（macOS 14+）或 `Combine` 的 `PassthroughSubject`（macOS 13 兼容）
- 正则预编译：规则变更时重新编译正则表达式并缓存

---

### F5: 数据持久化

#### F5.1 完整数据模型

```swift
/// 应用的完整配置数据
struct AppConfiguration: Codable {
    var rules: [RoutingRule]              // 路由规则列表
    var fallback: FallbackConfig          // 兜底配置
    var ruleGroups: [RuleGroup]           // 规则分组
    var isInterceptionEnabled: Bool       // 全局拦截开关
    var recentURLs: [RecentURL]           // 最近拦截的 URL 历史
}

struct RuleGroup: Identifiable, Codable {
    let id: UUID
    var name: String            // 分组名称, e.g. "开发", "社交", "金融"
    var ruleIds: [UUID]         // 组内规则 ID 列表
    var icon: String            // SF Symbol 名称

    /// 维护逻辑：由 `RuleStore` 负责在以下场景中自动同步：
    /// - 规则被删除时：从所有分组的 `ruleIds` 中移除该 ID
    /// - 规则在分组间移动时：从原分组移除，添加到目标分组
}

struct RecentURL: Identifiable, Codable {
    let id: UUID
    let url: String
    let matchedRuleName: String      // 命中的规则名称，Fallback 时为 `"__fallback__"`（非 nil）
    let targetBrowserName: String
    let timestamp: Date
}
```

#### F5.2 存储规范

| 项目 | 规格 |
|---|---|
| 存储格式 | JSON (UTF-8) |
| 存储路径 | `~/Library/Application Support/LinkFlow/rules.json` |
| 读取方式 | `FileHandle` 或标准 `Data(contentsOf:)`（30KB 级 JSON 文件无需 mmap） |
| 写入策略 | 每次配置变更时原子写入 (`Data.write(to:options:.atomic)`) |
| 历史记录上限 | `recentURLs` 默认 50 条，用户可在通用设置中调整（范围 10~200），FIFO 淘汰 |

> [!WARNING]
> 不使用 Core Data、SQLite 或其他重型数据库。扁平化 JSON 文件足以满足需求，且更符合轻量级定位。

---

## 3. UI/UX 设计规范

### 3.1 设计语言

> **风格定义**: 苹果原生系统风格 + Notion 极简美学的融合

#### 视觉规范表

| 设计元素 | 规范 | 实现方式 |
|---|---|---|
| **色调** | 跟随系统 Accent Color + 单色调辅助 + 低饱和度点缀色 | 自定义 `Color` 扩展，全面支持 Dark Mode |
| **边框** | 1px 极细边框 | `.overlay(RoundedRectangle(cornerRadius: 8).stroke(Color.separator, lineWidth: 1))` |
| **阴影** | 内阴影 (Inner Shadow) 营造纸张凹陷感 | `.foregroundStyle(...).innerShadow(...)` |
| **图标** | SF Symbols，单线型描边风格 | `.symbolRenderingMode(.monochrome)` |
| **字体** | 系统字体 (SF Pro) | `.font(.system(..., design: .rounded))` |
| **圆角** | 统一 8pt | `RoundedRectangle(cornerRadius: 8)` |
| **间距** | 内间距 12pt, 元素间距 8pt | 使用设计系统常量 |
| **动效** | 微交互动画，响应用户操作 | `.animation(.spring(), value: ...)` |

#### 设计系统常量

> 设计原则：基准间距单位为 4pt，圆角为 2× 基准，边框为 1/4 基准，其他按倍数递增。

```swift
enum DesignTokens {
    // 间距 — 基准 4pt，倍数递增
    static let spacingXS: CGFloat = 4   // 1× 基准
    static let spacingSM: CGFloat = 8   // 2× 基准
    static let spacingMD: CGFloat = 12  // 3× 基准
    static let spacingLG: CGFloat = 16  // 4× 基准
    static let spacingXL: CGFloat = 24  // 6× 基准

    // 圆角 — 2× 基准
    static let cornerRadius: CGFloat = 8
    static let cornerRadiusLG: CGFloat = 12

    // 边框 — 1/4 基准
    static let borderWidth: CGFloat = 1

    // 动画
    static let animationDefault: Animation = .spring(duration: 0.3)
}
```

---

### 3.2 Menu Bar 交互 (主入口)

> **组件**: `MenuBarExtra` (macOS 13+)  
> **图标**: 自定义 SF Symbol 风格单线描边图标

#### 3.2.1 图标状态

| 状态 | 视觉表现 | 触发条件 |
|---|---|---|
| **活跃** | 实心图标，跟随系统 Accent Color | `isInterceptionEnabled == true` 且为默认浏览器 |
| **暂停** | 空心/描边图标，灰色 | `isInterceptionEnabled == false` |
| **异常** | 图标附带小红点 | 非默认浏览器，或 Fallback 浏览器不可用 |

#### 3.2.2 Popover 内容结构

```
┌──────────────────────────────────┐
│  LinkFlow                    ●   │  ← 应用名 + 总开关 (Toggle)
├──────────────────────────────────┤
│  [最近路由]                        │  ← Section 标题（"拦截"为内部术语，对外展示为"路由"）
│  ┌────────────────────────────┐  │
│  │ github.com/user/repo      │  │  ← 最近 URL 1 → Chrome (工作)
│  │ notion.so/workspace       │  │  ← 最近 URL 2 → Arc
│  │ mail.google.com           │  │  ← 最近 URL 3 → Safari
│  └────────────────────────────┘  │
├──────────────────────────────────┤
│  [打开配置...]                     │  ← 点击打开独立配置窗口
│  [退出 LinkFlow]                  │
└──────────────────────────────────┘
```

**交互要求：**
- 点击 Menu Bar 图标 → 显示 Popover（非独立窗口）
- 最近拦截列表显示最近 5 条记录
- 每条记录显示：缩略 URL + 命中规则/Fallback + 目标浏览器名称
- 点击某条记录 → 使用相同规则重新打开该 URL
- "打开配置" → 打开独立的配置窗口

---

### 3.3 配置窗口 (Settings Window)

> **布局**: `NavigationSplitView` 三栏式布局

#### 3.3.1 整体布局

```
┌─────────────┬────────────────────────────────────────┐
│  侧边栏      │  详情区                                  │
│             │                                        │
│  [全部规则]  │  ┌──── 规则卡片 (Notion Block 风格) ────┐ │
│  [开发]     │  │ GitHub → Chrome (工作)              │ │
│  [社交]     │  │ [前缀] https://github.com/          │ │
│  [金融]     │  │ = 拖拽排序手柄        [编辑] [删除]  │ │
│             │  └────────────────────────────────────┘ │
│  ──────────  │  ┌──── 规则卡片 ─────────────────────┐ │
│  [通用设置]  │  │ Jira → Edge (企业)                 │ │
│  [关于]     │  │ [正则] .*jira.*PR-.*               │ │
│             │  │ =                    [编辑] [删除]  │ │
│             │  └────────────────────────────────────┘ │
│             │                                        │
│             │  [+ 添加新规则]                          │
└─────────────┴────────────────────────────────────────┘
```

#### 3.3.2 侧边栏

| 条目 | 行为 |
|---|---|
| 全部规则 | 显示所有规则（不分组） |
| 自定义分组 (开发/社交/金融等) | 只显示该分组内的规则 |
| 通用设置 | 显示 Fallback 配置、默认浏览器状态、全局开关 |
| 关于 | 显示应用版本信息 |

#### 3.3.3 规则卡片交互

| 操作 | 行为 |
|---|---|
| **点击卡片** | 原地展开编辑模式 (Inline Editing)，不弹窗 |
| **拖拽手柄** | 拖拽排序，决定规则优先级（位置靠前 = 优先级高） |
| **编辑按钮** | 进入编辑模式 |
| **删除按钮** | 确认后删除规则 |
| **启用/禁用** | 每条规则右侧有 Toggle 开关 |

#### 3.3.4 规则编辑表单

**编辑字段：**

| 字段 | 类型 | 说明 |
|---|---|---|
| 规则名称 | `TextField` | 用户自定义标识名 |
| 匹配模式 | `Picker` (Segmented) | 前缀匹配 / 正则匹配 |
| 匹配模式串 | `TextField` | URL 前缀或正则表达式 |
| 目标浏览器 | `Picker` (Dropdown) | 从自动探测列表中选择 |
| 目标 Profile | `Picker` (Dropdown) | 从所选浏览器的 Profile 列表中选择 (可选) |
| 分组 | `Picker` (Dropdown) | 选择所属分组 |

**正则表达式验证：**
- 在用户输入正则表达式时实时验证语法合法性
- 无效正则显示红色边框 + 错误提示
- 提供"测试 URL"输入框，实时显示匹配结果

#### 3.3.5 通用设置页

| 设置项 | 类型 | 说明 |
|---|---|---|
| 默认浏览器状态 | 状态指示 + 引导按钮 | 显示当前是否为默认浏览器，提供"设为默认"入口 |
| 兜底浏览器 | `Picker` | 选择未匹配规则时使用的浏览器 |
| 兜底 Profile | `Picker` | 兜底浏览器的 Profile (可选) |
| 全局拦截开关 | `Toggle` | 关闭后所有 URL 直接走 Fallback |
| 开机自启 | `Toggle` | 是否登录时自动启动 |
| 历史记录上限 | `Stepper` | 最近拦截历史的保存数量 (默认 50) |

---

## 4. 非功能性要求

### 4.1 性能指标

| 指标 | 目标值 | 测量方法 |
|---|---|---|
| **Idle CPU 占用** | 0% | Instruments → Time Profiler |
| **内存占用** (常驻) | ≤ 30MB | Instruments → Allocations |
| **冷启动时间** | ≤ 50ms (到首次 URL 分发) | `os_signpost` 打点 |
| **单次路由延迟** | ≤ 5ms | 规则匹配计时 |
| **连续 100 次快速分发** | 无丢失、无卡顿 | 自动化压力测试 |

### 4.2 内存管理策略

| 策略 | 实现方式 |
|---|---|
| UI 懒加载 | 配置窗口仅在用户打开时实例化 SwiftUI View |
| 资源回收 | 配置窗口关闭时释放图像资源和缓存 |
| 轻量存储 | JSON 文件 + Memory-Mapped I/O |
| 无后台 UI | 常驻状态仅保留 AppKit 代理 + Menu Bar 图标 |

### 4.3 CPU 调度策略

| 策略 | 实现方式 |
|---|---|
| 事件驱动 | 通过 `NSAppleEventManager` 监听 URL 事件，无轮询 |
| 正则安全 | 使用 Swift Regex（O(n) 复杂度），防御 ReDoS |
| 休眠模式 | 无 URL 事件时应用处于 Suspended State |

### 4.4 兼容性矩阵

| 维度 | 支持范围 |
|---|---|
| macOS 版本 | 13.0 (Ventura) 及以上 |
| 芯片架构 | Apple Silicon (M1/M2/M3/M4) + Intel |
| 沙盒模式 | 非沙盒 (需要访问其他浏览器的 Profile 数据) |
| 分发方式 | 直接分发 (.dmg / .zip)，非 App Store |

> [!CAUTION]
> 由于需要读取 `~/Library/Application Support/` 下其他应用的 Profile 数据，LinkFlow **不能** 在 App Store 沙盒环境中运行。应通过开发者签名 + 公证 (Notarization) 方式分发。

---

## 5. 错误处理与边界条件

### 5.1 错误场景处理表

| 场景 | 检测方式 | 处理逻辑 |
|---|---|---|
| URL 解析失败 | `URLComponents` 返回 nil | 直接走 Fallback 浏览器打开原始字符串 |
| 目标浏览器已卸载 | 分发前检查 `FileManager.fileExists` | 使用 Fallback 浏览器 + 通知用户规则失效 |
| Fallback 浏览器不可用 | 启动时校验 | 自动回退到 Safari，Menu Bar 图标显示异常状态 |
| Profile 目录被删除 | 解析 `Local State` 时容错 | 忽略无效 Profile，使用浏览器默认 Profile |
| 正则表达式语法错误 | 编辑时实时校验 | 禁止保存无效规则，红色高亮提示 |
| 非默认浏览器状态 | 启动时 + 配置变更时检测 | 显示引导卡片/横幅提示 |
| 连续快速点击 URL | 事件队列串行处理 | 保证顺序分发，不丢失 |
| 权限被撤销 | `applicationDidBecomeActive` 时检测 | 重新显示默认浏览器引导 |

---

## 6. 项目文件结构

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
│   │   │   ├── SettingsWindow.swift        # 配置窗口主体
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
│   │   └── ColorExtensions.swift          # 颜色扩展 (Dark Mode)
│   └── Resources/
│       └── Assets.xcassets                # 图标资源
```

---

## 7. 开发里程碑

### Phase 1: 内核开发 (MVP)

> 完成最小可运行的 URL 拦截与分发功能

| 任务 | 产出 |
|---|---|
| 配置 `Info.plist` 浏览器注册 | LinkFlow 可出现在系统默认浏览器列表中 |
| 实现 `AppDelegate` + Apple Events URL 拦截 | 能接收系统分发的 URL |
| 实现 `RouterEngine` 基础匹配 (前缀 + 正则) | 能根据规则匹配 URL |
| 实现 `URLDispatcher` 分发逻辑 | 能打开目标浏览器 (含 Profile 参数) |
| 实现 `RuleStore` JSON 持久化 | 规则可存储和加载 |
| 实现 Fallback 逻辑 | 未匹配 URL 有兜底处理 |

### Phase 2: 浏览器发现系统

| 任务 | 产出 |
|---|---|
| 实现 `BrowserScanner` 交集过滤算法 | 自动探测已安装浏览器 |
| 实现 `ProfileParser` Chromium Profile 解析 | 自动识别 Chrome/Edge/Brave 的 Profile |
| Arc 浏览器特殊处理 | 优先复用当前 Arc Space 新建标签页；未运行时先拉起再注入标签页 |

### Phase 3: UI 构建

| 任务 | 产出 |
|---|---|
| 实现 `MenuBarExtra` + Popover | Menu Bar 图标 + 快捷操作面板 |
| 实现配置窗口 `NavigationSplitView` 布局 | 分栏式配置界面 |
| 实现规则卡片 + Inline Editing | Notion 风格的规则管理 |
| 实现规则拖拽排序 | 通过拖拽调整优先级 |
| 实现正则实时验证 + 测试 URL | 用户配置正则时获得即时反馈 |
| 实现默认浏览器引导流程 | 新用户引导设置 |
| 实现 Dark Mode 全面适配 | 深色模式完美支持 |
| 实现 Notion 风格视觉语言 | 极细边框、内阴影、单线图标 |

### Phase 4: 性能优化与测试

| 任务 | 产出 |
|---|---|
| UI 懒加载优化 | 配置窗口按需加载 |
| 内存占用优化至 ≤ 30MB | 通过 Instruments 验证 |
| 冷启动优化至 ≤ 50ms | 通过 `os_signpost` 验证 |
| 多浏览器共存测试 | Chrome + Edge + Safari + Arc + Firefox 场景 |
| 特殊 URL 处理测试 | 含特殊字符、中文、长路径的 URL |
| 连续快速点击压力测试 | 100 次快速 URL 分发稳定性 |
| Intel / Apple Silicon 兼容测试 | 双架构验证 |

---

## 8. 验收标准 (Definition of Done)

- [ ] LinkFlow 可在 macOS 系统设置中被选为默认浏览器
- [ ] 外部应用 (邮件/Slack/微信) 中点击链接可被 LinkFlow 正确拦截
- [ ] 前缀匹配和正则匹配均可正确路由 URL
- [ ] 自动探测系统中所有已安装的浏览器 (排除非浏览器应用)
- [ ] 正确解析 Chrome/Edge/Brave 的多 Profile 并支持指定 Profile 打开
- [ ] Arc 浏览器在已运行时可把 URL 打开到当前 Space 的新标签页
- [ ] Arc 浏览器在未运行时可被拉起，并在恢复后的现有窗口中新增标签页打开 URL
- [ ] Fallback 逻辑在无规则匹配时正确执行
- [ ] Menu Bar Popover 显示最近拦截历史并支持重新打开
- [ ] 配置窗口支持规则的增删改查、拖拽排序和 Inline Editing
- [ ] 规则编辑中正则表达式实时校验并提供测试功能
- [ ] 配置修改即时生效，无需重启应用
- [ ] Dark Mode 全面适配
- [ ] Idle CPU 占用 0%，内存 ≤ 30MB
- [ ] 连续快速 100 次 URL 分发无丢失
