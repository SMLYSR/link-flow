# LinkFlow Design System

> **版本**: v1.0 | **日期**: 2026-05-01 | **状态**: APPROVED
> **设计方向**: Linear-style Soft UI — Apple Native + Notion Minimalism
> **参考**: Linear / Raycast / Arc Browser 的 UI 设计语言

---

## 一、产品上下文

| 维度 | 内容 |
|---|---|
| **这是什么** | macOS Menu Bar URL 编排工具。注册为系统默认浏览器，拦截所有 http/https 点击，按规则分发到指定浏览器 + Profile |
| **谁用** | 使用多浏览器多 Profile 的开发者 / 知识工作者 |
| **空间** | 开发者工具 / 效率软件 |
| **产品类型** | macOS 原生桌面 Menu Bar Agent App（非沙盒） |
| **设计诉求** | 轻量、无负担、精准、安静 — 不抢用户注意力 |

---

## 二、设计原则

1. **视觉极简**：字体和间距承担所有视觉工作，无装饰元素
2. **克制用色**：颜色仅用于语义（状态/动作），不用于装饰
3. **系统原生**：SF Pro 系统字体，无外部加载，零依赖
4. **交互即时**：每个操作都有明确反馈，动效克制但有意义
5. **Dark Mode 优先适配**：所有设计决策先考虑深色环境

---

## 三、颜色系统

### 3.1 Light Mode

```swift
// Color palette
.bg-base:       #F7F8F8   // 极浅灰背景（页面底色）
.bg-surface:    #FFFFFF   // 卡片/面板（纯白）
.bg-hover:      #F3F4F6   // 悬停态背景
.bg-active:     #EEF2FF   // 激活态背景（侧边栏选中）

.text-primary:  #1A1A1A   // 主文字（标题、重要信息）
.text-secondary:#6B7280   // 次要文字（描述、元信息）
.text-muted:    #9CA3AF   // 弱提示文字（时间戳、占位符）
.text-inverse:  #FFFFFF   // 反色文字（在强调色上的文字）

.accent-primary: #FF6B35  // 活力橙（主要动作、激活状态）
.accent-secondary: #6366F1 // Indigo（Fallback / 异常状态）

.semantic-success:  #22C55E // 成功
.semantic-warning:  #F59E0B // 警告
.semantic-error:    #EF4444 // 错误

.border-subtle:  #E5E7EB  // 细微分隔线
.border-default:  #D1D5DB  // 标准边框
```

### 3.2 Dark Mode

重新设计浅色表面。饱和度降低约 15%，背景对比度提升。

```swift
.bg-base:       #0F1117   // 深色背景
.bg-surface:    #1A1D27   // 深色卡片
.bg-hover:      #252A37   // 深色悬停
.bg-active:     #2D3148   // 深色激活

.text-primary:  #F9FAFB   // 亮色主文字
.text-secondary:#9CA3AF   // 次要文字
.text-muted:    #6B7280   // 弱文字

.accent-primary: #FF8F5A   // 橙加深 10%
.accent-secondary: #818CF8 // Indigo 加深 10%

.semantic-success: #4ADE80
.semantic-warning: #FBBF24
.semantic-error:   #F87171

.border-subtle:  #2D3148
.border-default: #3D4356
```

### 3.3 语义色用途

| 颜色 | 用途 |
|---|---|
| `#FF6B35` / `#FF8F5A` | 主要动作按钮、规则卡片选中边框、MenuBar 活跃图标 |
| `#6366F1` / `#818CF8` | Sidebar 选中态、Fallback 相关提示 |
| `#22C55E` / `#4ADE80` | 正则验证通过、匹配成功 |
| `#EF4444` / `#F87171` | 正则验证失败、错误状态 |
| `#F59E0B` / `#FBBF24` | 正则模式 badge |

---

## 四、字体系统

### 4.1 字体栈

```swift
font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", "SF Pro Rounded", sans-serif
font-mono:   "SF Mono", "Menlo", monospace
```

- **零外部加载**：全部使用 Apple 系统字体，macOS 13+ 原生支持
- **禁用字体**：Inter, Roboto, Arial, Poppins, Space Grotesk（避免 AI 收敛噪声）

### 4.2 字号层级

| 级别 | 尺寸 | 字重 | 用途 |
|---|---|---|---|
| Title | 18px | 600 | 规则卡片标题、窗口标题 |
| Body | 14px | 400 | 正文、描述 |
| Caption | 12px | 400 | 时间戳、次要描述 |
| Micro | 11px | 500 | Badge 标签、角标 |
| Mono | 12px | 400 | URL、正则表达式（等宽展示） |

### 4.3 字重使用

- **600**：标题、规则名、重要标签
- **500**：侧边栏激活项、按钮文字
- **400**：正文、描述、输入框

---

## 五、间距系统

**基准单位**: 4px

