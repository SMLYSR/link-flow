# 会话交接

## 本次会话时间：
2026-04-30

## 当前进行中

- 当前没有进行中的功能任务；`feature_list.json` 已回到全量 `passing` 状态。

## 完成并验证了什么

- **版本复盘文档归档**：已新增 [doc/POSTMORTEM.md](/Users/joker/developer/workspace/joker-sp/zhangcb/AI-Lab/AI%20Lab/Vibe%20Coding/LinkFlow/doc/POSTMORTEM.md:1)。
  - 文档基于 `feature_list.json`、`session-handoff.md`、`AGENTS.md`、发布脚本与各轮人工回归记录，系统整理了本版本从 MVP 到发布交付的关键坑点、根因、修复手段与流程沉淀。
  - 后续如果需要做版本回顾、交接 onboarding、复用打包流程或继续承接桌面级回归问题，优先先读这份复盘，再回看对应任务和 bug report。

- **p4-016 App 已在运行时缺少实例去重检查，导致重复启动会继续打开第二个实例**：已完成修复，并通过用户人工复测确认。
  - 用户 2026-04-30 新反馈：当前已有一个 LinkFlow 正在运行时，再次手动打开应用不会提示“已在运行”，第二个实例仍会继续启动。
  - 当前定位结论：
    - `LinkFlow/App/AppDelegate.swift` 的启动链路原先只有 URL Apple Event 注册和路由初始化，没有在最早阶段检查“相同 bundle id 的其他运行中实例”。
    - 因为缺少 singleton/去重协调器，手动重复启动会让第二个 LinkFlow 继续走完整启动流程。
  - 本轮修正：
    - 新增 `LinkFlow/App/AppInstanceCoordinator.swift`，统一封装运行实例枚举与激活能力。
    - `AppDelegate` 现在会在 `applicationWillFinishLaunching` 最早期检测重复实例；若发现已有实例，就弹出“LinkFlow 已在运行”提示、激活已有实例、终止当前重复实例，并跳过后续初始化。
    - `LinkFlowTests/AppDelegateLaunchLifecycleTests.swift` 已新增对应单测，钉住 duplicate path 下“不注册 handler / 不开始 cold start / 会提示并终止”的行为。
  - 验证结果：
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict --no-cache LinkFlow LinkFlowTests` 通过，85 个 Swift 文件 `0 violations`。
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-016-build` 成功，输出 `** BUILD SUCCEEDED **`。
    - 非沙箱 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-016-test-final -only-testing:LinkFlowTests/AppDelegateLaunchLifecycleTests` 通过，3 tests、0 failures；测试日志中可见 `Duplicate launch detected`。
    - 用户人工复测确认通过：已有一个 LinkFlow 运行时，再次拉起应用后不会留下第二个常驻实例。

- **p5-002 DMG 本地打包**：已完成并验证通过。
  - 当前定位结论：
    - `p5-001` 产出的 `.xcarchive` 已可作为稳定输入，DMG 打包只需补一条复用 archive 的本地分发脚本。
    - 在当前沙箱里直接跑 `hdiutil create` 会报 `create failed - 设备未配置`，因此真实 DMG 生成和挂载验证需要切到非沙箱命令执行。
  - 本轮修正：
    - 新增 `script/package_dmg.sh`，自动从 `.xcarchive` 提取 `LinkFlow.app`，构建 staging 目录，加入 `Applications -> /Applications` 符号链接，并用 `hdiutil create -format UDZO` 生成只读压缩 DMG。
    - `feature_list.json` 已将 `p5-002` 从 `not_started` → `in_progress` → `passing`，并写入 DMG 生成、挂载与安装启动验证证据。
  - 验证结果：
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict --no-cache LinkFlow LinkFlowTests` 通过，84 个 Swift 文件 `0 violations`。
    - 非沙箱执行 `script/package_dmg.sh .build/archives/LinkFlow-p5-001.xcarchive .build/dmg/LinkFlow-p5-002.dmg` 成功，`hdiutil verify` 返回镜像有效。
    - `hdiutil attach .build/dmg/LinkFlow-p5-002.dmg -mountpoint .build/mounts/LinkFlow-p5-002 -readonly -nobrowse -noautoopen` 成功挂载；卷内存在 `LinkFlow.app` 与 `Applications -> /Applications`。
    - 通过 `ditto` 将 DMG 内应用复制到 `/Applications/LinkFlow-DMG-Verify.app` 后，`/usr/bin/open -n` 成功启动；`pgrep -fl '/Applications/LinkFlow-DMG-Verify.app/Contents/MacOS/LinkFlow'` 返回运行进程，确认安装后可正常运行。

- **p5-001 本地构建与 Release Archive**：已完成并验证通过。
  - 当前定位结论：
    - 工程本身已具备 Release Archive 能力，但终端默认活跃开发目录指向 `/Library/Developer/CommandLineTools`，如果不显式切回完整 Xcode，直接 `xcodebuild archive` 会失败。
    - 归档阶段还缺一项发布元数据：`LinkFlow/Info.plist` 没有 `LSApplicationCategoryType`，会触发 `No App Category is set for target 'LinkFlow'` 警告。
  - 本轮修正：
    - 新增 `script/archive_release.sh`，统一使用 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` 执行 `xcodebuild archive`，并在归档完成后对 archive 内 `.app` 执行 `codesign --verify --deep --strict --verbose=2`。
    - `LinkFlow/Info.plist` 新增 `LSApplicationCategoryType=public.app-category.productivity`，补齐发布分类元数据并移除 archive 警告。
    - `feature_list.json` 已将 `p5-001` 从 `not_started` → `in_progress` → `passing`，并写入本轮验证证据。
  - 验证结果：
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict --no-cache LinkFlow LinkFlowTests` 通过，84 个 Swift 文件 `0 violations`。
    - `script/archive_release.sh .build/archives/LinkFlow-p5-001.xcarchive` 通过，输出 `** ARCHIVE SUCCEEDED **`，且 `codesign` 校验 archive 内 `LinkFlow.app` 有效。
    - `/usr/bin/open -n .build/archives/LinkFlow-p5-001.xcarchive/Products/Applications/LinkFlow.app` 可直接拉起归档产物；`pgrep -fl LinkFlow` 能看到 archive 内可执行文件路径，说明导出的 `.app` 可在本机启动运行。

- **p4-015 从 Menu Bar 打开配置时菜单弹层未自动消失，导致与设置窗口互相遮挡**：已完成修复，并通过用户人工复测确认。
  - 用户在 2026-04-30 新反馈：从 Menu Bar 点击“打开配置…”时，设置窗口虽然会正常弹出，但原菜单弹层没有自动收起，导致两层界面同时停留在屏幕上、互相遮挡。
  - 当前定位结论：
    - `LinkFlow/App/LinkFlowApp.swift` 中，Menu Bar 菜单把“打开配置…”动作传给 `AppDelegate.showSettingsWindow()`
    - `LinkFlow/App/AppDelegate.swift` 里的 `showSettingsWindow()` 只负责显示 `SettingsWindowPresenter`，没有对“调用源来自 Menu Bar 弹层”做特殊收口
    - 真正缺的是一个 App 层的协调动作：先关闭当前 Menu Bar 弹层，再在下一个主线程轮次打开设置窗口
  - 本轮修复：
    - 首轮方案尝试在 `AppDelegate` 里直接关闭 `NSApp.keyWindow`，但用户立即反馈这条路径既没有稳定收起菜单，还会触发系统提示音，因此已回退
    - 当前改为在 `LinkFlow/Views/MenuBar/MenuBarView.swift` 内使用 SwiftUI `dismiss()` 先收起当前 Menu Bar 弹层，再通过 `DispatchQueue.main.async` 调用既有 `onOpenSettings`
    - `LinkFlow/App/LinkFlowApp.swift` 已恢复为直接复用 `appDelegate.showSettingsWindow()`；`Cmd+,` 等普通入口继续保持原行为
    - 新增 `doc/bug-reports/2026-04-30-menubar-settings-popover-overlap/BUG_REPORT.md`
  - 当前验证结果：
    - 当前自动化验证重点回到 lint / build；这次修正依赖 SwiftUI `dismiss()` 的真实呈现上下文，因此最终以用户人工复测为准
    - 用户已人工复测确认：设置窗口弹出前菜单会先消失，且系统提示音问题已消失；`p4-015` 已切为 `passing`

