# LinkFlow 版本复盘报告

更新时间：2026-05-01

## 1. 复盘目的

这份文档用于沉淀 LinkFlow 当前版本从 MVP 到发布交付的完整实现过程，重点记录：

- 版本范围内实际完成了什么
- 在实现和回归阶段踩过哪些坑
- 每个坑的根因是什么
- 我们最终采用了什么解决方案
- 哪些经验已经沉淀成工程规约、验证流程或发布脚本

这不是一份功能说明书，也不是 changelog。它更像一份“下次再做类似系统级 macOS 项目时，哪些地方最容易出事、应该怎么避坑”的经验档案。

## 2. 版本范围与最终状态

截至 2026-04-30，本轮版本已经完成以下阶段：

- Phase 1：内核开发（`p1-001 ~ p1-012`）
- Phase 2：浏览器发现系统（`p2-001 ~ p2-005`）
- Phase 3：UI 构建（`p3-101 ~ p3-303`）
- Phase 4：性能优化、测试与人工回归修复（`p4-001 ~ p4-016`）
- Phase 5：发布打包与交付验证（`p5-001 ~ p5-006`）

最终状态：

- [feature_list.json](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/feature_list.json:1) 中 54 个任务全部为 `passing`
- 当前没有处于 `in_progress` 的任务
- 本地构建、归档、DMG 打包链路已跑通
- 关键人工回归问题均已形成 bug report、修复任务和验证证据
- [README.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/README.md:1) 已与当前实现状态对齐

## 3. 这版真正交付了什么

从产品层面看，这版交付的不是单一功能，而是一条完整的桌面工作流：

- LinkFlow 可以作为默认浏览器接管 `http` / `https` 链接
- URL 会先进入串行事件队列，再进入解析、规则匹配与分发流程
- 规则支持前缀匹配、运行时构造正则匹配与优先级排序
- Chromium 浏览器支持按 Profile 定向分发
- Arc 浏览器支持优先复用当前 Space 新开标签页
- 菜单栏入口、设置窗口、规则编辑、通用设置、关于页都已可用
- 默认浏览器检测与引导流程已打通
- 最近拦截记录可持久化保存
- 冷启动、内存与 UI 懒加载等性能目标都做过独立验证
- Release archive 与 DMG 打包链路可独立复用
- 关键人工回归问题，如 Dock 图标、Menu Bar 弹层残留、重复实例启动等，均已修复

## 4. 复盘结论

这次实现过程里，最大的难点不是“业务逻辑本身复杂”，而是 LinkFlow 同时踩中了 macOS 桌面应用开发最容易出问题的几条边界：

- 默认浏览器接管
- Apple Events 与 Automation 权限
- Menu Bar App 运行形态
- SwiftUI 与 AppKit 混合边界
- 构建、测试、归档、DMG 的环境差异
- 单元测试通过但真实系统行为仍不对

如果只看代码，很容易误判为“项目已经差不多了”；但真实进入人工回归后会发现，桌面级产品真正的完成定义，远不止代码编译通过。

## 5. 关键坑点复盘

### 5.1 坑一：把“测试通过”误认为“系统行为正确”

#### 现象

在 Arc 分发方案早期，自动化测试和脚本字符串验证都通过了，但真实点击链接时，Arc 并没有按预期在当前 Space 中复用标签页。

#### 根因

最初的 AppleScript 方案过度依赖对 Arc `active space` 返回值的想象。脚本在代码层面是合法字符串，但 Arc 在真实运行时返回的对象并不能直接继续拿去做 `select`、`focus` 或 `make at` 等操作，最终触发了 `-1700`。

#### 解决方案

- 放弃只在测试替身里验证字符串结构
- 切到真实非沙箱 `osascript` 路径做桌面实测
- 把脚本收敛成更朴素、真实可执行的窗口级操作
- 保留单测，但把它定位成“回归保护”，而不是“真实行为证明”

#### 沉淀

- 涉及 Apple Events、Menu Bar、默认浏览器接管、窗口激活等能力时，必须做人肉桌面验证
- 单测适合钉住边界，不适合替代系统级行为验收

