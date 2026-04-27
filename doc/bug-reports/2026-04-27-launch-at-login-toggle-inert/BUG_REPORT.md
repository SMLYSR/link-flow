# BUG-REPORT

> 报告时间：2026-04-27 20:18:30

## 标题

通用设置页“登录项”开机自启开关点击后无法激活

## 现象

用户在“登录项”区域打开“开机自启”开关时，Toggle 不会进入开启状态，看起来像完全没有响应。

## 复现路径

1. 打开 LinkFlow 设置窗口。
2. 进入“通用设置”。
3. 在“登录项”区域点击“开机自启”开关。
4. 观察 Toggle 状态与提示文案。

## 影响范围

影响开机自启能力可用性，用户无法确认 LinkFlow 是否已提交登录项注册请求，也无法区分“系统待批准”和“点击无效”。

## 定位结果

`LaunchAtLoginManager.setEnabled(_:)` 之前只有在状态为 `.notRegistered` 时才会调用 `SMAppService.register()`。若系统返回 `.notFound`，方法直接 no-op 并原样返回，UI 侧因此保持关闭态，看起来像开关失效。

## 证据

- 用户 2026-04-27 人工回归明确描述：开启按钮点击无法激活。
- 代码路径确认：`LaunchAtLoginManager.setEnabled(true)` 之前对 `.notFound` 没有注册分支。

## 修复方案

- 扩大启用分支，让 `.notFound` 与 `.notRegistered` 一样尝试调用注册 API。
- 补测试覆盖，确保 `.notFound` 状态不再被当作静默 no-op。

## 验证方案

- 自动化：新增 `LaunchAtLoginManagerTests.testSetEnabledRegistersServiceWhenStatusIsNotFound`。
- 手动：点击“开机自启”后，确认系统状态会进入已启用或“等待系统批准”的可解释状态，而不是保持无响应。

## 结论

这是登录项状态机遗漏 `.notFound` 分支导致的启用路径缺口。代码修复与自动化测试已完成，仍需人工在真实系统登录项环境下再次验证。
