# LinkFlow 功能索引

> **基于**: WORK_PLAN.md (2026-05-01 修订版)
>
> **说明**: 按阶段拆解的功能任务索引，各阶段任务详情访问 `feature_list_phase*.json`

## 工作流说明

1. **任务选择**: 从对应阶段的 `feature_list_phase*.json` 中选择状态为 `not_started` 的功能
2. **实现**: 仅实现该功能，不触碰无关代码
3. **验证**: `swiftlint lint --strict` + 构建 + 测试
4. **更新**: 将状态改为 `passing` 并记录 evidence
5. **提交**: 引用功能 ID 的提交消息
6. **阶段状态**: 阶段的状态必须由对应的功能列表状态决定，当一个阶段的所有功能的 `status` 均为 `passing` 时，才可以更新该阶段的状态为 `passing`，否则根据对应阶段的功能列表状态决定，严禁随意修改

## 阶段总览

| 阶段 | 名称 | 优先级 | 功能范围 | 数量 | 状态 |
|---|---|---|---|---|---|
| **Phase 1** | 内核开发 (MVP) | P0 | p1-001 ~ p1-012 | 12 个 | not_started |
| **Phase 2** | 浏览器发现系统 | P1 | p2-001 ~ p2-005 | 5 个 | not_started |
| **Phase 3** | UI 构建 | P1 | p3-001 ~ p3-303 | 17 个 | not_started |
| **Phase 4** | 性能优化与测试 | P2 | p4-001 ~ p4-008 | 8 个 | not_started |
| **Phase 5** | 人工回归测试 | P1 | p5-001 ~ p5-007 | 7 个 | not_started |
| **Phase 6** | 打包分发 | P2 | p6-001 | 1 个 | not_started |

**合计**: 50 个功能

**Phase 5 特殊说明**: Phase 5 为纯人工执行阶段。任务执行者需人工验证功能，发现问题后手动录入 Bug。**只有当人工确认所有 P0/P1 检查项通过后，将阶段状态改为 passing，方可进入 Phase 6**。


## 文件清单

```
feature_index.md                  # 本文件，阶段总览和任务索引
feature_list_phase1.json          # Phase 1 详细任务（12个）
feature_list_phase2.json          # Phase 2 详细任务（5个）
feature_list_phase3.json          # Phase 3 详细任务（17个）
feature_list_phase4.json          # Phase 4 详细任务（8个）
feature_list_phase5.json          # Phase 5 详细任务（7个）
feature_list_phase6.json          # Phase 6 详细任务（1个）
```