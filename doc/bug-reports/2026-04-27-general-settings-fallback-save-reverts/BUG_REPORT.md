# BUG-REPORT

> 报告时间：2026-04-27 20:18:00

## 标题

通用设置页保存后兜底浏览器与 Profile 回弹到旧值，且缺少成功反馈

## 现象

在“通用设置”页中修改“兜底分发”的浏览器和 Profile 后点击“保存设置”，界面会重新显示成上一次保存的值；用户无法确认这次修改是否真的保存成功。

## 复现路径

1. 打开 LinkFlow 设置窗口。
2. 进入“通用设置”。
3. 在“兜底分发”中切换兜底浏览器和 Profile。
4. 点击“保存设置”。
5. 观察 Picker 显示内容与保存反馈。

## 影响范围

影响通用设置页的兜底浏览器/Profile 编辑体验，用户会误判保存是否成功，也容易怀疑配置被丢失。

## 定位结果

`SettingsWindow+GeneralSettings.swift` 在 `configuration` 或 `availableBrowsers` 发生变化时，会无条件用持久化配置重建 `GeneralSettingsDraft`。保存完成前后浏览器库存刷新会触发这条同步链，从而把刚编辑的草稿覆盖回旧快照。

## 证据

- 用户 2026-04-27 人工回归明确描述：保存后兜底浏览器与 Profile 回到上次保存值，且没有任何成功提示。
- 代码路径确认：`synchronizeGeneralSettingsIfNeeded()` 之前总是调用 `GeneralSettingsDraft.makeDraft(configuration:availableBrowsers:)`，不会保留尚未被父级 `configuration` 合并的当前草稿。

## 修复方案

- 在 `GeneralSettingsDraft` 中新增同步辅助逻辑，优先保留当前有效草稿，只在草稿与已持久化配置一致时才整体回写。
- 在通用设置保存成功后显示明确的“设置已保存。”反馈，降低用户对保存结果的不确定性。

## 验证方案

- 自动化：新增 `GeneralSettingsDraftTests.testSynchronizedDraftPreservesUnsavedFallbackSelectionDuringInventoryRefresh`。
- 手动：再次在设置页切换兜底浏览器/Profile，点击保存后确认 Picker 保持本次值，并出现成功提示。

## 结论

这是设置页草稿同步策略过于激进造成的 UI 回弹问题，不是规则存储失败。代码修复与自动化测试已完成，仍需人工再次验证真实交互。