### 5.2 坑二：权限问题会伪装成逻辑问题

#### 现象

Arc 自动化脚本修正后，功能仍然没有稳定生效。日志进一步显示错误并非脚本语义，而是 `-1743` 授权拒绝。

#### 根因

系统没有授权 LinkFlow 控制 Arc，且项目当时缺少完整的自动化能力声明。逻辑层再正确，也会被 TCC 拦住。

#### 解决方案

- 在 [LinkFlow/Info.plist](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Info.plist:1) 中补充 `NSAppleEventsUsageDescription`
- 在 entitlements 中加入 `com.apple.security.automation.apple-events`
- 使用 `tccutil reset AppleEvents com.linkflow.app` 清理旧的拒绝记录
- 重新构建后进行人工授权验证

#### 沉淀

今后遇到 AppleScript / 自动化问题，应按以下顺序排查：

1. 脚本语义是否真实可跑
2. `Info.plist` / entitlements 是否声明完整
3. TCC 历史授权记录是否污染了当前验证

### 5.3 坑三：Menu Bar App 的“形态”不完全由代码入口决定

#### 现象

项目明明已经采用 `MenuBarExtra` 作为主入口，但运行时仍然显示 Dock 图标，并且像一个标准前台 App 那样拥有完整菜单栏和窗口行为。

#### 根因

项目源码层面虽然是 Menu Bar 入口，但产物级别缺少 `LSUIElement`，导致系统仍将其视为标准前台应用。

#### 解决方案

- 在 [LinkFlow/Info.plist](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/LinkFlow/Info.plist:1) 中补上 `LSUIElement`
- 重新构建并检查构建产物中的 `Contents/Info.plist`
- 通过真实运行态确认 Dock 图标不再出现

#### 沉淀

macOS 桌面产品必须区分三种验证层：

- 源码态
- 构建产物态
- 真实运行态

很多桌面行为最终由 bundle metadata 决定，不能只看 Swift 代码。

### 5.4 坑四：UI 问题不一定该去 App 层修

#### 现象

从 Menu Bar 打开配置窗口时，弹层没有自动消失，设置窗口与菜单弹层互相遮挡。

#### 错误尝试

最开始尝试在 `AppDelegate` 里直接关闭 `NSApp.keyWindow`，想从 AppKit 层统一收口菜单弹层。

#### 为什么失败

这条路径没有稳定解决 Menu Bar 弹层生命周期，还引入了系统提示音，说明问题不在全局窗口控制，而在 SwiftUI 当前展示上下文的关闭方式。

#### 解决方案

- 把修复下放到问题真正发生的层
- 在 `MenuBarView` 中先执行 SwiftUI 的 `dismiss()`
- 再通过 `DispatchQueue.main.async` 触发原有设置窗口打开动作

#### 沉淀

今后遇到类似问题：

- 展示层问题优先在展示层修
- 生命周期问题优先在生命周期最早节点修
- 不要过早上升到全局 AppKit 宿主控制

### 5.5 坑五：应用图标资源正确，不代表嵌入式展示正确

#### 现象

即使 `AppIcon.appiconset` 已经修正，默认浏览器确认弹窗里的图标仍然像“方形画布嵌小图标”，关于页里也存在类似不统一表现。

#### 根因

问题不在资源文件本身，而在嵌入式展示策略：

- `NSAlert` 默认不会自动按预期样式处理应用图标
- 关于页此前直接使用 `Image(appInfo.iconAssetName)`，没有统一的嵌入式渲染规范

#### 解决方案

- 抽出统一的 `EmbeddedAppIconRenderer`
- 对嵌入式应用图标施加统一的 inset、圆角裁切和透明边界规则
- 让默认浏览器确认弹窗、关于页、引导页复用同一套渲染结果

#### 沉淀

今后处理图标问题要先区分：

- 资源本身是否正确
- 应用内嵌展示是否符合平台规范

不要把“资源修正”和“展示渲染修正”混为一个问题。

