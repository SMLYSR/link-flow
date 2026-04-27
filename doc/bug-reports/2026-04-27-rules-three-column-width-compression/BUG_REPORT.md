# BUG-REPORT

> 报告时间：2026-04-27 20:50:00

## 标题

规则设置页三栏布局宽度分配失衡，导致中间规则列被压缩并出现内容错位

## 现象

- 打开配置窗口并停留在 `全部规则` 或任一规则分组时，规则设置页仍然使用三栏布局。
- 当前窗口宽度下，中间规则列表列明显过窄，规则卡片中的标题、匹配串、目标浏览器信息被挤压，出现显示不全和视觉错位。
- 右侧规则编辑列占宽较大，而窗口最小宽度又不足以同时满足三列的最小显示需求，最终由系统强行压缩中间列。
- 即使视图层后续补上了更宽的列宽策略，真实运行态里设置窗口仍可能保持旧的初始宽度，导致“全部规则”页继续显示挤压错位。

## 复现路径

1. 打开 LinkFlow 配置窗口。
2. 保持左侧选中 `全部规则` 或某个自定义分组。
3. 当存在已配置规则时，观察中间规则列表列的卡片排版。
4. 如果窗口宽度接近默认打开尺寸，可看到规则卡片被明显挤压。

## 定位结果

- 问题位于 [SettingsWindow.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SettingsWindow.swift)。
- 当前规则页三栏列宽采用固定值：
  - sidebar: `min 180 / ideal 220 / max 260`
  - summary: `min 280 / ideal 360 / max 460`
  - detail: 仅给了较大的 `min 620 / ideal 760`
- 同时窗口整体仍允许 `minWidth: 860`。这意味着三列下限之和已经超过窗口允许的最小宽度，布局系统只能在真实运行时强行压缩中间列。
- 另外，规则摘要列还设置了偏小的固定 `max`，当规则名称、匹配串或目标文本变长时，列宽不会随内容增长，导致内容更容易被挤坏。
- 更深一层的约束冲突位于 [SettingsWindowPresenter.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/App/SettingsWindowPresenter.swift)：
  - `NSWindow` 仍被硬编码为 `setContentSize(980x640)` 与 `minSize(860x560)`
  - 这会把设置窗口长期固定在旧尺寸附近，抵消视图层对更宽规则页的要求
  - 因此即使列宽策略升级，真实打开窗口时仍会继续出现“全部规则”卡片被压窄
- 最新运行态截图进一步说明，仅仅放宽窗口总宽度仍不够：
  - 规则页中间 summary 列默认分配仍偏保守，右侧 detail 列占宽过多，导致规则卡片可用横向空间仍不足
  - [RuleCardView.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/RuleCardView.swift) 中的状态胶囊此前使用 `Label` 默认排版，在窄列下会把“前缀”“已启用”等文案挤成竖向折行，放大了“内容错位”的体感

## 证据

- 用户截图中，中间规则列内的两张规则卡片都明显比设计预期更窄，卡片内容贴边且层次拥挤。
- 源码静态检查确认：`SettingsWindow` 当前的规则页列宽下限总和大于窗口最小宽度，存在明显的约束冲突。
- 规则卡片本身包含标题、匹配串、目标浏览器、状态与优先级等多段内容；当列宽被压缩时，即使控件未崩溃，也会发生显示不全和布局错位。
- 最新运行态截图里，“前缀”“已启用”等状态胶囊在卡片内部发生竖向挤压，说明除了外层 split view 配比外，卡片内部也需要更抗压的布局。

## 修复方案

- 把规则页列宽从固定常量改为“内容感知”的纯逻辑策略：
  - sidebar 宽度参考分组名称长度
  - 规则摘要列宽度参考规则卡片中最长的标题 / 匹配串 / 目标文本
  - 右侧编辑列宽度参考浏览器、Profile、分组等候选项文本长度
- 同步抬高规则页窗口的 `minWidth` 与 `idealWidth`，保证不再出现“窗口下限小于三列下限和”的约束冲突。
- 把窗口层也改为联动策略：
  - `SettingsWindowPresenter` 在创建窗口和每次 `show()` 前，都根据当前规则页布局重新计算 `contentSize` 与 `minSize`
  - 若现有窗口宽度小于规则页需要的最小宽度，则主动扩展窗口，而不是只修改 SwiftUI 视图的期望尺寸
- 调整规则页三栏的默认配比：
  - 提高中间 summary 列的 `min/ideal` 宽度，降低右侧 detail 列的贪婪程度
  - 在 split view 的 content / detail pane 自身也施加一致的 `minWidth` / `idealWidth`，避免仅靠 column width hint 时仍被压缩
- 把规则卡片内部状态胶囊改成不可折行的自定义 `HStack` 文本布局，并允许标题/元数据在必要时垂直展开，避免窄列下出现“文字竖着挤开”的错位感
- 为该策略补自动化测试，验证长内容会得到更宽的列宽，并且规则页窗口最小宽度始终不小于三列下限总和。

## 改动的影响范围

- 仅影响规则设置页的三栏布局宽度策略与窗口尺寸约束。
- 不改动 Core、Storage、分发逻辑，也不改动通用设置页 / 关于页的双栏切换行为。

## 验证方案

- 自动化验证：
  - 运行 `swiftlint lint --strict` 检查改动文件。
  - 运行 `xcodebuild build` 确认设置窗口相关改动可正常编译。
  - 运行 `xcodebuild test -only-testing:LinkFlowTests/SettingsNavigationStateTests`，验证新的布局纯逻辑断言通过。
- 人工验证：
  - 打开 `全部规则` 和至少一个分组，确认中间规则列不再被压缩，规则卡片内容完整且无错位。
  - 拉宽或缩窄窗口时，三列宽度仍能稳定适配内容，不再出现显示不全或布局错位。

## 结论

这是规则设置页三栏宽度策略的回归问题，本质是固定列宽与窗口最小宽度之间存在硬冲突。修复重点应放在 `SettingsWindow` 的内容感知列宽和窗口下限联动，而不是继续微调某一个单独列的固定值。

## 验收结果

- 2026-04-27 用户人工复测确认修复生效。
- `全部规则` 页面中的规则卡片已恢复正常显示，不再出现中间规则列被压缩、内容显示不全或错位的问题。
