# LinkFlow

LinkFlow 是一个面向 macOS 的系统级 URL 编排器。它把自己注册成默认浏览器，接管所有 `http` / `https` 点击事件，再按照你定义的规则，把链接分发到指定浏览器或指定 Profile。

它解决的是 macOS “一次只能有一个默认浏览器”的限制，适合把开发、工作、个人和企业环境拆到不同浏览器或不同账号体系里。

## 现在这版已经实现了什么

- 系统默认浏览器接管：可注册为默认浏览器，接收 `http` / `https` 与 HTML 打开请求。
- 规则路由引擎：支持前缀匹配和运行时构造的正则匹配，按优先级顺序命中。
- 串行 URL 处理：连续点击链接时按顺序处理，避免乱序和丢失。
- 智能兜底：规则未命中、目标浏览器缺失或解析失败时，自动回退到兜底浏览器。
- Chromium Profile 分发：Chrome、Edge、Brave 支持直达指定 Profile。
- Arc 专用分发：优先向当前 Arc Space 注入新标签页，失败时再安全回退。
- 浏览器发现：自动扫描系统中可处理 `https` 与 `public.html` 的浏览器，并解析 Chromium Profiles。
- 菜单栏工作流：提供拦截开关、最近拦截记录、快速打开设置等常驻入口。
- 三栏设置窗口：支持规则列表、规则分组、规则编辑、通用设置、关于页。
- 默认浏览器引导：检测当前默认浏览器状态，并提供引导与确认流程。
- 发布产物：可生成 Release `.xcarchive`，并进一步打包为可安装的 `.dmg`。
- 单实例保护：如果 LinkFlow 已在运行，再次强制启动时会提示并阻止重复实例继续启动。

## 支持情况

### 已验证浏览器

- Safari
- Google Chrome
- Microsoft Edge
- Brave
- Arc

### Profile 能力

- Chrome / Edge / Brave：支持 `--profile-directory` 定向打开指定 Profile
- Safari / Arc：不使用 Profile 分发

## 适合的使用场景

- 开发环境里的链接固定进入 Chrome 的独立开发 Profile
- 公司 OAuth / 企业后台固定进入 Edge 或办公浏览器
- 个人链接默认走 Safari
- 需要沉浸式空间管理的链接优先进入 Arc
- 某些域名、路径或正则模式始终进入特定浏览器

## 产品形态

- 轻量 Menu Bar App，运行时不在 Dock 中常驻展示
- 非沙盒分发，直接访问本机浏览器安装信息和 Chromium Profile 数据
- 最近拦截历史会保存在 `~/Library/Application Support/LinkFlow/rules.json`

## 本地开发

### 环境要求

- macOS 13.0 Ventura 及以上
- Xcode 16.x
- Swift 5.9+

### 初始化

```bash
bash init.sh
```

这个脚本会执行项目初始化检查，并验证当前工程能否正常构建。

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

## 打包发布

### 生成 Release Archive

```bash
script/archive_release.sh .build/archives/LinkFlow.xcarchive
```

### 生成 DMG

```bash
script/package_dmg.sh \
  .build/archives/LinkFlow.xcarchive \
  .build/dmg/LinkFlow.dmg
```

DMG 会包含：

- `LinkFlow.app`
- `Applications` 快捷入口

## 技术实现

- 语言：Swift 5.9+
- UI：SwiftUI + AppKit
- 架构：`App / Core / Models / Storage / Views / DesignSystem`
- 路由：纯 Core 逻辑，UI 与系统调用解耦
- 持久化：JSON 原子写入 + 内存镜像

## 当前状态

截至 `2026-04-30`，主功能与发布链路已经全部跑通，`feature_list.json` 中的 54 个任务均已验证通过。项目当前处于“可本地构建、可归档、可打包 DMG、可人工回归”的完成状态。
