# BUG-REPORT

> 报告时间：2026-04-30 16:44:14

## 标题

默认浏览器引导等嵌入式场景中的 App Icon 仍按方形画布显示，缺少符合 macOS 规范的圆角裁切

## 现象

- 用户在“将 LinkFlow 设为默认浏览器”的确认弹窗中，看到的 App Icon 外层仍然是明显的方形画布。
- 图标内容本身已经是圆角应用图标风格，但展示时没有对外层画布做进一步裁切，因此灰色背景把方形边界衬托得很明显。
- 用户明确指出：既然原始设计已经是圆角图标，嵌入式显示时应该主动裁切成自然的圆角应用图标，而不是把整张方图原样塞进弹窗。

## 复现路径

1. 启动 LinkFlow。
2. 打开任一会触发默认浏览器引导的入口。
3. 点击“设为默认浏览器”或等价入口，唤起确认弹窗。
4. 观察弹窗顶部显示的 App Icon。
5. 当前实际结果是：图标外层仍表现为方形画布，而不是自然圆角的应用图标。

## 定位结果

- 当前确认弹窗来自 [LinkFlow/App/AppDelegate.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/App/AppDelegate.swift) 中的 `presentDefaultBrowserGuideConfirmation()`，使用的是系统 `NSAlert`。
- 该实现目前只设置了标题、说明文案和按钮，没有显式指定 `alert.icon`，因此会退回到系统默认的应用图标展示链路。
- 当前 `AppIcon.appiconset` 中的源 PNG 仍然是完整方形位图画布；例如 `LinkFlow/Assets.xcassets/AppIcon.appiconset/app-icon-1024.png` 的 `sips -g hasAlpha` 结果为 `hasAlpha: no`，说明外层角区不是透明裁切结果。
- 用户截图里的问题，本质不是“图标设计本身不圆角”，而是“嵌入式展示没有对图标外层方形画布做二次裁切和规范化显示”。
- 结论：`p5-005` 只修了 App Icon 资源链路本身，没有把“嵌入场景如何显示 App Icon”单独收口，所以默认浏览器确认弹窗仍会把方形位图画布直接展示出来。

## 证据

- 用户于 2026-04-30 提供的截图中，用红框明确指出弹窗顶部图标仍呈方形画布。
- 代码证据：
  - `AppDelegate.presentDefaultBrowserGuideConfirmation()` 目前没有显式设置 `NSAlert.icon`。
  - `AboutView.swift` 当前也是直接 `Image(appInfo.iconAssetName)` 渲染资源图，没有抽象出嵌入式图标显示规范。
- 资源证据：
  - `sips -g hasAlpha LinkFlow/Assets.xcassets/AppIcon.appiconset/app-icon-1024.png` 返回 `hasAlpha: no`。
  - 用户原始图和当前生成图虽然都是圆角应用图标风格，但仍处在方形位图画布中；如果嵌入场景不额外裁切，就会继续露出方形边界。

## 修复方案

- 新增一层专门面向“嵌入式展示”的 App Icon 渲染 helper：
  - 从正式 App Icon 资源取图。
  - 统一按 macOS 应用图标的圆角轮廓进行裁切。
  - 对嵌入场景保留适度内边距，避免直接把原始大画布整张显示出来。
- 默认浏览器确认弹窗不再完全依赖 `NSAlert` 的默认应用图标，而是显式设置经过裁切的 `alert.icon`。
- 关于页、引导卡片等代码内嵌展示场景，也应复用同一渲染 helper，避免“一个地方圆角，一个地方方形”的二次回归。

## 改动的影响范围

- `LinkFlow/App/AppDelegate.swift`
- `LinkFlow/App/AboutAppInfoProvider.swift` 或等价的 App Icon 展示 helper 所在文件
- `LinkFlow/Views/Settings/AboutView.swift`
- `LinkFlow/Views/Onboarding/DefaultBrowserGuide.swift`
- 相关测试文件

## 验证方案

- 自动化验证：
  - `swiftlint lint --strict LinkFlow LinkFlowTests`
  - `xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS'`
  - 新增单元测试，验证嵌入式 App Icon 渲染结果在角区透明、中心区域保留内容。
- 人工验证：
  - 再次打开默认浏览器确认弹窗，确认图标外层不再显示为方形画布。
  - 检查关于页和其他嵌入场景，确认图标风格一致且符合圆角应用图标预期。

## 结论

这是一个真实的嵌入式显示回归，不是单纯资源替换没生效。根因在于 App Icon 资源和嵌入展示规范被混为一谈，导致方形位图画布在弹窗里被直接暴露出来。修复重点应放在“嵌入式 App Icon 的统一渲染规则”，而不是只继续替换资产文件。