### 5.6 坑六：冷启动优化真正难的是“系统什么时候把第一个 URL 送进来”

#### 现象

冷启动早期曾出现一个关键问题：LinkFlow 被系统拉起了，但第一个 URL 并没有在启动同步阶段送达，导致首次分发耗时远超目标。

#### 根因

`kAEGetURL` handler 注册时机偏后。应用已启动，但真正接收 URL 的窗口期已经错过了最理想的阶段。

#### 解决方案

- 将 URL Apple Event 注册从较晚节点前移到 `applicationWillFinishLaunching`
- 保留 phase timing 日志，继续拆解“被拉起”“收到 URL”“开始分发”“浏览器被系统唤起”几个阶段
- 调整任务验收口径，明确区分“LinkFlow 自身耗时”和“第三方浏览器被系统唤起耗时”

#### 沉淀

对于系统接管型应用，冷启动优化不能只看总耗时，必须拆阶段看：

- App 被系统拉起耗时
- URL 是否及时送达
- 应用内部何时开始真正分发
- 第三方应用被唤起耗时

否则会把不受自己控制的时间也误算进产品逻辑。

### 5.7 坑七：重复启动问题必须在启动最早阶段兜住

#### 现象

当系统中已经有一个 LinkFlow 在运行时，再次强制启动应用，会继续拉起第二个实例，且不会提示“已在运行”。

#### 根因

启动链路原先没有“已有实例检测”这一步。等到后续初始化开始时，重复实例其实已经走进了 Apple Event 注册、路由初始化等路径。

#### 解决方案

- 新增 `AppInstanceCoordinator`
- 在 `applicationWillFinishLaunching` 最早阶段查询同 bundle id 的其他实例
- 检测到重复实例后：
  - 提示“LinkFlow 已在运行”
  - 激活已有实例
  - 终止当前新实例
  - 跳过后续初始化

#### 沉淀

这类问题不能放到 `didFinishLaunching` 或更后面修。凡是涉及启动链路裁剪、单实例、默认浏览器抢占、事件注册时机的逻辑，都要尽量前移。

### 5.8 坑八：发布链路不能依赖操作者本机的当前 shell 环境

#### 现象

项目已经能正常 build，但执行 `xcodebuild archive` 时仍然会因为开发目录指向 `CommandLineTools` 而失败或不稳定。

#### 根因

Archive 这类发布动作依赖完整 Xcode，而不是仅依赖 Command Line Tools。把这件事留给操作者的 shell 环境去决定，风险很大。

#### 解决方案