- **p5-006 嵌入式 App Icon 圆角裁切与统一展示**：已完成并验证通过。
  - 用户在 2026-04-30 继续反馈：虽然上一轮已经把 `AppIcon.appiconset` 恢复成完整应用图标资源，但默认浏览器确认弹窗里看到的图标仍然像“方形画布里嵌一个小圆角图标”，说明问题不只在资源文件本身，还在嵌入式展示逻辑。
  - 当前定位结论：
    - `LinkFlow/App/AppDelegate.swift` 的 `presentDefaultBrowserGuideConfirmation()` 使用 `NSAlert`，此前没有显式设置 `alert.icon`，默认展示链路会直接暴露原始方形位图画布。
    - `LinkFlow/Views/Settings/AboutView.swift` 此前也是直接 `Image(appInfo.iconAssetName)`，没有抽象统一的嵌入式 App Icon 渲染规范。
    - 这次问题应与 `p5-005` 分开看待：`p5-005` 修的是 App Icon 资源本身，`p5-006` 修的是“代码内嵌展示时如何按苹果图标规范显示”。
  - 本轮修正：
    - 在 `LinkFlow/App/AboutAppInfoProvider.swift` 中新增 `EmbeddedAppIconRenderer`，统一从正式 App Icon 资源生成嵌入式展示图，对外层画布施加固定 inset 与圆角裁切。
    - `LinkFlow/App/AppDelegate.swift` 的默认浏览器确认弹窗现在显式设置 `alert.icon` 为 `EmbeddedAppIconRenderer` 输出。
    - `LinkFlow/Views/Onboarding/DefaultBrowserGuide.swift` 与 `LinkFlow/Views/Settings/AboutView.swift` 也改为复用同一渲染结果，统一嵌入式图标视觉。
    - 新增 `doc/bug-reports/2026-04-30-embedded-app-icon-square-canvas/BUG_REPORT.md`，明确记录这次回归的复现路径、根因与验证方案。
    - `LinkFlowTests/AboutAppInfoTests.swift` 新增像素级单测，验证圆角角区透明、外层 inset 透明，同时保留既有版本描述测试。
  - 验证结果：
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow LinkFlowTests` 结果为 84 个 Swift 文件 `0 violations`；命令末尾仍有 SwiftLint 缓存 plist 权限噪音，不属于代码问题。
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p5-006-build` 通过。
    - 非沙箱 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p5-006-test -only-testing:LinkFlowTests/AboutAppInfoTests` 结果 `** TEST SUCCEEDED **`；4 tests、0 failures。

- **p5-005 App Icon 圆角规范修正与菜单栏图标重校准**：已完成资源回退与分场景修正，并通过构建验证。
  - 用户在 2026-04-30 提供系统弹窗截图，指出当前 App Icon 失去了原图里的圆角白色底板，变成透明前景图叠在系统灰底上，视觉上像“一个方块里的图形”，不符合苹果应用图标的常见呈现。
  - 当前结论：上一轮 `p5-004` 的“透明底”处理适用于菜单栏模板图，但不适用于 App Icon 本身。App Icon 与 Menu Bar Icon 需要分别按各自规范处理，不能复用同一套透明前景位图。
  - 本轮修正：
    - 重新使用用户原始 PNG 直接生成 `LinkFlow/Assets.xcassets/AppIcon.appiconset` 全尺寸资源，恢复原图自带的完整圆角应用图标底板。
    - 保留 `LinkFlow/Assets.xcassets/MenuBarIcon.imageset` 作为菜单栏模板图，但重新从同一张原图提取单色前景，确保风格统一。
    - `LinkFlow/Views/MenuBar/MenuBarIconState.swift` 无需改回 SF Symbol，继续使用 `MenuBarIcon` 模板资源渲染。
  - 验证结果：
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow LinkFlowTests` 结果为 84 个 Swift 文件 `0 violations`。
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p5-005-build` 通过。
    - 构建产物继续包含 `Assets.car` 与 `AppIcon.icns`，说明新的 App Icon 资源已重新打包进应用。

- **p5-004 透明底图标与 Menu Bar 自定义图标接入**：已完成资源替换与菜单栏图标切换，并通过构建验证。
  - 用户在 2026-04-30 继续反馈：当前新图标的白色底板在真实桌面环境里观感突兀，希望改成透明背景；同时要求 Menu Bar 图标不再使用 SF Symbol，而是改为与 App 图标同风格的自定义图。
  - 已重新处理 `LinkFlow/Assets.xcassets/AppIcon.appiconset`：把源图中的白色背景区域转成透明 alpha，仅保留黑色主图形及抗锯齿边缘。
  - 已新增 `LinkFlow/Assets.xcassets/MenuBarIcon.imageset`，包含 `1x` / `2x` 模板图资源，并在 `Contents.json` 中声明模板渲染。
  - `LinkFlow/Views/MenuBar/MenuBarIconState.swift` 已从 `Image(systemName:)` 切换为优先加载 `NSImage(named: "MenuBarIcon")`；同时显式设置 `isTemplate = true`，保留 active / paused / attention 三态着色，以及 attention 红点提醒。
  - 验证结果：
    - `sips -g hasAlpha LinkFlow/Assets.xcassets/AppIcon.appiconset/app-icon-1024.png` 返回 `hasAlpha: yes`。
    - `sips -g hasAlpha LinkFlow/Assets.xcassets/MenuBarIcon.imageset/menu-bar-icon@2x.png` 返回 `hasAlpha: yes`。
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow LinkFlowTests` 通过，84 个 Swift 文件 `0 violations`。
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p5-004-build` 通过。
    - 构建日志确认 `LinkAssetCatalog LinkFlow/Assets.xcassets` 执行，产物中包含 `Assets.car` 与 `AppIcon.icns`。

- **p5-003 App Icon 资产接入**：已完成工程接线，并通过构建验证资源被打包进应用。
  - 用户在 2026-04-30 提供了 `1254x1254` 的方形 PNG：`/Users/joker/Downloads/ChatGPT Image 2026年4月30日 16_03_41.png`，要求将其作为 LinkFlow 的正式应用图标。
  - 当前项目此前没有 `LinkFlow/Assets.xcassets`，`LinkFlow.xcodeproj/project.pbxproj` 中 `ASSETCATALOG_COMPILER_APPICON_NAME` 也为空，说明应用虽然可构建，但没有真正的 App Icon 资产链路。
  - 已新增 `LinkFlow/Assets.xcassets/Contents.json` 与 `LinkFlow/Assets.xcassets/AppIcon.appiconset/Contents.json`，并按 macOS App Icon 规范生成整套位图尺寸。
  - 已更新 `LinkFlow.xcodeproj/project.pbxproj`：
    - 将 `Assets.xcassets` 纳入工程分组与 LinkFlow target 的 Resources build phase。
    - 将 Debug / Release 的 `ASSETCATALOG_COMPILER_APPICON_NAME` 统一设为 `AppIcon`。
  - 验证结果：
    - `bash init.sh` 在本轮修改前通过，确认基线构建干净。
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow LinkFlowTests` 通过，84 个 Swift 文件 `0 violations`；未把 `.build` 下的 Xcode 派生源码纳入 lint 范围。
    - `xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p5-003-build` 通过。
    - 构建产物中可见编译后的 `Assets.car`，说明自定义 App Icon 已被打进 `.app`。

