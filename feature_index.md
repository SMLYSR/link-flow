# LinkFlow 功能索引

> **基于**: WORK_PLAN.md (2026-05-01 修订版)
>
> **说明**: 按阶段拆解的功能任务索引，真实来源为各阶段 `feature_list_phase*.json`

---

## 阶段总览

| 阶段 | 名称 | 优先级 | 功能范围 | 数量 |
|---|---|---|---|---|
| **Phase 1** | 内核开发 (MVP) | P0 | p1-001 ~ p1-012 | 12 个 |
| **Phase 2** | 浏览器发现系统 | P1 | p2-001 ~ p2-005 | 5 个 |
| **Phase 3** | UI 构建 | P1 | p3-001 ~ p3-303 | 17 个 |
| **Phase 4** | 性能优化与测试 | P2 | p4-001 ~ p4-009 | 9 个 |

**合计**: 43 个功能

---

## Phase 1: 内核开发 (MVP) — P0

| ID | 任务 | 状态 | 依赖 |
|---|---|---|---|
| p1-001 | 项目初始化与 Entitlements 配置 | not_started | 无 |
| p1-002 | Info.plist 浏览器注册 | not_started | p1-001 |
| p1-003 | LinkFlowApp 入口 + AppDelegate URL 拦截 | not_started | p1-001, p1-002 |
| p1-004 | URL 事件串行队列 | not_started | p1-003 |
| p1-005 | URL 解析（ParsedURL） | not_started | p1-004 |
| p1-006 | 数据模型定义（Models/） | not_started | 无 |
| p1-007 | RuleStore 持久化 | not_started | p1-006 |
| p1-008 | RouterEngine 路由匹配引擎 | not_started | p1-006, p1-007 |
| p1-009 | URLDispatcher URL 分发执行器 | not_started | p1-006, p1-008 |
| p1-010 | Fallback 兜底逻辑 | not_started | p1-009, p1-011 |
| p1-011 | 硬编码浏览器白名单 | not_started | 无 |
| p1-012 | 错误处理与边界条件 | not_started | 贯穿所有任务 |

**关键链路**: 1.1 → 1.2 → 1.3 → 1.4 → 1.5 | 1.6 → 1.7 → 1.8 → 1.9 | 1.11 → 1.10

---

## Phase 2: 浏览器发现系统 — P1

| ID | 任务 | 状态 | 依赖 |
|---|---|---|---|
| p2-001 | 交集过滤扫描（BrowserScanner） | not_started | Phase 1 完成 |
| p2-002 | Chromium Profile 解析（ProfileParser） | not_started | p2-001 |
| p2-003 | Arc 浏览器特殊处理 | not_started | p2-001 |
| p2-004 | 浏览器状态监听（DefaultBrowserManager） | not_started | p2-001 |
| p2-005 | Login Item 注册（开机自启） | not_started | p2-004 |

**前置条件**: Phase 1 完成后开始
**软依赖**: p3-205 依赖 p2-001/p2-002；p3-208 依赖 p2-005

---

## Phase 3: UI 构建 — P1

### 3.0 设计系统（前置任务）

| ID | 任务 | 状态 | 依赖 |
|---|---|---|---|
| p3-001 | 设计系统常量（DesignTokens） | not_started | 无 |
| p3-002 | 颜色扩展（ColorExtensions） | not_started | p3-001 |
| p3-003 | 字体层级（Typography） | not_started | p3-001 |

### 3.1 Menu Bar 模块

| ID | 任务 | 状态 | 依赖 |
|---|---|---|---|
| p3-101 | MenuBarExtra 入口 | not_started | Phase 1 完成 |
| p3-102 | MenuBarView Popover | not_started | p3-101, p1-007 |
| p3-103 | 图标状态管理 | not_started | p3-101, p2-004 |
| p3-104 | 默认浏览器引导卡片 | not_started | p2-004, p3-001 |

### 3.2 配置窗口模块

| ID | 任务 | 状态 | 依赖 |
|---|---|---|---|
| p3-201 | NavigationSplitView 配置窗口布局 | not_started | Phase 1 完成 |
| p3-202 | 侧边栏导航（SidebarView） | not_started | p3-201 |
| p3-203 | 规则卡片（RuleCardView） | not_started | p3-201, p1-006 |
| p3-204 | 规则列表 + 拖拽排序（RuleListView） | not_started | p3-203 |
| p3-205 | 规则编辑器（RuleEditorView） | not_started | p3-204 |
| p3-206 | 正则实时验证 | not_started | p3-205 |
| p3-207 | 规则分组管理 CRUD | not_started | p3-202, p1-007 |
| p3-208 | 通用设置页（GeneralSettingsView） | not_started | p3-201 |
| p3-209 | 关于页（AboutView） | not_started | p3-201 |

### 3.3 视觉一致性

| ID | 任务 | 状态 | 依赖 |
|---|---|---|---|
| p3-301 | Notion 风格视觉统一 | not_started | p3-001 |

**并行说明**: Phase 3 可与 Phase 2 并行开发
**设计系统前置**: 所有 UI 任务依赖 3.0 设计系统

---

## Phase 4: 性能优化与测试 — P2

| ID | 任务 | 状态 | 依赖 |
|---|---|---|---|
| p4-001 | UI 懒加载 | not_started | Phase 2 + 3 完成 |
| p4-002 | 内存占用优化 | not_started | p4-001 |
| p4-003 | 冷启动优化 | not_started | p4-001 |
| p4-004 | 多浏览器共存测试 | not_started | Phase 2 + 3 完成 |
| p4-005 | 特殊 URL 测试 | not_started | Phase 1 完成 |
| p4-006 | 快速点击压力测试 | not_started | p1-004 |
| p4-007 | 双架构测试 | not_started | - |
| p4-008 | 本地构建与 Release Archive | not_started | p4-007 |
| p4-009 | DMG 本地打包 | not_started | p4-008 |

**前置条件**: Phase 2 + Phase 3 完成后开始（p4-005, p4-006 例外）

---

## 工作流说明

1. **任务选择**: 从 `feature_list_phase*.json` 中选择状态为 `not_started` 的功能
2. **实现**: 仅实现该功能，不触碰无关代码
3. **验证**: `swiftlint lint --strict` + 构建 + 测试
4. **更新**: 将状态改为 `passing` 并记录 evidence
5. **提交**: 引用功能 ID 的提交消息

---

## 文件清单

```
feature_index.md                  # 本文件，阶段总览和任务索引
feature_list_phase1.json          # Phase 1 详细任务（12个）
feature_list_phase2.json          # Phase 2 详细任务（5个）
feature_list_phase3.json          # Phase 3 详细任务（17个）
feature_list_phase4.json          # Phase 4 详细任务（9个）
```