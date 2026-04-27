# Bug Report

## 标题

LinkFlow 作为 Menu Bar 应用运行时仍显示 Dock 图标，不符合“仅在 Menu Bar 中显示”的产品预期

## 现象

当前 LinkFlow 运行后，除了菜单栏图标之外，还会以普通前台应用身份出现在 Dock 中。

这与产品定位不符。LinkFlow 的主入口应是 `MenuBarExtra`，默认运行态不应在 Dock 中占据一个应用图标位。

## 复现路径

1. 启动 LinkFlow。
2. 观察系统菜单栏，能看到 LinkFlow 的 Menu Bar 图标。
3. 同时观察 Dock，会发现 LinkFlow 也以普通应用图标形式出现。
4. 如果打开设置窗口，当前运行态还会表现为标准前台应用，拥有完整 app menu，而不是 Dockless 的菜单栏 agent。

## 影响范围

- 日常常驻运行体验
- 产品“极轻量系统级 URL 编排器”的感知
- 菜单栏应用的系统一致性
- 用户对“是否仍是普通桌面应用”的理解

## 定位结果

核心线索位于：

- [LinkFlowApp.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/App/LinkFlowApp.swift:8)
- [Info.plist](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Info.plist:1)

当前 `LinkFlowApp` 已经改成了纯 `MenuBarExtra` 入口，但 `Info.plist` 中没有声明 `LSUIElement = YES`。

这意味着系统仍会把 LinkFlow 当作普通前台应用，而不是菜单栏 agent app。仅使用 `MenuBarExtra` 本身，并不会自动隐藏 Dock 图标。

## 为什么会发生

### 1. 缺少菜单栏 agent 所需的 Info.plist 声明

对于“只显示在菜单栏、不显示在 Dock”的 macOS 应用，通常需要在 `Info.plist` 中声明：

- `LSUIElement = YES`

当前产物和源码 `Info.plist` 都没有这个键，因此系统采用的是普通应用行为。

### 2. 现有实现只完成了 UI 入口迁移，没有完成进程形态迁移

当前代码已经把入口改为：

- `MenuBarExtra { ... }`

但这只说明 UI 主入口在菜单栏，不代表进程会自动变成 Dockless accessory/agent app。

换句话说：

- “入口在菜单栏” 已完成
- “运行形态是菜单栏应用而非普通前台 App” 还没有完成

## 证据

### 代码证据

- [LinkFlowApp.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/App/LinkFlowApp.swift:8) 当前只声明了 `MenuBarExtra`
- [Info.plist](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Info.plist:1) 当前没有 `LSUIElement`

### 构建产物证据

使用现有产物 `.build/DerivedData-p4-008-build/Build/Products/Debug/LinkFlow.app` 检查其 `Contents/Info.plist`，同样未包含 `LSUIElement`。

### 运行证据

2026-04-27 本地启动现有 Debug 产物后：

- `pgrep -fl '/LinkFlow.app/Contents/MacOS/LinkFlow'` 命中了运行中的 LinkFlow 进程
- Computer Use 的运行态快照显示，LinkFlow 以标准前台应用形式存在
- 快照中能看到标准窗口 `全部规则`
- 同时存在完整 app menu：`LinkFlow / Edit / View / Window / Help`

这说明当前进程形态并不是“仅菜单栏”的 agent app，而是普通前台应用行为。Dock 图标出现与这一状态一致。

### 基线说明

按仓库流程执行 `bash init.sh` 时，本次环境没有干净通过，失败点为：

- `accessing build database ... build.db: disk I/O error`

这更像当前本地构建环境异常，不是 Dock 图标问题的根因。因为即使不依赖这次 clean build，现有已构建产物的 `Info.plist` 和运行态也已经足够复现并解释该问题。

## 修复方案

### 推荐方案

在 [Info.plist](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Info.plist:1) 中补上：

- `LSUIElement = YES`

这样 LinkFlow 会以菜单栏 agent app 运行，默认不再出现在 Dock 中。

### 配套检查

修复 `LSUIElement` 后，还应验证以下行为仍然成立：

1. LinkFlow 启动后只显示菜单栏图标，不显示 Dock 图标
2. 打开设置窗口时，窗口仍能正常前置和交互
3. URL 拦截、Menu Bar Popover、设置窗口 presenter 都不受影响
4. 若设置窗口需要前置激活，必要时确认现有 presenter 是否还需要显式 `activate` 行为

### 可选兜底

如果仅加 `LSUIElement` 后发现设置窗口前置行为异常，再评估是否补充：

- `NSApplication.shared.setActivationPolicy(.accessory)` 之类的运行态约束
- 或在打开设置窗口时显式激活应用

但第一优先级仍应是先补齐 `Info.plist` 的 `LSUIElement`，因为这才是 Dock 图标问题的主因。

## 建议补充验证

至少补以下验证：

1. 构建产物 `Info.plist` 包含 `LSUIElement = YES`
2. 启动应用后，菜单栏图标存在且 Dock 中不出现 LinkFlow
3. 打开设置窗口后，仍然不出现 Dock 图标
4. 关闭设置窗口后，应用继续只在菜单栏常驻

## 结论

这是一个菜单栏应用进程形态配置缺失问题。当前 LinkFlow 虽然已经使用 `MenuBarExtra` 作为入口，但由于 `Info.plist` 未声明 `LSUIElement = YES`，系统仍把它作为普通前台应用运行，因此出现了不应该存在的 Dock 图标。修复应优先集中在应用 plist 配置，并回归验证设置窗口在 Dockless 运行态下仍然可用。