- **p4-014 规则设置页拖拽排序交互未真正打通，导致优先级无法通过 UI 调整**：已完成修复，并通过用户人工复测确认。
  - 用户在 2026-04-28 新反馈：规则页虽然显示了拖拽手柄图标，但实际无法拖动排序，与产品要求不符。
  - 已新增 `doc/bug-reports/2026-04-28-rule-drag-reorder-unresponsive/BUG_REPORT.md`，报告中已记录需求证据、复现路径、代码定位和修复建议。
  - 已在 `feature_list.json` 中新增 `p4-014`，并设为当前唯一 `in_progress` 任务。
  - 当前定位结论：
    - 产品文档和架构文档都明确要求规则支持拖拽排序，并在拖拽后自动重算 `priority`。
    - `LinkFlow/Views/Settings/RuleListView.swift` 已具备 `.onMove` 和 `RuleListReorderer`，`LinkFlow/App/AppDelegate+RuleSettings.swift` 已具备排序持久化链路。
    - 真正缺失的是 macOS 端“用户拖拽动作如何可靠触发 `.onMove`”这一层 UI 交互桥梁；`RuleCardView.swift` 当前的手柄图标更像视觉提示，而非真实拖拽入口。
  - 当前修复策略：
    - 先按方案 A 做最小可验证修复，尽量保留现有 `List + .onMove` 链路。
    - 优先验证是否可以通过补齐编辑上下文、行结构或拖拽入口，让当前卡片列表在 macOS 上稳定触发 reorder。
    - 若该路径验证后仍不稳定，再升级为显式拖拽实现。
  - 2026-04-28 当前实现进展：
    - `LinkFlow/Views/Settings/SettingsWindow.swift` 新增 `isRuleReordering` 状态。
    - `LinkFlow/Views/Settings/SettingsWindow+Layout.swift` 新增“调整顺序 / 完成排序”按钮，并在切换页面或配置变化时自动退出排序模式。
    - `LinkFlow/Views/Settings/RuleListView.swift` 在排序模式下不再用整行 `Button` 包裹规则卡片，同时通过 `moveDisabled(!isReordering)` 明确只在排序模式下开放 `.onMove`。
    - `LinkFlow/Views/Settings/RuleCardView.swift` 新增 `areControlsEnabled`，排序模式下关闭 Toggle，减少与拖拽手势竞争。
    - `LinkFlowTests/SettingsNavigationStateTests.swift` 新增 `testRuleReorderingSupportRequiresRuleSelectionAndMultipleRules`，覆盖排序模式启用边界。
  - 2026-04-28 当前验证结果：
    - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-014-build-g` 成功，输出 `** BUILD SUCCEEDED **`。
    - `swiftlint lint --strict` 对本次相关文件检查为 `0 violations`；命令末尾仍有本机 SwiftLint plist 缓存目录权限噪音，因此进程返回非零，不属于代码问题。
    - 沙箱内 `xcodebuild test` 仍因 `com.apple.testmanagerd.control` 的 Sandbox restriction 失败。
    - 按仓库规约发起的非沙箱 `xcodebuild test` 提权请求本轮被平台额度限制拒绝，不是代码失败；这条自动化证据仍未补跑。
    - 用户随后人工复测确认“调整顺序”模式下规则可正常拖拽、顺序会更新，问题已修复，并要求直接提交。

- **p4-013 配置窗口响应式布局仍不完整，导致小屏幕无法缩小**：已完成并通过用户人工复测。
  - 用户在 2026-04-28 新增反馈：上一轮“规则页内容完整展示”的修复虽然消除了挤压错位，但本质上是通过抬高三栏宽度和窗口最小宽度换来的，因此在小屏幕或笔记本上会超出可视范围，窗口无法正常缩小。
  - 已新增 `doc/bug-reports/2026-04-28-settings-responsive-collapse-and-adaptive-width/BUG_REPORT.md`，并在 `feature_list.json` 中创建 `p4-013`；现已由用户人工确认通过并切到 `passing`。
  - `LinkFlow/Views/Settings/SettingsWindow.swift` 新增 `isSidebarCollapsed` 状态；`SettingsWindow+Layout.swift` 现在会在规则页渲染左栏折叠按钮，并在折叠后把规则页从三栏切为双栏、把设置页从双栏切为单栏详情布局。
  - 新增 `LinkFlow/Views/Settings/SettingsWindow+ResponsiveDetail.swift`，把右侧详情区拆成独立的响应式 detail helper；`GeneralSettingsView.swift`、`RuleEditorView.swift`、`RuleGroupEditorView.swift` 现在都支持 `usesCompactLayout`，会在窄宽度下收紧 card padding、字段间距和操作区排布。
  - `LinkFlow/Views/Settings/SettingsWindowLayoutMetrics.swift` 已从“按最长内容抬高固定宽度”改为“按可用宽度切换 `wide / regular / compact` 档位”的响应式策略；左栏折叠时 sidebar 宽度可降为 0，并同步降低规则页窗口的最小可缩宽度。
  - `LinkFlow/App/SettingsWindowPresenter.swift` 现在会基于新的响应式最小宽度计算 `contentSize` / `minSize`，并结合主屏幕 `visibleFrame.width` 做 clamp，避免展开三栏宽度继续把小屏幕窗口锁死。
  - `LinkFlowTests/SettingsNavigationStateTests.swift` 新增 `testResponsiveRuleLayoutMetricsAllowCollapsedSidebarAndSmallerWindowWidth`；`LinkFlowTests/SettingsWindowPresenterTests.swift` 也已更新为验证 Presenter 不会主动再触发扩容，同时保持新的响应式最小宽度策略。
  - 后续根据用户视觉反馈继续收口：折叠按钮已从正文顶栏移到标题栏 toolbar，避免把页面整体向下挤；“通用设置 / 关于”页不再限制 detail 列最大宽度，并把 `GeneralSettingsView`、`DefaultBrowserGuide`、`AboutView` 的卡片容器统一改为横向占满，修复右侧不铺满与卡片未对齐的问题。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-013-build-4` 成功，输出 `** BUILD SUCCEEDED **`。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-013-build-6` 成功，输出 `** BUILD SUCCEEDED **`。
  - 非沙箱运行 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-013-test-2 -only-testing:LinkFlowTests/SettingsNavigationStateTests -only-testing:LinkFlowTests/SettingsWindowPresenterTests`，结果 `** TEST SUCCEEDED **`；13 tests、0 failures。
  - `/bin/zsh -lc 'DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict ...'` 对本次 10 个相关文件检查为 `0 violations`；命令末尾仍有本机 SwiftLint plist 缓存目录权限噪音，不属于代码问题。
  - 2026-04-28 用户最终人工复测确认：响应式问题已修复，规则页折叠能力正常，小屏幕可继续缩小，“通用设置 / 关于”两栏页右侧已能自适应撑满，卡片对齐正常。

- **p4-012 规则设置页三栏宽度失衡导致中间规则列被压缩**：代码修复已完成，并已通过用户人工复测。
  - 已新增 `doc/bug-reports/2026-04-27-rules-three-column-width-compression/BUG_REPORT.md`，记录用户截图、复现路径、根因和修复方案。
  - `LinkFlow/Views/Settings/SettingsWindow.swift` 现已把规则页列宽从固定值改为内容感知策略：sidebar 按分组名称长度估算，规则摘要列按规则标题 / 匹配串 / 目标文本长度估算，右侧编辑列按浏览器、Profile、分组等候选文本估算。
  - 同一改动还把规则页窗口 `minWidth` / `idealWidth` 与三列宽度联动，避免再出现“窗口最小宽度小于三列最小宽度总和”导致系统强压中间列的情况。
  - `LinkFlowTests/SettingsNavigationStateTests.swift` 已新增 `testRuleLayoutMetricsExpandForLongerRuleContentAndKeepWindowWiderThanColumns`，验证长内容会得到更宽的列宽，且规则页窗口最小宽度不再小于三列下限总和。
  - 用户后续再次手测补充说明：即使列宽策略已变，`全部规则` 页面仍然挤压错位。继续排查后确认更深层根因在 `LinkFlow/App/SettingsWindowPresenter.swift`：窗口 controller 仍硬编码 `setContentSize(980x640)` 与 `minSize(860x560)`，把设置窗口锁在旧窄尺寸。
  - `LinkFlow/App/SettingsWindowPresenter.swift` 现已改为在创建窗口和每次 `show()` 前，根据当前规则页布局动态计算并应用 `contentSize` / `minSize`；如果现有窗口宽度不够，会主动扩宽，而不会继续让旧窗口尺寸压窄 `全部规则` 页面。
  - `LinkFlowTests/SettingsWindowPresenterTests.swift` 已新增 `testPresenterExpandsWindowToRequiredMinimumSizeOnShow` 与 `testPresenterDoesNotShrinkExistingLargeWindowOnShow`，覆盖“窗口会扩到安全宽度”和“不会把已放大的窗口缩回去”两条行为。
  - 用户随后再次反馈“效果和刚才一样”。继续排查后确认剩余问题不只在窗口层：规则页 split view 仍默认把过多宽度给右侧编辑列，中间 summary 列保底不够；同时 `RuleCardView` 的状态胶囊在窄列下会被默认 `Label` 排版挤成竖向折行。
  - `LinkFlow/Views/Settings/SettingsWindowLayoutMetrics.swift` 与 `SettingsWindow+Layout.swift` 现已进一步提高规则 summary 列 `min/ideal` 宽度，降低 detail 列默认贪婪度，并在 content / detail pane 自身施加一致的 `minWidth` / `idealWidth` 约束，避免 split view 继续压缩中间规则列。
  - `LinkFlow/Views/Settings/RuleCardView.swift` 现已把状态胶囊改成不可折行的自定义 `HStack` 文本布局，同时允许标题与元数据在必要时垂直展开，直接修复截图里“前缀 / 已启用被竖着挤开”的错位表现。
  - `LinkFlowTests/SettingsNavigationStateTests.swift` 在现有规则页布局测试上补充了 summary 列安全宽度断言。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow/Views/Settings/RuleCardView.swift LinkFlow/Views/Settings/SettingsWindow+Layout.swift LinkFlow/Views/Settings/SettingsWindowLayoutMetrics.swift LinkFlowTests/SettingsNavigationStateTests.swift` 对本次改动文件检查为 `0 violations`；命令末尾仍会受到本机 SwiftLint plist 缓存权限噪音影响，不属于代码问题。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/RunDerivedData` 成功，输出 `** BUILD SUCCEEDED **`。
  - 2026-04-27 用户最终人工复测确认：“全部规则”页内容显示问题已修复，不再出现规则卡片挤压、内容显示不全或错位。

