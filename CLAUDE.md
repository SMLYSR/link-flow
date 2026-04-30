# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 项目概述

LinkFlow 是一个 macOS 系统级 URL 编排器。它将自己注册为默认浏览器，拦截所有 `http`/`https` 点击事件，按照用户自定义规则将 URL 智能分发到指定浏览器（含 Profile）。

- **技术栈**: Swift 5.9+ / SwiftUI / AppKit / macOS 13.0+
- **产品形态**: Menu Bar Extra Agent App（非沙盒、Direct Distribution）
- **零第三方依赖**: 所有功能基于 Apple 原生框架实现

## 常用命令

### 初始化与构建验证
```bash
bash init.sh
```

### 本地构建
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild build \
  -project LinkFlow.xcodeproj \
  -scheme LinkFlow \
  -destination 'platform=macOS'
```

### 代码检查
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
swiftlint lint --strict --no-cache LinkFlow LinkFlowTests
```

### 运行测试（非沙箱环境）
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild test \
  -project LinkFlow.xcodeproj \
  -scheme LinkFlow \
  -destination 'platform=macOS'
```
> 注意：在沙箱环境下 `xcodebuild test` 会因 `testmanagerd.control` 权限限制失败。测试应使用非沙箱环境执行。

### 单项测试
```bash
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild test \
  -project LinkFlow.xcodeproj \
  -scheme LinkFlow \
  -destination 'platform=macOS' \
  -derivedDataPath .build/DerivedData-test \
  -only-testing:LinkFlowTests/SomeTestClass
```

### 发布打包
```bash
# 生成 Release Archive
script/archive_release.sh .build/archives/LinkFlow.xcarchive

# 生成 DMG
script/package_dmg.sh .build/archives/LinkFlow.xcarchive .build/dmg/LinkFlow.dmg
```

## 架构概述

### 四层模块结构

```
LinkFlow/
├── App/              # 应用入口层：@main、AppDelegate、Apple Events 注册
├── Core/             # 核心引擎层：RouterEngine、URLDispatcher、BrowserScanner（纯逻辑，无 UI 依赖）
├── Models/           # 数据模型层：RoutingRule、DetectedBrowser、AppConfiguration（零依赖）
├── Storage/          # 持久化层：RuleStore（JSON 文件原子读写）
├── Views/            # 表现层：SwiftUI 视图（MenuBar、Settings）
├── DesignSystem/    # 设计系统：DesignTokens、ColorExtensions
└── LinkFlowTests/   # 单元测试
```

### 强制依赖方向

**`App → Views/Core → Storage → Models`**

| 规则 | 说明 |
|---|---|
| **Models 零依赖** | 不得 import 项目内其他模块，仅依赖 Foundation |
| **Core 禁止 UI** | 不得 import SwiftUI，仅依赖 Foundation + AppKit |
| **Views 禁止系统 API** | 不得直接调用 NSWorkspace/Process/Launch Services，须通过 Core 层 |
| **Storage 单向** | 仅被 Core 和 Views 引用，不得反向引用 |

### URL 分发决策

- **Chromium 系**（Chrome/Edge/Brave）+ Profile → `Process` + `--profile-directory` CLI
- **Arc** → AppleScript 优先（向当前 Space 注入新标签页），失败后回退到 `NSWorkspace.open`
- **其他浏览器** → `NSWorkspace.shared.open(_:withApplicationAt:configuration:)`

## 关键文件

| 文件 | 作用 |
|---|---|
| `feature_list.json` | 功能进度真实来源，状态：`passing`/`in_progress`/`not_started`/`blocked` |
| `AGENTS.md` | AI 代理的开发规约与约束，必须完整阅读后再开工 |
| `doc/ARCHITECTURE.md` | 技术方案完整文档（分包、API 选型、数据流、测试用例） |
| `doc/PRODUCT.md` | 产品需求文档（功能规格、UI/UX） |
| `session-handoff.md` | 会话交接记录，恢复工作时优先阅读 |
| `LinkFlow/App/AppDelegate.swift` | Apple Event 注册、URL 拦截入口 |
| `LinkFlow/Core/RouterEngine.swift` | 规则匹配引擎（前缀/正则，按 priority 排序） |
| `LinkFlow/Core/URLDispatcher.swift` | URL 分发执行器 |
| `LinkFlow/Storage/RuleStore.swift` | 配置持久化（路径：`~/Library/Application Support/LinkFlow/rules.json`） |

## 开发工作流

1. 从 `feature_list.json` 中选择状态为 `not_started` 的功能
2. 严格实现该功能，不触碰无关代码
3. 运行 `swiftlint lint --strict` + 构建 + 测试验证
4. 更新 `feature_list.json` 状态为 `passing` 并附上证据
5. 提交变更（消息中引用功能 ID）

> 详见 `AGENTS.md` 完整工作流程说明。

## 重要约束

- **禁止沙盒**: LinkFlow 需要访问 `~/Library/Application Support/` 下其他浏览器的 Profile 数据
- **正则引擎**: 必须使用 `try Regex(pattern)` 运行时构造，禁止字面量语法和 NSRegularExpression
- **串行 URL 处理**: URL 事件通过串行队列处理，保证顺序分发、不丢失
- **LSUIElement = YES**: Menu Bar Agent App 形态，运行时不在 Dock 显示
- **Info.plist 必须声明**: `CFBundleURLTypes`（http/https 注册）+ `CFBundleDocumentTypes`（public.html）