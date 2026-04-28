# BUG-REPORT

> 报告时间：2026-04-28 10:30:00

## 标题

配置窗口三栏布局缺少真正响应式适配，导致小屏幕无法缩小

## 现象

- 规则设置页虽然已经修复了内容挤压和错位，但当前方案主要依赖更宽的列宽和更大的窗口最小宽度。
- 在小屏幕或笔记本上，设置窗口会超出屏幕舒适显示范围，用户无法继续缩小窗口。
- 左侧导航栏始终占据固定空间，无法快速收起换取中间规则列表和右侧编辑区的可用宽度。
- 中间规则列表与右侧配置页虽然不会错位，但也没有根据实际可用宽度做真正的响应式重排。

## 复现路径

1. 打开 LinkFlow 配置窗口。
2. 进入 `全部规则` 或任一规则分组。
3. 尝试缩小窗口，尤其在小屏幕或笔记本分辨率下观察最小宽度限制。
4. 可以看到窗口会在较宽尺寸处停止缩小，左、中、右三栏无法进一步按空间自适应收缩。

## 定位结果

- 当前问题主要来自 [SettingsWindowLayoutMetrics.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Views/Settings/SettingsWindowLayoutMetrics.swift) 和 [SettingsWindowPresenter.swift](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/App/SettingsWindowPresenter.swift) 的协同策略。
- 上一轮为了修复内容挤压，规则页三栏的 `minWidth` 被整体抬高：
  - sidebar / summary / detail 都有较高下限
  - presenter 还会把 `window.minSize` 跟这些下限一起放大
- 这套策略能避免错位，但实质上是“禁止继续缩小”，而不是真正根据可用空间重排布局。
- 另外，左侧栏目前没有显式的折叠状态和一键切换入口，用户无法主动把导航空间让给中间或右侧内容。
- 中间规则列表和右侧配置表单也缺少基于当前窗口宽度的分级布局策略，例如：
  - 窄宽度下切换更紧凑的列宽比例
  - 窄宽度下重排按钮、字段和卡片间距
  - 左栏折叠后同步降低窗口最小宽度

## 证据

- 用户明确反馈：当前修复“只是按照内容长度完全展示”，并不是真正的自适应；窗口在小屏幕上已经超出屏幕范围。
- 现有代码静态检查确认：`LayoutMetrics` 中 `summaryMinWidth`、`detailMinWidth`、`rulesWindowMinWidth` 仍然偏高；`SettingsWindowPresenter` 也会用这些宽度持续抬高 `NSWindow.minSize`。

## 修复方案

- 为设置窗口引入真正的响应式布局上下文，而不是只用“最长文本长度”推导固定安全宽度。
- 左栏：
  - 增加显式折叠状态
  - 提供一键折叠/展开按钮
  - 左栏折叠后切换为双栏或单栏布局，并同步降低窗口最小宽度
- 中栏规则列表：
  - 按当前可用宽度切换宽 / 中 / 窄布局档位
  - 在窄宽度下使用更紧凑的按钮排布、列宽比例和卡片间距
- 右栏配置页：
  - 根据宽度调整卡片 padding、字段间距和操作区排布
  - 避免继续通过提高 detail 最小宽度解决问题
- 窗口层：
  - 把 `SettingsWindowPresenter` 的 `minSize` 调整为响应式最小值，而不是始终绑定到“完整展开三栏”的宽度

## 改动的影响范围

- 主要影响 `Views/Settings/` 下的布局层、规则列表页和配置页的响应式表现。
- 会同步影响 `SettingsWindowPresenter` 的窗口初始尺寸与最小尺寸策略。
- 不涉及 Core、Storage、分发逻辑。

## 验证方案

- 自动化验证：
  - 运行 `swiftlint lint --strict` 检查本次改动文件。
  - 运行 `xcodebuild build` 验证设置窗口相关改动可正常编译。
  - 为响应式布局纯逻辑增加测试，覆盖左栏折叠状态、窄宽度布局档位和较低窗口最小宽度约束。
- 人工验证：
  - 在 `全部规则` 页面确认左栏可通过按钮折叠和展开。
  - 在窄窗口下确认中间规则列表与右侧配置表单仍可正常使用，窗口不再因为过高 `minWidth` 被卡死。
  - 在小屏幕或笔记本分辨率下确认内容不会超出屏幕舒适显示范围。

## 结论

这是上一轮“宽度防挤压”修复之后暴露出的二阶回归问题。本质上不是“内容仍然显示不全”，而是布局系统缺少真正的响应式能力。修复重点应从“继续放大最小宽度”转向“左栏可折叠 + 中间/右栏按可用宽度自适应重排”。

## 当前修复进展

- 2026-04-28 已完成代码实现：
  - `SettingsWindow.swift` / `SettingsWindow+Layout.swift` 新增左栏折叠状态与入口，规则页折叠后改走双栏，设置页折叠后改走单栏详情。
  - `SettingsWindowLayoutMetrics.swift` 改为 `wide / regular / compact` 分级响应式策略，左栏折叠后会同步降低窗口最小宽度。
  - `SettingsWindow+ResponsiveDetail.swift`、`GeneralSettingsView.swift`、`RuleEditorView.swift`、`RuleGroupEditorView.swift` 已补上窄宽度紧凑布局能力。
  - `SettingsWindowPresenter.swift` 已把窗口初始宽度与最小宽度改成响应式 clamp 策略，避免小屏幕被完整展开三栏尺寸锁死。
- 2026-04-28 自动化验证结果：
  - `xcodebuild build -derivedDataPath .build/DerivedData-p4-013-build-4` 成功，输出 `** BUILD SUCCEEDED **`。
  - 非沙箱 `xcodebuild test -derivedDataPath .build/DerivedData-p4-013-test-2 -only-testing:LinkFlowTests/SettingsNavigationStateTests -only-testing:LinkFlowTests/SettingsWindowPresenterTests` 成功，`13 tests, 0 failures`。
  - `swiftlint lint --strict` 对本次 10 个相关文件检查为 `0 violations`；命令末尾仍有本机 plist 缓存权限噪音。
- 当前仍待人工验证：
  - 左栏折叠/展开交互是否符合预期
  - 小屏幕或笔记本分辨率下，窗口是否可以继续缩小且不再超出舒适显示范围
  - 窄宽度下中栏规则列表与右栏配置表单是否仍保持可读和可操作

## 最终验收

- 2026-04-28 用户人工复测确认问题已修复。
- 验收结论：
  - 规则页左栏折叠/展开交互正常，且折叠按钮已迁移到标题栏 toolbar，不再把正文整体向下挤压。
  - 小屏幕与笔记本场景下，窗口可继续缩小，不再被旧的大最小宽度锁死。
  - “通用设置 / 关于”两栏页右侧 detail 区已能随窗口宽度继续展开，不再出现右半边大面积留白。
  - 通用设置内各张卡片与内嵌默认浏览器引导卡的宽度、对齐已恢复一致。