- **p4-012 通用设置页继续承接“保存回弹 / 登录项无响应”回归**：代码修复已完成，并随本轮一起通过人工复测收口。
  - 已新增 `doc/bug-reports/2026-04-27-general-settings-fallback-save-reverts/BUG_REPORT.md`，记录“兜底分发”保存后浏览器/Profile 回弹到旧值且缺少成功提示的问题。
  - 已新增 `doc/bug-reports/2026-04-27-launch-at-login-toggle-inert/BUG_REPORT.md`，记录“登录项”开关点击后无法激活的问题。
  - `LinkFlow/Views/Settings/GeneralSettingsDraft.swift` 新增 `synchronizedDraft(...)`，`SettingsWindow+GeneralSettings.swift` 现在会优先保留当前有效草稿，只在草稿与持久化配置一致时才整体回写，避免浏览器库存刷新把刚编辑或刚保存的兜底选择覆盖回旧值。
  - `LinkFlow/Views/Settings/GeneralSettingsView.swift` 与 `SettingsWindow.swift` 已补上保存成功反馈；点击“保存设置”成功后会显示“设置已保存。”。
  - `LinkFlow/Core/LaunchAtLoginManager.swift` 现在会在状态为 `.notFound` 时也尝试执行注册，不再把“开启开机自启”静默当成 no-op。
  - `LinkFlowTests/GeneralSettingsDraftTests.swift` 新增 `testSynchronizedDraftPreservesUnsavedFallbackSelectionDuringInventoryRefresh`；`LinkFlowTests/LaunchAtLoginManagerTests.swift` 新增 `testSetEnabledRegistersServiceWhenStatusIsNotFound`。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow/Views/Settings/GeneralSettingsDraft.swift LinkFlow/Views/Settings/GeneralSettingsView.swift LinkFlow/Views/Settings/SettingsWindow.swift LinkFlow/Views/Settings/SettingsWindow+GeneralSettings.swift LinkFlow/Core/LaunchAtLoginManager.swift LinkFlowTests/GeneralSettingsDraftTests.swift LinkFlowTests/LaunchAtLoginManagerTests.swift` 对本次改动文件检查为 `0 violations`；命令末尾仍会受到本机 SwiftLint plist 缓存权限噪音影响，不属于代码问题。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-bugfix-settings-login` 成功，输出 `** BUILD SUCCEEDED **`。
  - 首次在沙箱内执行 `xcodebuild test` 时仍因 `testmanagerd.control` 被 sandbox 限制而失败；按仓库规约改为非沙箱重跑 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-bugfix-settings-login-test-escalated -only-testing:LinkFlowTests/GeneralSettingsDraftTests -only-testing:LinkFlowTests/LaunchAtLoginManagerTests`，结果 `** TEST SUCCEEDED **`；14 tests、0 failures。

- **p4-012 通用设置页双栏回归仍残留幽灵 content 列并影响点击**：代码修复已完成，并随本轮一起通过人工复测收口。
  - 已新增 `doc/bug-reports/2026-04-27-general-settings-ghost-content-column/BUG_REPORT.md`，记录这次用户截图对应的新证据：此前 `columnVisibility = .doubleColumn` 并没有真正移除三栏 `NavigationSplitView` 的中间 content 列。
  - `LinkFlow/Views/Settings/SettingsWindow.swift` 已从“单一三栏 split view + visibility 切换”改为两套真实布局：规则页保留三栏；`.general` 与 `.about` 直接走 sidebar + detail 双栏，避免幽灵 content 列继续占宽或挡住命中区域。
  - `LinkFlow/Views/Settings/SidebarView.swift` 已恢复为显式 `Button` 交互，点击 sidebar 行时直接写回 `selection`；不再依赖当前代码里已经回漂的 `NavigationLink(value:)` 隐式导航链路。
  - `LinkFlowTests/SettingsNavigationStateTests.swift` 已把布局断言更新为 `testSettingsSelectionsUseTwoColumnLayoutWhileRuleSelectionsKeepThreeColumns`，验证设置页走双栏、规则页保留三栏；现有 `testSidebarItemsUpdateSelectionForSettingsAndGroups` 继续覆盖 sidebar selection 写回规则。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow/Views/Settings/SettingsWindow.swift LinkFlow/Views/Settings/SidebarView.swift LinkFlowTests/SettingsNavigationStateTests.swift` 对本次改动文件检查为 `0 violations`；命令末尾仍会受到本机 SwiftLint plist 缓存权限噪音影响，不属于代码问题。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-012-build` 成功，输出 `** BUILD SUCCEEDED **`。
  - 按仓库规约使用非沙箱 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-012-test -only-testing:LinkFlowTests/SettingsNavigationStateTests`，结果 `** TEST SUCCEEDED **`；5 tests、0 failures。
  - 2026-04-27 用户已手动复测通过，`feature_list.json` 中的 `p4-012` 已正式更新为 `passing`。

- **p4-011 通用设置页三栏布局导致内容裁切与滚动异常**：已完成并验证通过。
  - 已新增 `doc/bug-reports/2026-04-27-general-settings-three-column-clipping/BUG_REPORT.md`，记录用户截图、复现路径、根因和修复方案。
  - `LinkFlow/Views/Settings/SettingsWindow.swift` 已补齐列可见性策略：`.general` 与 `.about` 现在会把 `NavigationSplitView` 切到 `.doubleColumn`，只保留 sidebar + 详情；`.allRules` 与 `.group(...)` 继续保持三栏规则编辑布局。
  - 本轮没有改动 `GeneralSettingsView` 或 `AboutView` 的内容结构，修复面严格收敛在 `SettingsWindow` 的布局策略，避免继续让中间 summary/content 列占位，挤压右侧详情区并制造“不可点击 / 不可滚动 / 显示不全”的假象。
  - `LinkFlowTests/SettingsNavigationStateTests.swift` 已新增 `testSettingsSelectionsPreferDoubleColumnWhileRuleSelectionsKeepThreeColumns`，把“设置页双栏、规则页三栏”的切换规则落成自动化断言。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow/Views/Settings/SettingsWindow.swift LinkFlowTests/SettingsNavigationStateTests.swift` 对本次改动文件检查为 0 violations；命令末尾仍会受到本机 SwiftLint plist 缓存权限噪音影响，不属于代码问题。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-011-build` 成功，输出 `** BUILD SUCCEEDED **`。
  - 按仓库规约使用非沙箱 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-011-test-rerun -only-testing:LinkFlowTests/SettingsNavigationStateTests`，结果 `** TEST SUCCEEDED **`；5 tests、0 failures。

- **p4-010 Menu Bar 应用运行时误显示 Dock 图标**：已完成并验证通过。
  - `LinkFlow/Info.plist` 已补充 `LSUIElement = YES`，把 LinkFlow 明确切为菜单栏 agent app，修复“运行时仍显示 Dock 图标”的根因。
  - `LinkFlowTests/SettingsWindowPresenterTests.swift` 已补充 presenter 激活断言：`show()` 在复用同一窗口控制器时仍会执行 `appActivator`，确保 Dockless 运行态下打开设置窗口会主动前置应用与窗口。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 通过，检查 81 个 Swift 文件，0 violations。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-010-build` 成功，输出 `** BUILD SUCCEEDED **`。
  - `plutil -p .build/DerivedData-p4-010-build/Build/Products/Debug/LinkFlow.app/Contents/Info.plist` 已确认构建产物包含 `LSUIElement => 1`。
  - 按仓库规约使用非沙箱运行 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-010-test`，结果 `** TEST SUCCEEDED **`；121 tests、0 failures，其中 `SettingsWindowPresenterTests` 4/4 通过。

- **p4-009 设置页左侧导航项点击无效**：已完成并验证通过。
  - `LinkFlow/Views/Settings/SidebarView.swift` 已移除 `List(selection:) + Label.tag(...)` 的隐式选中模型，改为显式 sidebar 导航项 `SettingsSidebarItem` + `Button { selection = ... }` 交互链路。
  - `SidebarView` 现在通过 `ruleItems` 和 `settingsItems` 显式描述“全部规则 / 自定义分组 / 通用设置 / 关于”的导航目标，点击后会直接写回 `SettingsSidebarSelection`，不再依赖 SwiftUI 在 `List(selection:)` 上的隐式行为。
  - `LinkFlowTests/SettingsNavigationStateTests.swift` 新增 `testSidebarItemsUpdateSelectionForSettingsAndGroups`，自动化验证 sidebar 导航项激活后，selection 会更新为 `.general`、`.about` 和 `.group(...)`。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-009-build` 成功，输出 `** BUILD SUCCEEDED **`。
  - 非沙箱运行 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-009-test-rerun -only-testing:LinkFlowTests/SettingsNavigationStateTests` 通过，`** TEST SUCCEEDED **`；4 tests、0 failures。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict LinkFlow/Views/Settings/SidebarView.swift LinkFlowTests/SettingsNavigationStateTests.swift` 的规则检查结果为 0 violations；命令末尾仍会因为本机 SwiftLint plist 缓存目录权限问题返回非零，这属于环境噪音，不是代码问题。