- 新增 [script/archive_release.sh](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/script/archive_release.sh:1)
- 脚本内部强制设置 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`
- 归档完成后附加 `codesign --verify --deep --strict`
- 同时补齐 `LSApplicationCategoryType`，消除 archive 警告

#### 沉淀

发布链路要尽可能脚本化、固定化，避免依赖“当前机器刚好配对了”。

### 5.9 坑九：DMG 打包问题很多时候不是代码问题，而是环境问题

#### 现象

`hdiutil create` 在当前沙箱环境里报 `create failed - 设备未配置`，如果只看报错，很容易误以为是打包目录或命令参数问题。

#### 根因

这是运行环境限制，不是脚本逻辑错误。

#### 解决方案

- 保持 `package_dmg.sh` 逻辑简洁稳定
- 将真正的 DMG 创建、挂载、验证切换到非沙箱环境中执行
- 附带挂载检查、`Applications` 快捷入口验证、安装启动验证

#### 沉淀

今后涉及：

- `xcodebuild test`
- Apple Events
- TCC
- `hdiutil`
- GUI 启动或挂载验证

都应优先按非沙箱路径规划验证，不要在沙箱里反复怀疑代码。

### 5.10 坑十：回归问题如果不制度化记录，很快会失控

#### 现象

进入后期后，新增问题多数不再是“新功能未实现”，而是人工回归中发现的真实桌面缺陷，例如：

- Arc 当前 Space 复用失败
- 设置页导航点击异常
- Dock 图标误显示
- 通用设置页布局异常
- 规则拖拽排序不真实生效
- Menu Bar 打开设置时弹层残留
- 重复启动未去重

#### 风险

如果这些问题只存在于对话里，就会出现：

- 任务状态失真
- 修复与验证边界不清
- 后续会话丢失上下文
- 已知坑重复被踩

#### 解决方案

- 扩展 [feature_list.json](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/feature_list.json:1) 的 Phase 4 为“性能优化、测试与人工回归修复”
- 新增 Phase 5 承接发布收尾工作
- 强制所有人工回归问题都走：
  - bug report
  - feature task
  - session-handoff 记录
  - 人工复测后再切 `passing`

#### 沉淀

后期桌面产品开发最重要的不是“继续加功能”，而是把真实回归问题拉进和功能同等级的管理体系。

## 6. 从这次执行过程反推，产品设计和规约设计有哪些可反思之处

这次复盘不只应该停留在“代码哪里写错了”，还应该继续往前追一层：为什么这些问题会有机会进入实现和回归阶段？哪些其实不是单点实现问题，而是产品设计或规约设计在一开始还不够完整？

### 6.1 产品设计层面的反思

#### 6.1.1 系统级行为写了目标，但没有同时写清验收口径

在产品层面，我们很早就定义了很多正确的目标行为，例如：

- Arc 需要优先复用当前 Space
- LinkFlow 应该以 Menu Bar App 形态存在
- 重复启动时应该提示“已在运行”
- 默认浏览器确认弹窗应该有一致的应用图标展示

这些目标本身没有问题，但一开始文档里更多是在描述“结果”，而不是同时描述“如何证明这个结果真的成立”。

对于普通业务页面，这样做通常问题不大；但对于系统级 macOS 产品，这会直接带来一个后果：开发阶段很容易先交出“代码上看起来差不多”的实现，而真实桌面路径下的验收方式要等到人工回归时才慢慢补齐。

这次多个回归问题都说明了这一点：

- Arc 复用当前 Space，不是看单测过没过，而是看真实 Arc 窗口里是否在当前 Space 打开
- Menu Bar App，不是看入口是不是 `MenuBarExtra`，而是看运行态是否真的没有 Dock 图标
- 重复实例去重，不是看分支逻辑写了没有，而是看真实桌面再次拉起时是否只保留一个实例

结论是：系统级产品的 PRD 不能只写目标行为，还应为关键系统能力补一行“验收方式”或“验证口径”。

#### 6.1.2 平台特例在设计上暴露得还不够早

Arc 是本轮最典型的例外。它不是简单意义上的“新增一个浏览器适配项”，而是分发语义和 Safari / Chrome 都不一样的特例系统。

早期如果仅把它看成 `BrowserScanner` 里又多了一条 bundle id，或者 `URLDispatcher` 里又多了一条分支，就会低估问题复杂度。直到后面真正进入 AppleScript、Automation 权限、当前 Space 复用、窗口激活等细节时，才会发现它本质上是一个单独的产品行为。

这件事反推出来的设计问题是：

- 有些“例外路径”不能只藏在技术实现里
- 当某个产品行为已经明显背离通用模型时，应尽早在产品文档和架构文档中显式声明它是特例

后面我们把 Arc 行为补进 `AGENTS.md`、`PRODUCT.md`、`ARCHITECTURE.md`，其实就是在补这层设计暴露。

#### 6.1.3 “视觉正确”和“系统正确”需要在产品设计中被拆开

这次围绕 App Icon、Menu Bar 形态、默认浏览器确认弹窗、关于页嵌入式图标的几轮修复，说明产品文档里原先对“正确”的定义有些混合。

例如：

- App Icon 资源正确
- Alert 中的嵌入式图标展示正确
- 运行时 Menu Bar App 形态正确

这三件事都和“产品看起来是否对”有关，但本质上分别属于：

- 资源资产规范
- 组件内嵌展示规范
- 应用运行形态规范

如果设计层不拆开，执行时就很容易出现一种错觉：第一个问题修完以后，整个问题就结束了。实际上只是修复了其中一个维度。

这次之后可以明确一条经验：凡是涉及桌面应用视觉与系统形态的问题，产品定义应尽量拆成“资源层”“嵌入展示层”“运行形态层”。

### 6.2 规约设计层面的反思

#### 6.2.1 规约一开始更强调“怎么写代码”，还不够强调“怎么证明代码真的成立”

`AGENTS.md` 在早期已经很好地约束了架构边界、模块依赖、单任务推进、验证要求和 feature status 纪律，但随着项目推进到系统行为和发布交付阶段，我们发现另一类约束也非常重要：

- 哪些问题必须在真实桌面路径验证
- 哪些命令默认就应该走非沙箱
- 哪些结果不能只看源码，必须看构建产物
- 哪些权限问题要优先排查 `Info.plist` 和 entitlements

这些经验后来逐步补进了规约，但它们的重要性在项目后半段已经被证明是“一级规则”，不只是附加说明。

换句话说，这次复盘能看到一个很清楚的变化：项目规约从“代码工程约束”升级成了“桌面产品交付约束”。

#### 6.2.2 完成定义还应更明确地区分源码态、产物态、运行态

现有完成定义已经包含：

- 编译通过
- 应用打包并启动正常
- 任务状态与证据齐全
- 单元测试通过
- 日志中没有错误

这些条目总体是对的，但执行过程中反复暴露出一个问题：桌面产品很多错误根本不在源码态，而在产物态和运行态。

本版本里典型的例子包括：

- `LSUIElement`
- `NSAppleEventsUsageDescription`
- `LSApplicationCategoryType`
- DMG 内目录结构与挂载后内容
- Archive 内 `.app` 是否可直接启动

如果完成定义不显式区分这三层，就容易默认“源码改对了 = 产品改对了”。

这次项目之后，可以把完成定义理解为三段式：

1. 源码态正确：架构、逻辑、测试、lint 正确
2. 产物态正确：plist、entitlements、archive、dmg 结构正确
3. 运行态正确：真实桌面路径下行为正确

#### 6.2.3 `clean-state-checklist.md` 当前还是提醒型，不够操作型

目前的 checklist 内容是有价值的，但偏抽象，例如：

- 标准启动路径仍然可用
- 标准验证路径仍然可运行
- 没有任何半成品步骤处于未记录状态

这些判断在复盘里都成立，但在实际执行时，它们更像人工提醒，而不是可直接逐项执行的操作。

从这次经验看，未来更理想的 checklist 应该更像“最终验收脚本目录”，例如把抽象项拆成可以直接勾选的桌面路径：

- 默认浏览器点击 `https://example.com` 是否进入 LinkFlow
- 从 Menu Bar 打开设置时弹层是否先消失
- `open -n` 再次启动时是否只保留一个实例
- archive 内 `.app` 是否可运行
- DMG 挂载后是否同时包含 `LinkFlow.app` 与 `Applications` 快捷入口