| 标记 | 值 | 用途 |
|---|---|---|
| `space-1` | 4px | 微元素间距（同色元素间） |
| `space-2` | 8px | 同组元素间距（icon + label） |
| `space-3` | 12px | 组件内 padding（小按钮） |
| `space-4` | 16px | 组件间距（列表项之间） |
| `space-5` | 20px | 大区块间距（section 之间） |
| `space-6` | 24px | 区块间分隔（面板内区块） |
| `space-8` | 32px | 大区块间距（页面级） |

---

## 六、圆角与阴影

### 6.1 圆角层级

| 标记 | 值 | 用途 |
|---|---|---|
| `radius-sm` | 6px | 按钮、输入框、Badge |
| `radius-md` | 10px | 卡片、面板、Popover |
| `radius-lg` | 14px | 大面板、Settings 窗口 |
| `radius-full` | 9999px | 胶囊标签、头像、Toggle 轨道 |

### 6.2 阴影层级

```swift
shadow-card:    0 2px 8px rgba(0,0,0,0.08)     // 默认卡片
shadow-popover: 0 8px 24px rgba(0,0,0,0.12)    // 浮层、Popover
shadow-modal:   0 20px 48px rgba(0,0,0,0.18)    // Settings 主窗口
```

---

## 七、动效系统

| 用途 | 时长 | 曲线 |
|---|---|---|
| Micro（hover/active） | 80ms | ease-out |
| Short（toggle/expand） | 150ms | spring (0.5, 0.8) |
| Medium（panel open） | 250ms | spring (0.4, 0.7) |
| Long（page transition） | 350ms | ease-in-out |

**原则**：动效服务于反馈，不做装饰。每个动画都有明确的操作对应。

---

## 八、图标规范

- **来源**：SF Symbols，单线型描边风格
- **渲染模式**：`.symbolRenderingMode(.monochrome)`
- **尺寸**：16px（Popover）、14px（Settings 内联）、20px（侧边栏激活项）
- **颜色**：跟随当前文字颜色（`currentColor / inherit`），无自定义色

---

## 九、组件规范

### 9.1 MenuBar Popover

**尺寸**: 320px × ~400px（高度动态，最小 360px）

**结构（从上到下）**：

```
┌──────────────────────────────┐
│  LinkFlow           [●]      │  ← Header: logo + name + 全局拦截开关
├──────────────────────────────┤
│  [默认浏览器引导卡片]          │  ← 非默认时显示（见 §9.1.1）
│  [最近路由]                  │  ← Section header（仅当有记录时）
│  ┌──────────────────────────┐│
│  │ github.com/user/pull/3421││  ← URL 行（等宽字体，截断到可见宽度）
│  │ GitHub → Chrome 工作    ││  ← 命中规则 + 目标浏览器
│  └──────────────────────────┘│  ← 每条高 56px，无分隔线，靠间距分离
│  ... (最多 5 条)              │
├──────────────────────────────┤
│  [打开配置...]               │  ← 次要动作按钮
│  [退出 LinkFlow]             │  ← 危险操作，红色 hover
└──────────────────────────────┘
```

**交互**：
- 点击"打开配置..." → 打开独立 Settings 窗口
- 点击 Recent URL 行 → 使用相同规则重新打开该 URL
- 全局 Toggle → 开启/关闭拦截（开启 = 活跃图标，关闭 = 暂停图标）

#### 9.1.1 默认浏览器引导卡片

**触发条件**：`isDefaultBrowser == false` 时显示，位于"最近路由"上方

**结构**：
```
┌────────────────────────────────────┐
│  [!]  当前不是默认浏览器             │  ← 橙色警告图标 + 标题
│      LinkFlow 目前不会自动拦截链接。 │
│      请在系统设置中将其设为默认。    │
│                                     │
│  [打开系统设置]  [刷新状态]          │  ← 主按钮 + 次要按钮
└────────────────────────────────────┘
```

**视觉**：
- 背景：`linear-gradient(135deg, #FFF7ED 0%, #FFFBF5 100%)`（Light）
- 边框：`1px solid #FED7AA`
- 圆角：`radius-md`
- 主按钮：`accent-primary` 橙色填充
- 次要按钮：透明底 + `border-default` 边框

---

### 9.2 Settings 窗口

**最小尺寸**: 800 × 600px

**三栏布局**：

```
┌──────────┬─────────────────────────┬──────────────┐
│ Sidebar  │    Rule List            │   Editor      │
│ (180px) │    (flex: 1)            │   (280px)     │
│          │                         │               │
│ [Logo]   │  [+ 添加规则]           │  [编辑规则]   │
│          │                         │               │
│ 全部规则 │  ┌─────────────────┐    │  规则名称     │
│ ─ 分组 ─ │  │ 规则卡片        │    │  匹配模式     │
│ 开发     │  └─────────────────┘    │  匹配内容     │
│ 社交     │  ┌─────────────────┐    │  测试 URL     │
│ 金融     │  │ 规则卡片        │    │  目标浏览器   │
│ ──────── │  └─────────────────┘    │  目标 Profile │
│ 通用设置 │                         │               │
│ 关于     │                         │  [保存规则]   │
└──────────┴─────────────────────────┴──────────────┘
```