- **新增人工回归问题归档：LinkFlow 运行时误显示 Dock 图标**。
  - 已按仓库当前 bug report 结构新增 `doc/bug-reports/2026-04-27-dock-icon-visible-for-menubar-app/BUG_REPORT.md`。
  - 代码定位确认：`LinkFlow/App/LinkFlowApp.swift` 当前确实以 `MenuBarExtra` 作为入口，但 `LinkFlow/Info.plist` 和现有构建产物 `Contents/Info.plist` 都缺少 `LSUIElement`。
  - 运行态复现确认：2026-04-27 本地启动 `.build/DerivedData-p4-008-build/Build/Products/Debug/LinkFlow.app` 后，`pgrep -fl '/LinkFlow.app/Contents/MacOS/LinkFlow'` 命中运行中进程；Computer Use 快照显示 LinkFlow 以标准前台应用形态运行，存在标准窗口 `全部规则`，且拥有完整 app menu（`LinkFlow / Edit / View / Window / Help`），与“仅在 Menu Bar 中显示”的产品预期不一致。
  - 已在 `feature_list.json` 新增 `p4-010 Menu Bar 应用运行时误显示 Dock 图标`，作为新的 Phase 4 人工回归修复任务；现已完成修复并切到 `passing`。
  - 基线补充：本轮按流程执行 `bash init.sh` 时未干净通过，失败点是 `accessing build database ... build.db: disk I/O error`。该问题更像当前本地构建环境异常，不是 Dock 图标问题的根因，因为现有构建产物的 plist 和运行态已经足够完成复现与定位。

- **p4-008 Arc 分发复用当前 Space 新标签页**：已完成并验证通过。
  - `LinkFlow/Core/URLDispatcher.swift` 已将 Arc (`company.thebrowser.Browser`) 从普通 `NSWorkspace.open` 链路切换为专用 Space 复用分发：优先执行 AppleScript 向当前 Arc Space 注入并选中新标签页，只有脚本失败时才记录日志并回退到 `NSWorkspace.open`。
  - 新增 `LinkFlow/Core/ArcSpaceOpener.swift`，封装 Arc 自动化链路：Arc 已运行时直接命中 `active space -> make new tab -> select -> focus`；Arc 未运行时先拉起应用、轮询等待窗口恢复，再向恢复后的窗口注入标签页。
  - 新增 `LinkFlow/Core/BrowserLaunchServices.swift`，把 `NSWorkspace` 打开、浏览器拉起、文件存在性检查等依赖抽成可注入协议，避免把 Arc 专用逻辑耦进通用分发路径。
  - 新增 `LinkFlowTests/URLDispatcherArcAutomationTests.swift`，覆盖 Arc 已运行时走 AppleScript、Arc 未运行时先拉起并等待恢复窗口、以及 AppleScript 失败时安全回退到 workspace open；同时更新 `LinkFlowTests/URLDispatcherCoexistenceTests.swift`，确认 Chrome/Safari/Arc 共存时 Arc 的 handoff 已改为 `appleScript`。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 通过，检查 80 个 Swift 文件，0 violations。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-008-build` 成功，输出 `** BUILD SUCCEEDED **`。
  - 首次在沙箱内执行 `xcodebuild test` 时因 `testmanagerd.control` 受限失败；按仓库规约改为非沙箱重跑 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-008-test-escalated`，最终通过，120 tests、0 failures；其中 `URLDispatcherArcAutomationTests` 4/4、`URLDispatcherCoexistenceTests` 1/1、`URLDispatcherTests` 6/6 全部通过。
  - 同日人工复测进一步发现：原始脚本虽然通过了字符串级单测，但 Arc 的 `active space` 返回值不能继续作为 specifier 用于 `select` / `focus` / `make at`，真实 AppleScript 会报 `-1700`。现已把脚本收敛为 `tell front window -> make new tab with properties {URL:...} -> select last tab`，并在非沙箱 `osascript` 实测中确认可正常执行。
  - 修复后再次使用独立输出目录运行 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-arc-fix -only-testing:LinkFlowTests/URLDispatcherArcAutomationTests -only-testing:LinkFlowTests/URLDispatcherCoexistenceTests`，结果 `** TEST SUCCEEDED **`；5 tests、0 failures。
  - 真实手动点击日志进一步确认，当前主要 blocker 不是脚本语义，而是系统 Automation 权限：`URLDispatcher` 在运行态记录了 `Not authorized to send Apple events to Arc` (`-1743`)，因此每次都回退到了 `NSWorkspace.open`。
  - 针对该权限 blocker，现已在 `LinkFlow/Info.plist` 中补上 `NSAppleEventsUsageDescription`，并在 `LinkFlow/LinkFlow.entitlements` 中加入 `com.apple.security.automation.apple-events = true`；随后使用 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-arc-manual-ready` 成功构建新的待手动验证版本。
  - 已执行 `tccutil reset AppleEvents com.linkflow.app` 重置旧的拒绝记录，关闭旧的 LinkFlow 进程并启动 `.build/DerivedData-arc-manual-ready/Build/Products/Debug/LinkFlow.app`；当前运行中的 PID 为 `21451`，后续手动点击 Arc 规则链接时应触发系统“允许 LinkFlow 控制 Arc”弹窗。
- **回归修复规划已更新**：已把任务列表从“先打包”切换为“先承接人工回归问题，再进入发布打包”。
  - `feature_list.json` 中 `phase_4` 现已扩展为“性能优化、测试与人工回归修复”，编号范围调整为 `p4-001 ~ p4-099`。
  - 新增 `phase_5`“发布打包与交付验证”，用于承接原先最后两步分发收尾工作：`p5-001` 本地 Release Archive、`p5-002` DMG 本地打包。
  - 当前首个回归问题已落到 `p4-008 Arc 分发复用当前 Space 新标签页`，后续人工回归中发现的问题可继续填入 `p4-009` 及以后模板任务。
- **Arc 分发方案文档已更新**：规约和设计口径已从“Arc 直接通过 NSWorkspace 转发”改为“Arc 专用 Space 复用链路”。
  - `AGENTS.md` 已新增强制约束：Arc 属于特例链路，运行中优先向当前 Arc 窗口的当前 Space 注入新标签页；未运行时先拉起 Arc，等待恢复现有窗口后再注入标签页；仅在脚本链路失败时允许回退到 `NSWorkspace`。
  - `doc/PRODUCT.md` 已更新产品目标行为、验收口径和 Phase 2 描述：Arc 不解析 Profile，但需要优先复用当前 Space 新开标签页，并记录首次自动化授权为预期行为。
  - `doc/ARCHITECTURE.md` 已更新系统 API 选型、分发策略、时序图和 URLDispatcher 测试用例：Arc 现在是 `NSAppleScript` 优先、`NSWorkspace` 回退。
- **p1-001 ~ p1-012**：前序功能保持 `passing`。
- **p2-001 ~ p2-005**：保持 `passing`。
- **p3-101 ~ p3-103**：保持 `passing`。
- **p3-201 ~ p3-207**：保持 `passing`。
- **p3-208 通用设置页（GeneralSettingsView）**：保持 `passing`。
- **p3-209 关于页（AboutView）**：保持 `passing`。
- **p4-001 UI 懒加载**：已完成并验证通过。
  - 新增 `LinkFlow/App/SettingsWindowPresenter.swift`，将配置窗口从 `LinkFlowApp` 里的常驻 `Settings { ... }` scene 改为按需创建的 AppKit presenter。只有用户点击菜单栏“打开配置…”或 `Cmd+,` 时，才会创建 `NSWindowController` / `NSHostingController`。
  - 新增 `LinkFlow/App/SettingsWindowRootView.swift`，把原先内联在 `LinkFlowApp.swift` 的设置窗口装配逻辑拆出去，保持窗口内容构造只发生在 presenter 创建时。
  - `SettingsWindowPresenter.windowWillClose(_:)` 在关闭时清空 delegate 与 contentViewController，并释放对 window controller 的强引用，以便窗口资源真正回收。
  - 新增 `LinkFlowTests/SettingsWindowPresenterTests.swift`，覆盖“未打开不创建”“打开期间复用”“关闭后释放”“再次打开重新创建”。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 通过，检查 71 个 Swift 文件，0 violations。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData` 成功。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData` 通过，103 tests、0 failures；`SettingsWindowPresenterTests` 4/4 通过，并在日志里记录了“Instantiated settings window on demand”“Released settings window resources after close”。
  - `/usr/bin/open -n .build/DerivedData/Build/Products/Debug/LinkFlow.app` 启动成功；`pgrep -fl '/LinkFlow.app/Contents/MacOS/LinkFlow'` 确认进程存在。
  - 独立验证保持在主代码之外：通过外部 AppleScript harness 驱动现有 Debug 版 `LinkFlow.app` 执行“打开设置 -> 关闭 -> 再打开 -> 关闭”，并使用 `/Applications/Xcode.app/Contents/Developer/usr/bin/xctrace record --template 'Leaks' --output /tmp/linkflow-settings-harness-noquit.trace --time-limit 18s --launch -- .build/DerivedData/Build/Products/Debug/LinkFlow.app/Contents/MacOS/LinkFlow` 成功录制完整 Leaks trace。
  - `'/Applications/Xcode.app/Contents/Developer/usr/bin/xctrace' export --input /tmp/linkflow-settings-harness-noquit.trace --toc` 成功；随后在 Instruments GUI 中打开该 trace，`Leaks` 轨道仅出现绿色 `Leak Checks` 标记，未出现红色泄漏事件，确认设置窗口生命周期路径无泄漏。
  - 新的外部 harness 验证过程中未生成新的 `LinkFlow` 崩溃报告；更早的 `LinkFlow-2026-04-24-165945.ips` 属于旧的 Instruments 注入 `MenuBarExtra` 场景，不作为本次验证结果。
