import SwiftUI

internal struct GeneralSettingsView: View {
    internal let configuration: AppConfiguration
    internal let availableBrowsers: [DetectedBrowser]
    internal let defaultBrowserResolution: DefaultBrowserManager.Resolution?
    internal let fallbackResolution: FallbackResolver.Resolution?
    internal let launchAtLoginResolution: LaunchAtLoginManager.Resolution?
    @Binding internal var draft: GeneralSettingsDraft
    internal let usesCompactLayout: Bool
    internal let isSavingSettings: Bool
    internal let settingsErrorMessage: String?
    internal let settingsStatusMessage: String?
    internal let isUpdatingLaunchAtLogin: Bool
    internal let launchAtLoginErrorMessage: String?
    internal let onSave: () -> Void
    internal let onRefreshDefaultBrowserStatus: () -> Void
    internal let onOpenDefaultBrowserGuide: () -> Void
    internal let onSetLaunchAtLoginEnabled: (Bool) -> Void
    internal let onOpenLoginItemsSystemSettings: () -> Void

    internal var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: sectionSpacing) {
                header
                defaultBrowserCard
                fallbackCard
                behaviorCard
                launchAtLoginCard
                actionSection
            }
            .padding(containerPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.linkFlowWindowBackground)
    }
}

private extension GeneralSettingsView {
    var containerPadding: CGFloat {
        usesCompactLayout ? DesignTokens.spacingLG : DesignTokens.spacingXL
    }

    var sectionSpacing: CGFloat {
        usesCompactLayout ? 16 : 18
    }

