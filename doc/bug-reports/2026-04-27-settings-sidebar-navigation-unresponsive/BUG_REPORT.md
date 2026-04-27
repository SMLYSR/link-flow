# Bug Report

## 标题

设置页左侧 sidebar 导航项无法切换，导致“通用设置”“关于”以及自定义分组行表现为不可点击

## 现象

在设置窗口左侧 sidebar 中，以下项目点击后没有任何页面切换效果：

- `通用设置`
- `关于`
- 自定义分组行，例如当前窗口里的 `开发内容`、`内容`

真实窗口复现时，可访问性树里这些行都被标记成 `selectable`，但实际点击后主内容区仍停留在 `全部规则`，`selection` 对应的 UI 没有变化。

## 复现路径

1. 打开设置窗口。
2. 点击左侧 `通用设置` 或 `关于`。
3. 再点击任意自定义分组行。
4. 页面仍停留在 `全部规则` 视图，不会切到对应页面。

## 影响范围

- `通用设置`
- `关于`
- 所有自定义分组
- `全部规则` 也依赖同一套机制，只是由于默认初始值就是 `.allRules`，所以问题不明显

## 定位结果

核心问题位于：

- [SidebarView.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SidebarView.swift:15)
- [SidebarView.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SidebarView.swift:55)
- [SettingsWindow.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SettingsWindow.swift:75)

当前 sidebar 行的实现方式是：

- 外层使用 `List(selection: $selection)`
- 每一行只是 `Label(...).tag(Optional(selection))`

这些行只是“带 tag 的被动视图”，没有显式点击行为。当前实现完全依赖 SwiftUI 在 `NavigationSplitView + List(selection:) + Section + 静态/混合内容` 这个组合下，自动把点击转换成 `selection` 更新。

实际运行结果表明，这个隐式选择行为没有生效：

- 点击行后 `selection` 没有变化
- `SettingsWindow` 中 `.onChange(of: selection)` 没有收到正确切换
- 主内容区持续按默认 `.allRules` 渲染

## 为什么会发生

### 1. 交互模型设计错误

当前 sidebar 使用了“`Label + .tag`”这种被动选择方案，但没有使用更稳定的显式交互控件，例如：

- `NavigationLink(value:)`
- `Button { selection = ... }`

因此选择逻辑建立在 SwiftUI 的隐式行为上，稳定性不足。

### 2. 测试覆盖缺口

当前只有 [SettingsNavigationStateTests.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlowTests/SettingsNavigationStateTests.swift:1) 这类“状态到文案映射”的测试，没有覆盖：

- sidebar 点击后 `selection` 是否真的变化
- 点击分组 / 通用设置 / 关于后内容区是否真的切换

因此这个问题没有在自动化层被提前发现。

## 证据

### 代码证据

- [SidebarView.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SidebarView.swift:55) 中 `navigationRow` 只返回 `Label(...).tag(...)`
- [SettingsWindow.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SettingsWindow.swift:75) 的 UI 切换完全依赖 `selection` 的变化

### 运行证据

在真实窗口可访问性树中：

- `通用设置`
- `关于`
- 分组行

都显示为 `selectable`，但点击后窗口标题和主内容区都没有从 `全部规则` 发生变化，说明 hit target 存在，但状态切换没有生效。

## 修复方案

### 推荐方案

将 sidebar 行改为显式交互项，优先使用 `NavigationLink(value:)`，由 `NavigationSplitView` 官方推荐的 value-based 导航链路驱动选择。

### 备选方案

如果不切到 `NavigationLink(value:)`，则至少改为显式 `Button`：

- 点击时直接设置 `selection = targetSelection`

### 保持不变的部分

以下结构可以继续保留：

- `SettingsWindow` 里的 `selection`
- `navigationState`
- `detailPane`
- `ruleSummary`

也就是说，本次修复可以收敛在 sidebar 交互层，不需要大范围重构设置页。

## 建议补充测试

至少新增以下测试：

1. 点击 `通用设置` 后，`selection` 变为 `.general`
2. 点击 `关于` 后，`selection` 变为 `.about`
3. 点击任意分组后，内容区标题切到该分组名
4. 不再依赖默认 `.allRules` 才显得“看起来正常”

## 结论

这是一个设置页左侧导航交互失效问题，根因是 sidebar 行使用了依赖 SwiftUI 隐式选择行为的 `Label + tag` 实现，而不是显式导航或显式状态切换。修复应集中在 sidebar 行的交互模型，并补上对应的交互测试，防止再次回归。