- **p4-002 内存占用优化**：已完成并验证通过。
  - `LinkFlow/Core/BrowserScanner.swift` 新增 `IconLoadingMode`，把浏览器扫描的图标提取拆成 eager / deferred 两种模式；应用常驻路径继续保留浏览器 ID、名称、路径、Profile，但默认不再把浏览器图标 PNG 常驻内存。
  - `LinkFlow/App/AppDelegate.swift` 的 `reloadRoutingPipeline(configuration:)` 改为使用 `browserScanner.scanInstalledBrowsers(iconLoadingMode: .deferred)`，将优化范围限制在 idle 路径，不改动规则匹配、Fallback、分发执行等功能。
  - `LinkFlowTests/BrowserScannerTests.swift` 新增 `testScanInstalledBrowsersCanDeferIconLoadingForIdleMemoryBudget`，覆盖 deferred 模式下的浏览器列表与 icon 为空行为；既有 eager 模式测试保留。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 通过，检查 71 个 Swift 文件，0 violations。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData` 通过，104 tests、0 failures。
  - 使用 `/Applications/Xcode.app/Contents/Developer/usr/bin/xctrace record --template Allocations --output /tmp/linkflow-idle-allocations.trace --time-limit 12s --launch -- .build/DerivedData/Build/Products/Debug/LinkFlow.app/Contents/MacOS/LinkFlow` 成功录制 12 秒独立 Allocations trace；随后 `xctrace export --input /tmp/linkflow-idle-allocations.trace --toc` 确认模板为 `Allocations`、目标进程为 `LinkFlow`、录制时长 12.469709 秒。
  - 在 Instruments GUI 中打开 `/tmp/linkflow-idle-allocations.trace` 的 `Run 1`，在 Idle 区间（时间游标约 `00:11.193`）读取 `Allocations -> Statistics`：`All Heap Allocations` 的 `Persistent Bytes` 为 `4.05 MiB`，低于 PRD 要求的 `30MB`。同一视图里 `All Heap & Anonymous VM` 为 `70.30 MiB`，其中主要来自 `VM: Dispatch continuations 64.00 MiB` 的匿名 VM 预留，不是 LinkFlow 持久堆对象膨胀。
- **p4-003 冷启动优化**：已完成并验证通过。
  - 新增 `LinkFlow/App/ColdStartPerformanceTracker.swift`，用 `OSSignposter` 为 `Cold Start To First Dispatch` 建立启动区间打点，并在首次分发完成时记录 `durationMs` 日志。
  - `LinkFlow/App/AppDelegate.swift` 与 `LinkFlow/App/AppDelegate+RoutingPipeline.swift` 将默认浏览器检测、开机自启检测、全量浏览器扫描、fallback 解析移出 launch 主路径；launch 同步阶段现在只保留 Apple Event 注册与最小 RouterEngine 配置装配。
  - 新增 `LinkFlow/Core/InstalledBrowserResolver.swift`，并让 `LinkFlow/Core/URLDispatcher.swift` 在缓存浏览器列表尚未填充时按 bundle id 直查目标浏览器，避免首次分发依赖冷启动期间先完成整机浏览器扫描。
  - 新增 `LinkFlowTests/ColdStartPerformanceTrackerTests.swift`，并在 `LinkFlowTests/URLDispatcherTests.swift` 补了 `testDispatchCanResolveTargetBrowserWithoutPreloadedInventory`；`swiftlint lint --strict` 通过，`xcodebuild build` 成功，`xcodebuild test` 通过，107 tests、0 failures。
  - 已确认系统 `https` 默认处理器为 `com.linkflow.app`，并通过真实手动点击链路验证运行态分发正常：`~/Library/Application Support/LinkFlow/rules.json` 新增 `https://www.youtube.com/watch?v=imImLh6w3PQ` 最近记录，日志记录 `Queued URL Apple Event`、`Parsed URL Apple Event` 与 `Dispatched URL Apple Event`，目标浏览器为 Safari。
  - 在排障分支 `codex/p4-003-cold-start-debug` 中，把 URL Apple Event 注册前移到了 `applicationWillFinishLaunching`，并新增 `LinkFlowTests/AppDelegateLaunchLifecycleTests.swift` 钉住“冷启动阶段只注册一次且早于 didFinishLaunching”的行为；本轮 `swiftlint lint --strict` 通过，`xcodebuild test` 通过，109 tests、0 failures。
  - 修复后再次做真实默认浏览器冷启动 live log 观测：`23:07:05.056` 记录 `Registered URL Apple Event handler: phase=willFinishLaunching`，`23:07:05.195` 就出现首个 `Queued URL Apple Event`，`23:07:05.392` 记录 `Cold start first dispatch completed ... durationMs=336.87`。这说明“首次点击只启动 App、不送首个 URL”的问题已经修复。
  - 继续拆分 phase timing 后，真实样本记录为 `urlQueued=67.50ms`、`dispatchStarted=68.50ms`、`deferredLaunchCompleted=92.94ms`、`dispatcherReturned=241.39ms`、`Cold start first dispatch completed=241.44ms`。本任务口径现已明确为“只验证 LinkFlow 从被系统拉起到开始执行 URL 转发是否 ≤100ms”；因此 `67.50ms / 68.50ms` 满足验收，后续第三方浏览器被系统唤起的耗时暂不纳入 `p4-003`。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 再次通过，`DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-003-handoff` 再次通过，110 tests、0 failures。
- **p4-004 多浏览器共存测试**：已完成并验证通过。
  - 新增 `LinkFlowTests/BrowserScannerTests.swift` 中的 `testScanInstalledBrowsersReturnsChromeSafariAndArcWhenTheyCoexist`，覆盖 Chrome + Safari + Arc 共存时的浏览器扫描交集结果；验证 Chrome 保留 Profile，Safari/Arc 不挂载 Profile。
  - 新增 `LinkFlowTests/URLDispatcherCoexistenceTests.swift`，覆盖 `testDispatchUsesExpectedHandoffForChromeSafariAndArcCoexistence`；验证三者共存时 Chrome Profile 分发走 process，Safari/Arc 分发走 workspace，且不会串路。
  - 真实机使用 Launch Services 扫描 `https/html` 交集浏览器，输出为 `com.apple.Safari`、`company.thebrowser.Browser`、`com.microsoft.edgemac`、`com.google.Chrome`；说明本机实际还安装了 Edge，Firefox 仍未出现在交集列表中。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 通过，检查 77 个 Swift 文件，0 violations。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-004-build` 成功，最终输出 `** BUILD SUCCEEDED **`。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-004-final` 通过，112 tests、0 failures；`URLDispatcherCoexistenceTests` 1/1 通过。