这次没有改 checklist 文档本身，但复盘应该明确指出：当前 checklist 是“足够提醒”，还不是“足够操作”。

#### 6.2.4 原始任务编排更适合线性开发，不够适合后期回归修复阶段

项目一开始的任务结构是典型的功能推进型阶段拆解，这对于 MVP、浏览器发现和 UI 搭建是很有效的。

但进入后期后，问题结构明显变化了：

- 不再是“某功能完全没做”
- 而是“功能大体存在，但真实桌面行为不稳定”
- 这些问题常常跨 UI、系统权限、产物元数据、运行态验证

这就是为什么后来要把 Phase 4 扩展为“性能优化、测试与人工回归修复”，并新增 Phase 5 专门承接发布打包与交付验证。

这件事本身说明，原始规约更偏向线性功能开发，对后期桌面产品收尾阶段的支持还不够强。后期需要的不再只是功能切片，而是：

- 回归问题纳入正式任务系统
- 修复必须绑定人工复测
- 发布链路拥有单独阶段和证据标准

### 6.3 这次最值得保留的高层经验

#### 6.3.1 系统级产品的设计文档必须带“验证方式”

对桌面系统产品来说，“设计”如果不同时规定验证方式，后面就一定有人会在错误的层级上宣布完成。

#### 6.3.2 规约不能只限制实现方式，也要限制验收方式