    var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("通用设置")
                .font(.system(.title2, design: .rounded))
                .fontWeight(.semibold)
            Text("管理默认浏览器状态、兜底分发、全局拦截和历史记录保留策略。")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)
        }
    }

    var defaultBrowserCard: some View {
        settingsCard(title: "默认浏览器状态", systemImageName: "safari") {
            if defaultBrowserResolution?.requiresGuide != false {
                DefaultBrowserGuide(
                    resolution: defaultBrowserResolution,
                    currentDefaultBrowserName: currentDefaultBrowserName,
                    onOpenGuide: onOpenDefaultBrowserGuide,
                    onRefresh: onRefreshDefaultBrowserStatus
                )
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        Circle()
                            .fill(defaultBrowserStatusColor)
                            .frame(width: 10, height: 10)

                        Text(defaultBrowserStatusText)
                            .font(.system(.headline, design: .rounded))

                        Spacer(minLength: 0)
                    }

                    if let browserName = currentDefaultBrowserName {
                        Text("系统当前默认浏览器：\(browserName)")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                    } else {
                        Text("暂时无法解析系统当前默认浏览器。")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        onRefreshDefaultBrowserStatus()
                    } label: {
                        Label("刷新状态", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .symbolRenderingMode(.monochrome)
                }
            }
        }
    }

    var fallbackCard: some View {
        settingsCard(title: "兜底分发", systemImageName: "arrow.triangle.branch") {
            VStack(alignment: .leading, spacing: 16) {
                settingField(title: "兜底浏览器") {
                    Picker("兜底浏览器", selection: fallbackBrowserBinding) {
                        ForEach(availableBrowsers, id: \.id) { browser in
                            Text(browser.name).tag(browser.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .disabled(availableBrowsers.isEmpty || isSavingSettings)
                }

                if fallbackProfiles.isEmpty {
                    Text("当前浏览器没有可选 Profile，未命中的链接会直接在所选浏览器中打开。")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.secondary)
                } else {
                    settingField(title: "兜底 Profile") {
                        Picker("兜底 Profile", selection: fallbackProfileBinding) {
                            Text("浏览器默认").tag("")

                            ForEach(fallbackProfiles, id: \.id) { profile in
                                Text(profile.displayName).tag(profile.id)
                            }
                        }
                        .pickerStyle(.menu)
                        .labelsHidden()
                        .disabled(isSavingSettings)
                    }
                }

                if let fallbackResolution, fallbackResolution.requiresAttention {
                    Label(
                        fallbackAttentionMessage(for: fallbackResolution),
                        systemImage: "exclamationmark.triangle.fill"
                    )
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.orange)
                }
            }
        }
    }

    var behaviorCard: some View {
        settingsCard(title: "行为控制", systemImageName: "slider.horizontal.3") {
            VStack(alignment: .leading, spacing: 16) {
                Toggle(isOn: $draft.isInterceptionEnabled) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("全局拦截开关")
                            .font(.system(.headline, design: .rounded))
                        Text(draft.isInterceptionEnabled ? "开启后会优先走规则匹配。" : "关闭后所有 URL 都会直接走兜底浏览器。")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .disabled(isSavingSettings)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("历史记录上限")
                            .font(.system(.headline, design: .rounded))

                        Spacer(minLength: 12)

                        Text("\(draft.normalizedRecentURLLimit) 条")
                            .font(.system(.headline, design: .rounded))
                            .foregroundStyle(.secondary)
                    }

                    Stepper(
                        value: $draft.recentURLLimit,
                        in: GeneralSettingsDraft.recentURLLimitRange
                    ) {
                        Text("保留最近拦截记录，超出后自动删除最旧条目。")
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .disabled(isSavingSettings)

                    Text("当前已保存 \(configuration.recentURLs.count) 条历史记录。")
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    var launchAtLoginCard: some View {
        settingsCard(title: "登录项", systemImageName: "power") {
            VStack(alignment: .leading, spacing: 12) {
                Toggle(isOn: launchAtLoginBinding) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("开机自启")
                            .font(.system(.headline, design: .rounded))
                        Text(launchAtLoginStatusText)
                            .font(.system(.footnote, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                }
                .toggleStyle(.switch)
                .disabled(isUpdatingLaunchAtLogin)

                if launchAtLoginResolution?.requiresSystemSettingsApproval == true {
                    if usesCompactLayout {
                        VStack(alignment: .leading, spacing: 10) {
                            Label("系统还需要你在“登录项”里批准这个应用。", systemImage: "lock.shield")
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(.orange)

                            Button("打开系统设置") {
                                onOpenLoginItemsSystemSettings()
                            }
                            .buttonStyle(.bordered)
                        }
                    } else {
                        HStack {
                            Label("系统还需要你在“登录项”里批准这个应用。", systemImage: "lock.shield")
                                .font(.system(.footnote, design: .rounded))
                                .foregroundStyle(.orange)

                            Spacer(minLength: 12)

                            Button("打开系统设置") {
                                onOpenLoginItemsSystemSettings()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }

                if let launchAtLoginErrorMessage, !launchAtLoginErrorMessage.isEmpty {
                    Text(launchAtLoginErrorMessage)
                        .font(.system(.footnote, design: .rounded))
                        .foregroundStyle(.red)
                }
            }
        }
    }

    var actionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let settingsErrorMessage, !settingsErrorMessage.isEmpty {
                Text(settingsErrorMessage)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.red)
            }

            if let settingsStatusMessage, !settingsStatusMessage.isEmpty {
                Text(settingsStatusMessage)
                    .font(.system(.footnote, design: .rounded))
                    .foregroundStyle(.green)
            }

            HStack {
                Spacer(minLength: 0)

                Button(action: onSave) {
                    if isSavingSettings {
                        ProgressView()
                            .controlSize(.small)
                    } else {
                        Text("保存设置")
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(!draft.isSaveEnabled || isSavingSettings || availableBrowsers.isEmpty)
            }
        }
    }

    var defaultBrowserStatusText: String {
        switch defaultBrowserResolution?.status {
        case .currentDefault:
            return "LinkFlow 已是默认浏览器"
        case .notDefault:
            return "LinkFlow 还不是默认浏览器"
        case .unableToDetermine, nil:
            return "暂时无法确认默认浏览器状态"
        }
    }

    var defaultBrowserStatusColor: Color {
        switch defaultBrowserResolution?.status {
        case .currentDefault:
            return .green
        case .notDefault:
            return .orange
        case .unableToDetermine, nil:
            return .secondary
        }
    }

    var currentDefaultBrowserName: String? {
        guard let currentDefaultBrowserURL = defaultBrowserResolution?.currentDefaultBrowserURL else {
            return nil
        }

        let browserName = currentDefaultBrowserURL
            .deletingPathExtension()
            .lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return browserName.isEmpty ? nil : browserName
    }

    var fallbackProfiles: [BrowserProfile] {
        draft.availableProfiles(in: availableBrowsers)
    }

    var fallbackBrowserBinding: Binding<String> {
        Binding(
            get: { draft.fallbackBrowserId },
            set: { newBrowserID in
                draft.selectFallbackBrowser(
                    newBrowserID,
                    availableBrowsers: availableBrowsers
                )
            }
        )
    }

    var fallbackProfileBinding: Binding<String> {
        Binding(
            get: { draft.normalizedFallbackProfileID ?? "" },
            set: { newValue in
                draft.fallbackProfileId = newValue.isEmpty ? nil : newValue
            }
        )
    }

    var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { launchAtLoginResolution?.isEnabled ?? false },
            set: { isEnabled in
                onSetLaunchAtLoginEnabled(isEnabled)
            }
        )
    }

    var launchAtLoginStatusText: String {
        switch launchAtLoginResolution?.status {
        case .enabled:
            return "登录后会自动启动 LinkFlow。"
        case .requiresApproval:
            return "已经提交登录项请求，但系统还需要你的确认。"
        case .notFound:
            return "当前环境找不到登录项注册信息。"
        case .notRegistered, nil:
            return "登录后不会自动启动。"
        }
    }

    func fallbackAttentionMessage(for resolution: FallbackResolver.Resolution) -> String {
        switch resolution.status {
        case .available:
            return "当前兜底浏览器可正常使用。"
        case .configuredBrowserUnavailable:
            return "配置里的兜底浏览器当前不可用，运行时会临时回退到 Safari。"
        case .safariUnavailable:
            return "连 Safari 都不可用，兜底分发需要尽快修复。"
        }
    }

    func settingsCard<Content: View>(
        title: String,
        systemImageName: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingLG) {
            Label(title, systemImage: systemImageName)
                .font(.system(.headline, design: .rounded))
                .symbolRenderingMode(.monochrome)

            content()
        }
        .padding(usesCompactLayout ? 16 : 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .linkFlowPaperCard()
    }

    func settingField<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            Text(title)
                .font(.system(.headline, design: .rounded))
            content()
        }
    }
}