- **p4-005 特殊 URL 测试**：已完成并验证通过。
  - `LinkFlowTests/URLParsingTests.swift` 新增特殊 URL 用例，覆盖“原始中文 + 空格 + 混合编码查询参数”以及超长路径 URL；验证解析结果稳定，path 正确为 `/路径 with space/子页面`，长路径不截断。
  - 新增 `LinkFlowTests/URLDispatcherSpecialURLTests.swift`，覆盖特殊 URL 通过 Safari workspace 分发时会转成正确的 percent-encoded URL，以及超长 URL 通过 Chromium profile CLI 分发时参数保持完整。
  - 为满足 SwiftLint 的类型长度约束，`LinkFlowTests/URLDispatcherTests.swift` 中的特殊 URL 用例已拆分到独立文件，产品代码未做额外行为改动。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 通过，检查 78 个 Swift 文件，0 violations。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-005-build` 成功，输出 `** BUILD SUCCEEDED **`。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-005-rerun` 通过，116 tests、0 failures；其中 `URLParsingTests` 8/8、`URLDispatcherSpecialURLTests` 2/2、`URLDispatcherTests` 7/7 全部通过。
  - 真实默认浏览器链路也已手动补证：在 LinkFlow 未运行状态下点击 `https://example.com/%E8%B7%AF%E5%BE%84%20with%20space/%E5%AD%90%E9%A1%B5%E9%9D%A2?q=%E4%B8%AD%E6%96%87%20%E7%A9%BA%E6%A0%BC&tag=%E5%B7%B2%E7%BC%96%E7%A0%81%2520%E5%80%BC`，`/usr/bin/log show --last 5m --info` 确认 `Queued URL Apple Event`、`Parsed URL Apple Event: path=/路径 with space/子页面`、`Fallback URL handling: openedBrowserId=com.apple.Safari`；`~/Library/Application Support/LinkFlow/rules.json` 的 `recentURLs` 同时新增该 URL 记录。