#### Sidebar（导航栏）

- 宽度：180px，固定
- 顶部：Logo（24px 橙色方块 + "LinkFlow" 文字）
- 导航项：图标 + 文字，激活态 = 左侧 3px 橙色竖条 + 浅紫背景
- 分组间用 1px 分隔线 + 小号分组标签文字

#### Rule List（规则列表，中间栏）

- 宽度：弹性拉伸，最小 300px
- 顶部："全部规则" 标题 + "+ 添加规则" 按钮
- 规则卡片：Notion Block 风格（见 §9.2.1）
- 空状态：居中插画 + "添加第一条规则" 引导

#### Editor（规则编辑，右侧栏）

- 宽度：280px，固定
- 选中规则后显示编辑表单（见 §9.2.2）
- 无选中时显示空状态

---

### 9.2.1 规则卡片

**视觉规格**：
- 背景：`bg-surface` 纯白
- 边框：`1px solid border-subtle`
- 阴影：`shadow-card`
- 圆角：`radius-md`
- 内边距：`14px 16px`
- 悬停：边框变为 `accent-primary`，阴影加深
- 选中：背景 `#FFFBF8`（极淡橙）

**卡片内部结构**：

```
┌─────────────────────────────────────┐
│ 规则名称                   [●/○]   │  ← 规则名 + 启用 Toggle
│ [前缀] https://github.com/         │  ← Mode badge + pattern
│ Chrome 工作                ⠿ ✎ ✕  │  ← 目标浏览器 chip + 操作
└─────────────────────────────────────┘
```

- **Mode Badge**：
  - 前缀：`background #EEF2FF, color #6366F1`
  - 正则：`background #FEF3C7, color #D97706`
- **目标浏览器 Chip**：`background #FFF4ED, color #FF6B35`，胶囊形状
- **操作按钮**：拖拽手柄 ⠿ / 编辑 ✎ / 删除 ✕，悬停时显示
- **启用 Toggle**：小圆角Toggle，橙色=启用，灰色=禁用

---

### 9.2.2 规则编辑表单

**字段**：

| 字段 | 类型 | 规格 |
|---|---|---|
| 规则名称 | TextField | 最大 50 字符 |
| 匹配模式 | SegmentedPicker | 前缀 \| 正则 |
| 匹配内容 | TextField（等宽） | 实时校验，红色边框+错误提示 / 绿色边框+成功提示 |
| 测试 URL | TextField（等宽） | 实时显示匹配结果（绿色=匹配，灰色=不匹配） |
| 目标浏览器 | Picker Dropdown | 从自动探测列表中选择，显示浏览器图标 + 名称 |
| 目标 Profile | Picker Dropdown | 从所选浏览器的 Profile 列表中选择，可选 |
| 分组 | Picker Dropdown | 从现有分组中选择 |

**验证反馈**：
- 无效正则：`border-color: semantic-error`，下方显示错误信息
- 有效正则：`border-color: semantic-success`，下方显示绿色成功标识
- 测试 URL 匹配：显示"✓ 匹配结果: [规则名]"

---

## 十、交互状态规范

### 10.1 组件状态

| 状态 | 视觉表现 |
|---|---|
| Default | 正常外观 |
| Hover | `bg-hover` 背景，80ms 过渡 |
| Active / Pressed | 轻微内凹感（深色背景） |
| Disabled | `text-muted`，`opacity: 0.5`，禁止点击 |
| Loading | 替换内容为 spinner，不改变布局 |
| Focus | `outline: none`，改用 `box-shadow` 环（无障碍兼容） |

### 10.2 输入框状态

```swift
Default:  border-color = border-default
Focus:    border-color = accent-primary
          box-shadow: 0 0 0 3px rgba(255,107,53,0.12)
Error:    border-color = semantic-error
Success:  border-color = semantic-success
```

---

## 十一、空状态设计

| 场景 | 设计 |
|---|---|
| 无规则（规则列表） | 居中插画（简单线条图）+ "还没有规则，点击添加第一条" + "+ 添加规则" 按钮 |
| 无 Recent URL（Popover） | 不显示"最近路由" section，直接显示底部按钮 |
| Editor 无选中 | 右侧栏显示空状态："选择一个规则编辑，或添加新规则" |

---

## 十二、决策记录

| 日期 | 决策 | 理由 |
|---|---|---|
| 2026-05-01 | 初始设计系统 | 基于 Linear-style Soft UI，参考截图风格创建 |
| 2026-05-01 | 强调色 #FF6B35 | 替代 Notion 蓝，更有个性，适合工具类应用 |
| 2026-05-01 | 基准间距 4px | 与 PRD §3.1 设计原则一致 |
| 2026-05-01 | SF Pro 系统字体 | 零外部依赖，原生感，与 Apple 生态一致 |
| 2026-05-01 | 默认浏览器引导卡片 | 非默认时显示在 Popover 顶部，引导用户设置 |