# Bug Report

## 标题

通用设置页切到双栏后仍残留幽灵 content 列，导致内容裁切且右侧控件命中异常

## 现象

- 手动点击设置窗口左侧 `通用设置` 后，界面仍然出现一条被压缩的中间列。
- 右侧真正的 `GeneralSettingsView` 虽然已经出现，但可用宽度被继续挤压。
- 用户截图中左侧摘要和右侧详情都存在显示不全的问题，且详情区控件表现为“看起来可见但不好点 / 点不到”。

## 复现路径

1. 打开 LinkFlow 设置窗口。
2. 点击左侧 `通用设置`。
3. 观察窗口中部是否仍保留一条狭窄的摘要列。
4. 尝试点击右侧 `Picker`、`Toggle`、`Stepper` 或滚动到底部。

## 预期结果

- `通用设置` 与 `关于` 都应该采用真实的双栏结构：
  - 左侧 `SidebarView`
  - 右侧完整详情视图
- 中间规则摘要列不应继续参与布局，也不应遮挡事件命中区域。
- 右侧表单控件可以完整显示并正常点击、滚动。

## 实际结果

- 当前实现虽然把 `NavigationSplitViewVisibility` 切到了 `.doubleColumn`，但三栏 `NavigationSplitView` 的结构本身没有变化。
- 在真实运行态中，中间 content 列并没有彻底退出布局，形成一条“幽灵列”。
- 该列既压缩了详情宽度，也可能继续占据一部分命中区域。

## 根因定位

问题位于：

- [SettingsWindow.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SettingsWindow.swift)
- [SidebarView.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SidebarView.swift)

根因分两层：

1. `SettingsWindow` 仍然始终构造同一个三栏 `NavigationSplitView`，只是尝试通过 `columnVisibility` 切换可见性。
2. 当前 sidebar 行交互重新回到了 `NavigationLink(value:)` 的隐式导航链路，和上一次修复记录中的“显式 Button 选中链路”已经不一致，增加了状态与真实布局不同步的风险。

## 修复方案

- 对 `SettingsWindow` 引入“规则页三栏 / 设置页双栏”两套真实布局：
  - 规则页继续使用 sidebar + content + detail
  - `general` / `about` 直接使用 sidebar + detail
- 对 `SidebarView` 恢复显式 `Button` 交互，点击时直接写回 `selection`，不再依赖 SwiftUI 的隐式 value-based 导航行为。

## 验收标准

- 点击 `通用设置` 后，窗口中间不再保留任何摘要列。
- `GeneralSettingsView` 控件完整显示，`Picker`、`Toggle`、`Stepper`、`保存设置` 按钮均可正常点击。
- 点击 `关于` 后，同样使用真实双栏布局。
- 自动化测试至少覆盖“设置页走双栏、规则页走三栏”的布局决策。