- **p4-006 快速点击压力测试**：已完成并验证通过。
  - 补强 `LinkFlowTests/SerialURLProcessorTests.swift`，新增 `testRapidURLTasksDoNotOverlapOrDropWorkUnderLoad`，连续入队 100 个任务并在每个任务内引入 1ms 人工延迟。
  - 新测试同时断言 100 个任务在 5 秒内全部完成、`processedValues.count == 100`、结果顺序与入队顺序完全一致，且 `maximumConcurrentTaskCount == 1`；把“串行队列存在”提升为“高频输入下无丢失、无乱序、无并发重入”的直接证据。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 通过，检查 78 个 Swift 文件，0 violations。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild build -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-006-build` 成功，输出 `** BUILD SUCCEEDED **`。
  - 首次在沙箱内执行 `xcodebuild test` 时被 `testmanagerd` 通信限制拦截；按仓库规约改为非沙箱重跑 `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test -project LinkFlow.xcodeproj -scheme LinkFlow -destination 'platform=macOS' -derivedDataPath .build/DerivedData-p4-006-test`，最终通过，117 tests、0 failures；其中 `SerialURLProcessorTests` 2/2 通过。
- **p4-007 双架构测试**：已完成并验证通过。
  - `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer swiftlint lint --strict` 通过，检查 78 个 Swift 文件，0 violations。
  - 以 `ARCHS=arm64 ONLY_ACTIVE_ARCH=NO` 单独构建 `.build/DerivedData-p4-007-arm64`，`xcodebuild build -destination 'platform=macOS,arch=arm64'` 成功，`/usr/bin/file` 与 `/usr/bin/lipo -info` 均确认 `LinkFlow.app/Contents/MacOS/LinkFlow` 是单架构 `arm64`。
  - `open -n` 启动 arm64-only app 后，`pgrep -fl '/DerivedData-p4-007-arm64/Build/Products/Debug/LinkFlow.app/Contents/MacOS/LinkFlow'` 命中 PID `59824`，确认 arm64 架构可编译并正常运行。
  - 以 `ARCHS=x86_64 ONLY_ACTIVE_ARCH=NO` 单独构建 `.build/DerivedData-p4-007-x86_64`，`xcodebuild build -destination 'platform=macOS,arch=x86_64'` 成功，`/usr/bin/file` 与 `/usr/bin/lipo -info` 均确认 `LinkFlow.app/Contents/MacOS/LinkFlow` 是单架构 `x86_64`。
  - `open -n` 启动 x86_64-only app 后，`pgrep -fl '/DerivedData-p4-007-x86_64/Build/Products/Debug/LinkFlow.app/Contents/MacOS/LinkFlow'` 命中 PID `60641`，确认 x86_64 架构在当前 Apple Silicon + Rosetta 环境可编译并正常运行。

## 剩余工作

- **Phase 3**：已全部完成。
- **Phase 4**：
  - `p4-015` 已切到 `passing`：用户人工复测确认从 Menu Bar 打开配置时，菜单弹层会先消失，且不再出现系统提示音。
  - `p4-001`、`p4-002` 已切到 `passing`。
  - `p4-003` 已按新验收口径切到 `passing`：LinkFlow 自身从被系统拉起到开始执行 URL 转发的真实样本为 `67.50ms / 68.50ms`，满足 `<=100ms`；第三方浏览器实际被系统唤起的耗时不再纳入此任务。
  - `p4-004` 已按当前机器的真实安装环境切到 `passing`：Chrome/Safari/Arc 共存路径已补自动化测试并通过，主机实际额外检测到 Edge，Firefox 留待后续环境补证。
  - `p4-005` 已切到 `passing`：特殊 URL 的解析、自动化分发、以及真实默认浏览器点击链路都已补证。
  - `p4-006` 已切到 `passing`：100 次快速入队压力验证已补自动化证据并通过。
  - `p4-007` 已切到 `passing`：已拿到 arm64-only 原生运行与 x86_64-only 单架构运行证据。
  - `p4-008` 已切到 `passing`：Arc 已改为专用 Space 复用链路，覆盖“运行中直接向当前 Space 注入新标签页”“未运行先拉起再等待恢复窗口注入”“脚本失败安全回退”三条路径。
  - `p4-009` 已切到 `passing`：设置页 sidebar 的“通用设置 / 关于 / 自定义分组”现在走显式 selection 写回链路，相关自动化测试已补齐并通过。
  - `p4-010` 已切到 `passing`：构建产物已带 `LSUIElement = YES`，菜单栏应用的 Dockless 形态已补齐，设置窗口 presenter 的激活行为也有自动化断言覆盖。
  - `p4-011` 保持 `passing`，作为第一轮列可见性修复记录。
  - `p4-012` 已切到 `passing`：设置窗口相关的双栏、保存回弹、登录项无响应与规则页三栏宽度挤压问题都已收口，并完成用户人工复测。
  - `p4-014` 已切到 `passing`：方案 A 修复已落地，用户人工复测通过；唯一残留是非沙箱 XCTest 因平台提权额度限制未能在本轮补跑。
- **Phase 5**：
  - `p5-006` 已切到 `passing`：默认浏览器确认弹窗、关于页和默认浏览器引导卡片现在统一走嵌入式 App Icon 渲染链路，相关像素级测试已补齐并通过。
  - `p5-001` 本地 Release Archive 与 `p5-002` DMG 本地打包已后移，待人工回归问题收敛后再执行。

## 决策记录

- `p4-001` 采用“移除常驻 Settings scene，改为按需 AppKit presenter”方案，而不是在 SwiftUI scene 内做占位懒加载。这样持有链更清晰，也更容易在关闭时显式释放窗口资源。
- 按用户要求，验证链与产品代码严格分离；没有向 `LinkFlow` 主代码加入 profiling mode 或调试开关。
- 本机对 `xcodebuild` 驱动的定向测试做 Leaks tracing 仍会受 SIP 限制，`xctrace export --xpath` 也仍不稳定；本轮采用“外部 harness + Instruments GUI 读 trace”作为最终验证路径。
- `p4-002` 没有移除浏览器图标能力本身，而是把它下沉成 `BrowserScanner.IconLoadingMode`；这样既保留 Phase 2 的能力边界，也把 idle 路径的常驻内存压下来。
- `p4-002` 的最终判定使用 `Allocations -> Statistics -> All Heap Allocations -> Persistent Bytes` 作为常驻内存指标；`All Heap & Anonymous VM` 中的 `VM: Dispatch continuations 64.00 MiB` 被记录为匿名 VM 预留观察项，而不是产品持久堆对象回归。
- `p4-003` 采用“缩短 launch 主路径 + 首次分发按 bundle id 直查浏览器 + signpost 独立打点”的方案，而没有把更多 profiling 开关塞进产品代码。
- 当前环境里最可靠的 URL 触发方式仍是用户真实点击或 Finder 打开 `.webloc`；`NSWorkspace.shared.open(url)`、`/usr/bin/open` 等命令行入口能拉起默认浏览器应用，但不稳定地把 cold-start `GURL` 一并交付。
- 旧样本表明问题点曾经在 LinkFlow 收到事件之前：第一次点击阶段只发生了应用启动，未见 `Queued URL Apple Event`；后续点击/迟到交付到达时，LinkFlow 的解析和分发日志完整，说明 Core 路径本身可用。
- 新样本表明把 Apple Event 注册前移后，首个 URL 已能在第一次点击时及时进入 `Queued URL Apple Event`；后续拆分 timing 进一步确认 LinkFlow 自身的“启动到开始转发”已压到 `68.50ms`，剩余约 `173ms` 视为第三方浏览器被系统唤起成本，当前不纳入产品验收。
- `p4-004` 本轮按用户要求以 Chrome / Safari / Arc 为主要真实验收对象；但实际 Launch Services 扫描发现同机还存在 Edge，因此文档里不能再写“本机只有 3 个浏览器”，需如实记录为“四个交集浏览器、Firefox 缺失”。
- `p4-005` 的真实点击补证说明当前特殊 URL 兼容性没有额外产品缺口；本轮新增的主要是测试与证据，而不是产品逻辑修补。
- `p4-006` 沿用“只补验证、不扩大产品改动面”的策略：本轮没有改动 `SerialURLProcessor` 或 `AppDelegate` 逻辑，而是把压力验证收敛到测试层，直接围绕 `p1-004` 的串行队列契约收集证据。
- 当前环境下 `xcodebuild test` 仍需非沙箱运行；沙箱内会因为 `testmanagerd.control` 受限而失败，这属于环境限制，不是产品回归。
- `p4-007` 这轮按 `feature_list.json` 的验收项执行为“分别验证 arm64 与 x86_64 架构都可编译并运行”；其中 x86_64 运行证据来自 Apple Silicon 机器上的单架构 app 启动，不是独立 Intel 实机。
- 因为这次没有改动产品代码，`p4-007` 的工作完全收敛在构建矩阵与运行证据上，没有新增测试文件或产品逻辑。
- 2026-04-27 的人工回归测试发现：当前 Arc 分发沿用普通 `NSWorkspace.open` 路径时，会新建一个 Arc 窗口，URL 不会直接进入用户当前正在使用的 Arc Space，用户还需要手动点击右上角 `Move to Space`。
- 针对上述回归问题，本轮实现采用 Arc 专用 AppleScript 主链路，并把系统依赖拆成 `ArcSpaceOpening` / `AppleScriptExecuting` / `ApplicationLaunching` / `RunningApplicationChecking` / `ThreadSleeping` 协议，以便在不触发真实系统 API 的情况下完整覆盖运行态、冷启动和失败回退分支。
- 后续涉及 AppleScript 的 Arc 验证不能只做“字符串里包含关键字”的单测；这次真实复测表明 `active space` 虽然可读出 `id/title`，但不能被当作后续 `specifier` 继续执行 `select/focus/make at`，否则会在真实 Arc 中抛 `-1700`。更可靠的链路是直接在 `front window` 上 `make new tab`，然后 `select last tab`。
- 这次实测也确认，Arc 自动化链路除了脚本语义，还依赖请求方 app 具备完整的 Apple Events 权限链路：至少需要 `NSAppleEventsUsageDescription`，且在当前签名配置下把 `com.apple.security.automation.apple-events` entitlement 一并加上更稳。没有授权时，系统直接返回 `-1743`，不会进入“脚本成功但选错窗口”这类问题域。
- 当前环境下 `xcodebuild test` 仍需非沙箱运行；本轮 `p4-008` 再次验证了沙箱内会被 `testmanagerd.control` 限制拦截，因此后续涉及 XCTest 的回归项仍应默认直接走非沙箱测试路径。
- 2026-04-27 新发现的 Dock 图标问题表明：`MenuBarExtra` 入口本身不等于 Dockless 菜单栏应用；若缺少 `LSUIElement = YES`，系统仍会把 LinkFlow 当作普通前台应用运行。后续修复应先改 plist，再回归确认设置窗口 presenter 在 agent app 形态下仍能正常前置与交互。
- `p4-010` 的实际修复保持在最小面：没有改动 `LinkFlowApp` 或 AppDelegate 的主流程，只在 `Info.plist` 补齐 `LSUIElement`，并用 presenter 测试守住“Dockless 后仍会显式 activate settings window”的行为。
- 2026-04-27 这次新的手测截图说明：对 macOS 三栏 `NavigationSplitView` 来说，单纯切 `columnVisibility = .doubleColumn` 不能可靠表达“sidebar + detail”这种页面结构。设置页要避免残留幽灵列，必须直接切换到真实的双栏 split view，而不是继续让规则页和设置页共用同一个三栏容器。
- 同一次排查也确认，仓库当前 `SidebarView.swift` 已经与 `p4-009` 的历史记录发生漂移：文档写的是显式 `Button`，源码却回到了 `NavigationLink(value:)`。后续处理人工回归问题时，应优先相信当前源码与最新手测证据，而不是无条件沿用旧的 handoff 结论。
- 2026-04-28 针对规则拖拽排序失效的问题，当前决定先走方案 A：优先保留现有 `List + .onMove + RuleListReorderer + setRuleOrder(_:)` 链路，只修补 macOS 端真实交互上下文，先做最小可验证版本；如果验证结果表明该链路在当前卡片式列表中仍不稳定，再切到显式拖拽实现，避免过早扩大修复面。
- 2026-04-28 本轮验证再次确认：当前环境下沙箱内 `xcodebuild test` 会因为 `com.apple.testmanagerd.control` 被 Sandbox restriction 拦截；本应改走非沙箱 XCTest，但这次提权申请又被平台额度限制拒绝。因此后续要补齐 `p4-014` 的自动化证据，仍需在可用的非沙箱测试窗口重新执行，而不是把这次失败误判为产品回归。

## 修改文件

- `LinkFlow/App/AppDelegate.swift`
- `LinkFlow/App/AppDelegate+Publishing.swift`
- `LinkFlow/App/AppDelegate+RoutingPipeline.swift`
- `LinkFlow/App/ColdStartPerformanceTracker.swift`
- `LinkFlow/Core/BrowserScanner.swift`
- `LinkFlow/Core/BrowserLaunchServices.swift`
- `LinkFlow/Core/InstalledBrowserResolver.swift`
- `LinkFlow/Core/ArcSpaceOpener.swift`
- `LinkFlow/Core/URLDispatcher.swift`
- `LinkFlow/Info.plist`
- `LinkFlow/LinkFlow.entitlements`
- `LinkFlowTests/AppDelegateLaunchLifecycleTests.swift`
- `LinkFlowTests/BrowserScannerTests.swift`
- `LinkFlowTests/ColdStartPerformanceTrackerTests.swift`
- `LinkFlowTests/URLDispatcherArcAutomationTests.swift`
- `LinkFlowTests/URLDispatcherCoexistenceTests.swift`
- `LinkFlowTests/URLDispatcherSpecialURLTests.swift`
- `LinkFlowTests/URLDispatcherTests.swift`
- `LinkFlowTests/URLParsingTests.swift`
- `LinkFlowTests/SerialURLProcessorTests.swift`
- `LinkFlow/App/LinkFlowApp.swift`
- `LinkFlow/App/SettingsWindowPresenter.swift`
- `LinkFlow/App/SettingsWindowRootView.swift`
- `LinkFlowTests/SettingsWindowPresenterTests.swift`
- `LinkFlow/Views/Settings/SettingsWindow.swift`
- `LinkFlow/Views/Settings/SettingsWindow+Layout.swift`
- `LinkFlow/Views/Settings/SettingsWindowLayoutMetrics.swift`
- `LinkFlow/Views/Settings/RuleCardView.swift`
- `LinkFlow/Views/Settings/SidebarView.swift`
- `LinkFlow/Views/Settings/RuleListView.swift`
- `LinkFlowTests/SettingsNavigationStateTests.swift`
- `doc/bug-reports/2026-04-27-general-settings-ghost-content-column/BUG_REPORT.md`
- `doc/bug-reports/2026-04-28-rule-drag-reorder-unresponsive/BUG_REPORT.md`
- `LinkFlow.xcodeproj/project.pbxproj`
- `AGENTS.md`
- `doc/ARCHITECTURE.md`
- `WORK_PLAN.md`
- `doc/PRODUCT.md`
- `feature_list.json`
- `session-handoff.md`
- `session-handoff.md`
- `doc/bug-reports/2026-04-27-dock-icon-visible-for-menubar-app/BUG_REPORT.md`
- `doc/bug-reports/2026-04-27-general-settings-three-column-clipping/BUG_REPORT.md`

## 阻塞点

- 后续若继续做性能项，仍需注意本机 `xctrace export --xpath` 不稳定，优先保留 `.trace` 原件并在 Instruments GUI 中读结果。

## 下一步最佳动作

- **最高优先级待处理项**：如果没有新的人工回归问题，就进入收尾检查与提交阶段。
- **为什么它是下一步**：`p5-001` 与 `p5-002` 都已完成，功能列表中的剩余主线任务已全部收敛。
- **最优动作**：对照 `clean-state-checklist.md` 做最终干净状态检查，确认是否保留 `/Applications/LinkFlow-DMG-Verify.app` 这个验证副本，然后按仓库规约提交变更。
