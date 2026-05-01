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

## 架构约束

**依赖方向**: `App → Views/Core → Storage → Models`

| 规则 | 说明 |
|---|---|
| Models 零依赖 | 仅 Foundation |
| Core 禁止 UI | 仅 Foundation + AppKit |
| Views 禁止系统 API | 须通过 Core 层中转 |
| Storage 单向 | 仅被引用，不得反向 |

**正则引擎**: 强制 `try Regex(pattern)`，禁止字面量 / `NSRegularExpression`

**URL 分发**:
- Chromium + Profile → `Process --profile-directory`
- Arc → AppleScript（Space 注入）→ `NSWorkspace`
- 其他 → `NSWorkspace.shared.open`

## 关键文件

| 文件 | 作用 |
|---|---|
| `feature_list_phase*.json` | 功能进度真实来源，状态：`passing`/`in_progress`/`not_started`/`blocked` |
| `AGENTS.md` | AI 代理的开发规约与约束，必须完整阅读后再开工 |
| `doc/ARCHITECTURE.md` | 技术方案完整文档（分包、API 选型、数据流、测试用例） |
| `doc/PRODUCT.md` | 产品需求文档（功能规格、UI/UX） |
| `session-handoff.md` | 会话交接记录，恢复工作时优先阅读 |
| `LinkFlow/App/AppDelegate.swift` | Apple Event 注册、URL 拦截入口 |
| `LinkFlow/Core/RouterEngine.swift` | 规则匹配引擎（前缀/正则，按 priority 排序） |
| `LinkFlow/Core/URLDispatcher.swift` | URL 分发执行器 |
| `LinkFlow/Storage/RuleStore.swift` | 配置持久化（路径：`~/Library/Application Support/LinkFlow/rules.json`） |

## 开发工作流

1. 从 `feature_list_phase*.json` 选择 `not_started` 功能
2. 开工前：阅读 `AGENTS.md` → `doc/ARCHITECTURE.md` → `doc/PRODUCT.md` → `bash init.sh`
3. 仅实现该功能，不触碰无关代码
4. 验证：`swiftlint lint --strict` + 构建 + 测试
5. 阅读`feature_index.md`查看阶段任务完成情况并访问具体任务目录`feature_list_phase*.json`查看任务详情
6. 更新 `feature_list_phase*.json` → `passing` + 证据 → 提交（引用功能 ID）
7. **阅读 `session-handoff.md`** — 了解上一次会话的进展和决策。
8. 在人工回归测试阶段，当人工报告问题后先根据描述定位bug，若bug成立则在`doc/report/`下创建bug报告，其中应包含现象描述、复现路径、影响范围、定位结果、证据、修改方案提供人工review，人工同意后在对应的`feature_list_phase*.json`中创建行的任务并标记为`not_started`等待修复。

## 核心铁律

在实现功能时，必须遵循以下工作流程：

1. 从 `feature_list_phase*.json` 中选择一个状态为 `"not_started"` 的功能。
2. **仅实现该功能**。不要触碰与所选功能无关的代码。
3. 通过运行 `swiftlint lint --strict` 并测试行为来验证功能是否正常工作。
4. 更新 `feature_list_phase*.json` — 将功能状态设置为 `"passing"` 并添加证据。
5. 提交更改，并附上引用功能 ID 的消息。
6. **只有在此之后** 才能转到下一个功能。


## 设计系统

- 所有视觉和 UI 决策均定义在 `doc/DESIGN.md` 中。
- 实现任何 UI 功能前，必须先阅读 `doc/DESIGN.md`。
- 不要偏离设计系统中的颜色、字体、间距、圆角、阴影和动效规范。
- 如需调整，必须经过 `/design-consultation` 流程并更新 `doc/DESIGN.md`。

## 重要约束

- **非沙盒**: 需要访问 `~/Library/Application Support/` 下其他浏览器 Profile 数据
- **串行 URL**: 通过 `DispatchQueue.serial` 处理，保证顺序不丢失
- **LSUIElement = YES**: Menu Bar Agent App，不显示在 Dock
- **Info.plist**: 必须声明 `CFBundleURLTypes`（http/https）+ `CFBundleDocumentTypes`（public.html）

## 会话交接

恢复工作时，请阅读 `session-handoff.md` 获取上一次会话的背景信息。完成会话后，将其更新为：

- 完成并验证了什么
- 剩下什么
- 任何阻碍或做出的决定
- 被修改的文件或功能