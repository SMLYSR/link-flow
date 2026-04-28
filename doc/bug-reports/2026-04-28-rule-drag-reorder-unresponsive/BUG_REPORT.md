# BUG-REPORT

> 报告时间：2026-04-28 11:10:00

## 标题

规则设置页拖拽排序交互未真正打通，导致优先级无法通过 UI 调整

## 现象

- 用户在配置窗口的 `全部规则` 或任一规则分组页面中，看到规则卡片上存在“拖拽排序手柄”样式的图标。
- 但实际尝试拖动规则卡片时，列表顺序不会变化，规则优先级也不会更新。
- 当前 UI 给出了“可以拖拽”的明确视觉暗示，但真实交互无响应，形成误导。

## 复现路径

1. 打开 LinkFlow 配置窗口。
2. 进入 `全部规则` 或任一自定义规则分组。
3. 在规则列表中找到任意一条规则卡片。
4. 尝试拖动卡片顶部左侧的三横线手柄图标，或直接拖动整张卡片调整位置。
5. 观察列表顺序与规则优先级是否发生变化。

## 定位结果

- 该能力在需求和架构文档中是明确存在的，不属于“可选增强”：
  - [doc/PRODUCT.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/doc/PRODUCT.md) 规则卡片交互明确写明：`拖拽手柄` 用于“拖拽排序，决定规则优先级（位置靠前 = 优先级高）”。
  - 同一文档的规则页示意图也画出了 `= 拖拽排序手柄`。
  - [doc/ARCHITECTURE.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/doc/ARCHITECTURE.md) 明确要求 `RoutingRule.priority` 在拖拽排序时自动重算。
  - 冒烟测试 `SMK-07` 也把“拖拽排序”列入规则 CRUD 的验收项。
- 当前实现中，重排“数据逻辑”其实已经存在：
  - [LinkFlow/Views/Settings/RuleListView.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/RuleListView.swift) 已实现 `RuleListReorderer`，并在 `moveRules(fromOffsets:toOffset:)` 中把新顺序回传到 `onReorderRules`。
  - [LinkFlow/App/AppDelegate+RuleSettings.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/App/AppDelegate+RuleSettings.swift) 的 `setRuleOrder(_:)` 也会把新的顺序持久化进 `RuleStore`。
- 当前问题出在“UI 交互层没有真正把拖拽手势交给 `.onMove` 这条链路”：
  - `RuleListView` 当前是 `List { ForEach(...) { Button { ... } label: { RuleCardView(...) } } .onMove(...) }` 结构。
  - [LinkFlow/Views/Settings/RuleCardView.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/RuleCardView.swift) 里显示了一个三横线图标，并带有 `help("拖拽调整规则优先级")`，但这个图标本身没有承载任何拖拽行为。
  - 当前设置窗口中也没有看到让 macOS `List.onMove` 进入可操作状态的编辑上下文或等效交互入口，因此现状更像是“底层排位算法已经做好，真实拖拽手势却没有接通”。
- 结论上，这是一个典型的“视觉状态已实现、持久化逻辑已实现，但中间的可交互桥梁缺失”的 UI 回归。

## 证据

- 需求证据：
  - `doc/PRODUCT.md` 规则卡片交互表明确要求支持拖拽手柄排序。
  - `doc/ARCHITECTURE.md` 数据约束明确要求拖拽后自动重算 `priority`。
- 代码证据：
  - `RuleListView.swift` 只有 `.onMove(perform: moveRules)`，但没有额外可见的 macOS 重排交互上下文。
  - `RuleCardView.swift` 的手柄图标只负责视觉提示，没有直接拖拽语义。
  - `RuleListReordererTests.swift` 只验证了“给定 from/to 索引后如何重算顺序”，没有验证“真实 UI 是否能触发 move 事件”。
- 流程证据：
  - `feature_list.json` 中 `p3-204` 已被标记为 `passing`，但现有证据主要是排序算法与持久化链路通过，缺少真实 UI 拖拽可用性的验证记录。

## 修复方案

- 修复方向不是重写排序算法，而是把“可见手柄”与“真实重排行为”补成闭环。
- 推荐的修复策略：
  - 让规则列表使用一条在 macOS 上可稳定触发的重排交互链路，而不是只保留 `.onMove` 挂钩。
  - 确保用户确实可以从当前列表界面直接发起拖拽，不依赖隐式或不可见的编辑模式。
  - 让手柄的视觉提示与真实可拖拽区域保持一致，避免“图标像手柄但其实只是装饰”。
- 实现层面可选两条路：
  - 方案 A：保留 `List + .onMove`，但补齐 macOS 所需的编辑态或等效入口，确保拖拽事件真实触发。
  - 方案 B：如果 `List.onMove` 在当前三栏设置页和卡片式行内容下仍不稳定，则改成显式的拖拽重排实现，让卡片通过 `onDrag` / `dropDestination` 或等效方式直接驱动 `RuleListReorderer`。
- 我更倾向优先评估方案 A：
  - 当前排序逻辑、持久化逻辑和测试已经齐全，若只缺交互上下文，修复面更小。
  - 如果验证发现 macOS 上依旧无法提供稳定体验，再切到方案 B。

## 改动的影响范围

- 主要影响 `Views/Settings/` 下的规则列表交互层：
  - `RuleListView.swift`
  - `RuleCardView.swift`
  - 可能少量涉及 `SettingsWindow+Layout.swift` 中规则列表承载方式
- 若改为显式拖拽实现，可能需要补一层轻量的拖拽状态模型或辅助视图。
- 不应影响 Core、Storage、RouterEngine、URL 分发等业务逻辑。

## 验证方案

- 自动化验证：
  - 运行 `swiftlint lint --strict` 检查相关文件。
  - 运行 `xcodebuild build` 验证设置窗口与规则列表改动可以正常编译。
  - 保留现有 `RuleListReordererTests`，必要时新增更贴近交互层的测试，至少覆盖：
    - 全量规则重排后 priority 重算
    - 分组子集重排后未显示规则相对顺序不变
    - 拖拽入口启用条件与可见性逻辑
- 人工验证：
  - 在 `全部规则` 页面拖动任意规则，确认顺序立刻变化。
  - 关闭并重新打开设置窗口，确认排序结果已持久化。
  - 在自定义分组视图中拖动规则，确认当前分组内顺序会更新，且全局优先级同步重算。
  - 拖拽后再次点击外部 URL，确认命中优先级符合新的排序结果。

## 结论

这是一个真实的需求回归，而不是需求误解。当前代码已经具备排序算法和持久化链路，但规则列表 UI 没有把用户拖拽操作真正连接到重排回调，因此最终表现为“看起来支持拖拽，实际上拖不动”。修复重点应放在规则列表交互层，把拖拽入口和 `.onMove` / 显式重排实现真正打通，并补上与需求一致的验证证据。
