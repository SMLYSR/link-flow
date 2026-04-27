# Bug Report

## 标题

通用设置页仍以三栏布局展示，导致详情区被裁切、滚动空间异常且交互体验受损

## 现象

- 点击设置窗口左侧的 `通用设置` 后，界面没有切到合理的“侧边栏 + 设置详情”双栏结构。
- 当前实际显示为：
  - 左侧：sidebar
  - 中间：`通用设置` 摘要概览列
  - 右侧：真正的 `GeneralSettingsView`
- 由于窗口最小宽度有限，右侧真实设置区被严重挤压，底部内容显示不全，视觉上像是“点不动 / 滚不动 / 截断”。

## 复现路径

1. 打开设置窗口。
2. 点击左侧 `通用设置`。
3. 观察窗口布局。

## 预期结果

- `通用设置` 应以双栏结构显示：
  - 左侧 sidebar
  - 右侧完整设置详情
- 设置详情区应拥有完整可滚动空间，底部卡片和保存按钮都应处于正常可见、可交互状态。

## 实际结果

- `通用设置` 仍保留中间 summary/content 列。
- 右侧详情列被挤压，内容显示不全。
- 视觉上出现“页面不能完整滚动/不能顺畅点击”的体验问题。

## 根因定位

问题不在 `GeneralSettingsView` 本身是否缺少 `ScrollView`，因为它已经自带滚动容器；根因在于设置窗口的整体 split 布局策略。

相关代码：

- `LinkFlow/Views/Settings/SettingsWindow.swift`
- `LinkFlow/Views/Settings/SettingsWindow+GeneralSettings.swift`

当前 `SettingsWindow` 在任何 selection 下都默认维持三栏 `NavigationSplitView`：

- sidebar
- content 列
- detail 列

当 `selection == .general` 时：

- content 列显示 `settingsOverviewPane`
- detail 列显示 `GeneralSettingsView`

这会导致 `通用设置` 同时占用 content + detail 两列，形成重复信息展示，并在窗口宽度受限时把真正可编辑的设置区压缩到不合理尺寸。

## 为什么会发生

此前为了解决 sidebar 点击无效问题，修复范围聚焦在“点击是否能正确更新 selection”，但没有同步收敛“不同 selection 下应该采用几栏布局”的窗口结构逻辑。

因此：

- `selection` 虽然已经正确切到了 `.general`
- 但布局仍沿用规则页的三栏模式
- 结果造成设置页和规则页共用同一套 column 分配策略，出现页面类型与布局模式不匹配的问题

## 修复方案

建议在 `SettingsWindow` 中为页面类型引入明确的列可见性策略：

- 规则页（`allRules` / `group(...)`）：
  - 保持三栏
- 设置页（`general` / `about`）：
  - 切换为双栏，仅显示 sidebar + detail

## 验收标准

- 点击 `通用设置` 后，不再显示中间 summary/content 列。
- `GeneralSettingsView` 获得完整宽度，底部内容和按钮显示完整。
- 设置详情区可正常滚动。
- `关于` 页同样采用 sidebar + detail 的双栏结构。
- 补自动化测试覆盖 selection 对应的列可见性策略。
