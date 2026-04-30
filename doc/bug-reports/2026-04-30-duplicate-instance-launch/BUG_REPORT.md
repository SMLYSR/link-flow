# BUG-REPORT

> 报告时间：2026-04-30 17:28:22

## 标题

重复启动 LinkFlow 时缺少运行中实例去重检查，导致第二个实例仍会继续打开

## 现象

当系统里已经有一个 LinkFlow 在运行时，再次手动打开 LinkFlow，当前实现不会提示“应用已在运行”，也不会主动退出第二个实例，而是继续拉起新的 LinkFlow 进程。

## 复现路径

1. 启动一个 LinkFlow 实例并保持运行。
2. 再次从 Finder、Applications 或其他手动入口打开 LinkFlow。
3. 观察到第二个 LinkFlow 仍会继续启动，而不是提示已有实例在运行并停止重复启动。

## 定位结果

- `LinkFlow/App/AppDelegate.swift` 当前在 `applicationWillFinishLaunching` / `applicationDidFinishLaunching` 里只做 URL Apple Event 注册和路由初始化，没有在启动最早期检查“同 bundle id 的其他运行中实例”。
- 工程里虽然在 Arc 特殊处理链路中已有 `NSRunningApplication.runningApplications(withBundleIdentifier:)` 的使用经验，但 App 主启动链路没有复用这类检查。
- 因为缺少实例去重协调器，用户通过手动入口重复启动时，第二个 LinkFlow 会继续走完整启动流程，形成重复实例。

## 证据

- 用户 2026-04-30 人工反馈：当前 LinkFlow 在已有实例运行时再次启动，不会提示已运行，仍会重复打开。
- 代码检查结果：`LinkFlow/App/AppDelegate.swift` 现有启动路径未包含任何 duplicate-instance / singleton / runningApplications 检查逻辑。

## 修复方案

- 新增 App 层运行实例协调器，在 `applicationWillFinishLaunching` 最早期检查当前 bundle id 是否已有其他实例在运行。
- 一旦检测到已有实例：
  - 弹出提示，明确告知“LinkFlow 已在运行，本次启动不会继续”；
  - 激活已有实例；
  - 阻止第二个实例继续执行 URL handler 注册、路由初始化和后续启动逻辑，并直接终止当前重复实例。
- 补充单元测试，覆盖“发现重复实例时不会继续完成启动初始化”的行为。

## 改动的影响范围

- `LinkFlow/App/` 启动生命周期
- `LinkFlowTests/` 中的 AppDelegate 启动行为测试
- `feature_list.json` 与 `session-handoff.md` 的回归任务记录

## 验证方案

1. 单元测试验证：
   - 当运行中实例查询返回“已有其他实例”时，`AppDelegate` 不会注册 Apple Event handler，也不会启动 cold-start tracker；
   - 会触发“重复启动提示”“激活已有实例”“终止当前实例”三项动作。
2. 手动复测：
   - 保持一个 LinkFlow 实例运行，再次手动打开 LinkFlow；
   - 应出现“LinkFlow 已在运行”的提示；
   - 新实例不应继续留下第二个常驻实例；
   - 原实例应保持可用。

## 结论

这是一个 App 启动阶段缺少 singleton/去重防线的回归问题，根因明确，修复范围集中在 App 层启动链路，可通过小范围改动和单元测试补齐。