一个成熟的桌面工程规约，不应只回答“代码怎么写”，还应回答：

- 哪些问题必须人肉回归
- 哪些能力必须看产物
- 哪些验证必须在非沙箱环境完成

#### 6.3.3 进入后期后，项目管理模型要从“功能开发”切换到“系统收口”

这次版本真正的难点出现在后半程，而不是前半程。说明桌面产品在后期更像一组系统收口工作，而不是继续堆功能点。

这也解释了为什么回归修复、产物验证、交付脚本和文档沉淀在本轮如此重要。

## 7. 这次项目中哪些方法被证明是有效的

### 6.1 独立 DerivedData 目录

在多轮 build / test / archive / 手工验证并行推进过程中，始终给不同验证动作分配独立 `DerivedData` 目录，显著降低了：

- `build.db locked`
- 伪失败
- 互相污染旧产物

### 6.2 先补日志和阶段打点，再谈优化

冷启动、Arc 分发、fallback 行为、重复启动等问题，都是先通过日志和 phase timing 把问题切成阶段，再精准修正。这个策略比“盲改逻辑再重试”高效得多。

### 6.3 单测与人工验证并用

真正有效的节奏是：

- 单测钉住逻辑边界
- 桌面实测验证系统行为
- 回归问题再写成长期测试保护

单独依赖其中一种都不够。

### 6.4 发布动作脚本化

`archive_release.sh` 和 `package_dmg.sh` 的价值不只是“方便”，更重要的是把环境假设写进脚本，减少人为差异。

## 8. 这次项目中哪些地方最容易再次踩坑

以下区域今后仍应被视为高风险区：

- Apple Events 与自动化授权
- 默认浏览器接管链路
- Menu Bar App 运行形态
- SwiftUI 与 AppKit 混合窗口管理
- Arc 特殊分发与 Space 行为
- 构建产物元数据与源码配置不一致
- 沙箱与非沙箱验证差异
- 人工回归中才会暴露的真实桌面交互

## 9. 给下一轮开发的建议

### 8.1 技术建议

- 新增系统级能力前，先决定最终如何验证真实桌面路径
- 需要系统权限的能力，先补 `Info.plist` / entitlements，再写逻辑
- 与浏览器或窗口自动化相关的功能，默认需要人肉回归
- 对所有分发链路保留高信号日志，不要过早删掉

### 8.2 流程建议

- 保持“一个任务一个状态一个证据”的 feature_list 纪律
- 所有人工回归 bug 都必须创建文档与任务，不接受口头修复
- 在宣布“版本完成”前，记得真正落实 [clean-state-checklist.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/clean-state-checklist.md:1) 的逐项勾选

### 8.3 文档建议

- 当产品目标、技术口径或验收边界改变时，要优先更新：
  - [AGENTS.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/AGENTS.md:1)
  - [doc/PRODUCT.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/doc/PRODUCT.md:1)
  - [doc/ARCHITECTURE.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/doc/ARCHITECTURE.md:1)
  - [session-handoff.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/session-handoff.md:1)

否则后面的实现、验证和交接会逐渐偏离真实情况。

## 10. 最终结论

LinkFlow 这版的真正成果，不只是把 54 个任务做成了 `passing`，而是把一组原本很容易散落在聊天记录和个人经验里的桌面开发坑，转成了可重复使用的工程资产：

- 有任务状态
- 有 bug report
- 有自动化测试
- 有人工验证证据
- 有归档与打包脚本
- 有交接文档
- 有这份复盘

这意味着下一次不论是继续扩展功能，还是换人接手，都不用再从“Arc 为什么不听话”“为什么明明是 Menu Bar App 还会出现在 Dock”“为什么 DMG 命令在这里不工作”这些问题上重新交学费。
