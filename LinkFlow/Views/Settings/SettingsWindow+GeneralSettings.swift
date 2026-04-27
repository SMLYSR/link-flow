import SwiftUI

extension SettingsWindow {
    var settingsOverviewPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(navigationState.navigationTitle)
                    .font(.system(.title2, design: .rounded))
                    .fontWeight(.semibold)
                Text(navigationState.summarySubtitle)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Divider()

            if defaultBrowserResolution?.requiresGuide != false {
                DefaultBrowserGuide(
                    resolution: defaultBrowserResolution,
                    currentDefaultBrowserName: currentDefaultBrowserName,
                    onOpenGuide: onOpenDefaultBrowserGuide,
                    onRefresh: onRefreshGeneralSettingsStatus
                )
            }

            VStack(alignment: .leading, spacing: 12) {
                detailMetric(
                    title: "默认浏览器",
                    value: defaultBrowserStatusSummary,
                    systemImageName: "safari"
                )
                detailMetric(
                    title: "全局拦截",
                    value: configuration.isInterceptionEnabled ? "开启" : "暂停",
                    systemImageName: configuration.isInterceptionEnabled ? "bolt.fill" : "pause.circle"
                )
                detailMetric(
                    title: "兜底浏览器",
                    value: fallbackBrowserSummary,
                    systemImageName: "arrow.triangle.branch"
                )
                detailMetric(
                    title: "历史记录上限",
                    value: "\(configuration.recentURLLimit) 条",
                    systemImageName: "clock.arrow.circlepath"
                )
            }

            Spacer()
        }
        .padding(DesignTokens.spacingXL)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.linkFlowPanelBackground)
    }

    var defaultBrowserStatusSummary: String {
        switch defaultBrowserResolution?.status {
        case .currentDefault:
            return "已设为默认"
        case .notDefault:
            return "尚未设为默认"
        case .unableToDetermine, nil:
            return "状态未知"
        }
    }

    var fallbackBrowserSummary: String {
        if let browser = availableBrowsers.first(where: { $0.id == configuration.fallback.fallbackBrowserId }) {
            return browser.name
        }

        if configuration.fallback.fallbackBrowserId == FallbackConfig.safariBrowserId {
            return "Safari"
        }

        return configuration.fallback.fallbackBrowserId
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

    func synchronizeGeneralSettingsIfNeeded() -> Bool {
        guard selection == .general else {
            generalSettingsDraft = nil
            generalSettingsErrorMessage = nil
            generalSettingsStatusMessage = nil
            launchAtLoginErrorMessage = nil
            return false
        }

        selectedRuleID = nil
        editorDraft = nil
        editorErrorMessage = nil
        groupEditorDraft = nil
        groupEditorErrorMessage = nil

        let synchronizedDraft = GeneralSettingsDraft.synchronizedDraft(
            currentDraft: generalSettingsDraft,
            configuration: configuration,
            availableBrowsers: availableBrowsers
        )

        if generalSettingsDraft != synchronizedDraft {
            generalSettingsDraft = synchronizedDraft
        }

        return true
    }

    func saveGeneralSettings() {
        guard let generalSettingsDraft else {
            return
        }

        isSavingGeneralSettings = true
        generalSettingsErrorMessage = nil
        generalSettingsStatusMessage = nil

        onSaveGeneralSettings(generalSettingsDraft) { result in
            isSavingGeneralSettings = false

            switch result {
            case let .success(configuration):
                self.generalSettingsDraft = GeneralSettingsDraft.makeDraft(
                    configuration: configuration,
                    availableBrowsers: availableBrowsers
                )
                generalSettingsStatusMessage = "设置已保存。"
            case let .failure(error):
                generalSettingsErrorMessage = saveErrorMessage(for: error)
            }
        }
    }

    func setLaunchAtLoginEnabled(_ isEnabled: Bool) {
        isUpdatingLaunchAtLogin = true
        launchAtLoginErrorMessage = nil

        onSetLaunchAtLoginEnabled(isEnabled) { result in
            isUpdatingLaunchAtLogin = false

            if case let .failure(error) = result {
                launchAtLoginErrorMessage = saveErrorMessage(for: error)
            }
        }
    }
}
