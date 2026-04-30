# BUG-REPORT

> 报告时间：2026-04-30 17:00:00

## 标题

从 Menu Bar 点击“打开配置”后，设置窗口弹出时原 Menu Bar 菜单未自动消失，导致两层窗口互相遮挡

## 现象

用户从 LinkFlow 的 Menu Bar 菜单中点击“打开配置…”后，设置窗口会正常弹出，但承载菜单内容的 Menu Bar 弹层仍停留在屏幕上，没有随动作自动收起。结果是设置窗口和菜单弹层同时存在，出现遮挡和交互干扰。

## 复现路径

1. 启动 LinkFlow
2. 点击 Menu Bar 图标，展开菜单
3. 点击底部“打开配置…”
4. 观察设置窗口已弹出，但原菜单弹层仍然可见

## 定位结果

- `LinkFlow/App/LinkFlowApp.swift` 里，Menu Bar 视图通过 `onOpenSettings` 调到 `AppDelegate.showSettingsWindow()`
- `LinkFlow/App/AppDelegate.swift` 当前 `showSettingsWindow()` 只负责调用 `SettingsWindowPresenter.show()`，没有在 Menu Bar 场景下先关闭当前弹层
- 因此从菜单内部触发“打开配置”时，会直接再拉起一个设置窗口，缺少“先关闭当前 Menu Bar 弹窗”的协调动作

## 证据

- 当前 `MenuBarView.swift` 的“打开配置…”按钮直接执行传入的 `onOpenSettings`
- 当前 `LinkFlowApp.swift` 的 `openSettings()` 直接调用 `appDelegate.showSettingsWindow()`
- 当前 `AppDelegate.swift` 的 `showSettingsWindow()` 不区分调用来源，不会先收起 `NSApp.keyWindow` 指向的 Menu Bar 弹层窗口

## 修复方案

- 不直接在按钮动作里关闭 `NSApp.keyWindow`，避免在 Menu Bar 宿主窗口仍在处理点击事件时触发系统提示音或关闭失败
- 改为在 `MenuBarView.swift` 中使用 SwiftUI 的 `@Environment(\\.dismiss)` 先收起当前 Menu Bar 弹层
- 收起后在下一个主线程轮次执行既有 `onOpenSettings`，让设置窗口在菜单完全退出后再显示
- 保留 `AppDelegate.showSettingsWindow()` 作为统一设置窗口入口；不再为 Menu Bar 场景引入额外 AppKit 关闭逻辑

## 改动的影响范围

- 仅影响从 Menu Bar 菜单内部触发“打开配置…”的交互路径
- 不改变设置窗口 presenter、规则编辑、默认浏览器引导或普通 `Cmd+,` 设置入口的行为

## 验证方案

1. 手动打开 Menu Bar 菜单并点击“打开配置…”，确认设置窗口出现后菜单弹层立即消失
2. 再次使用 `Cmd+,` 或其他非 Menu Bar 入口打开设置，确认不会因为新增关闭逻辑误伤已有设置窗口
3. 跑相关单元测试，验证动作顺序受控
4. 完成 lint 与 build，确认没有引入额外编译问题

## 结论

这是一次局部 UI 协调缺失导致的人工回归问题，应通过 App 层的动作编排修复，而不是把系统窗口控制下沉到 SwiftUI 视图层。
