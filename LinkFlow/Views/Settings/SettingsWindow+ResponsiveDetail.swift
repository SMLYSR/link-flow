import SwiftUI

extension SettingsWindow {
    @ViewBuilder
    func detailPane(metrics: LayoutMetrics) -> some View {
        if selection == .general, let generalSettingsDraft {
            generalSettingsDetailPane(
                draft: generalSettingsDraft,
                metrics: metrics
            )
        } else if selection == .about {
            AboutView(appInfo: aboutAppInfo)
        } else if let groupEditorDraft {
            groupEditorDetailPane(
                draft: groupEditorDraft,
                metrics: metrics
            )
        } else if supportsRuleEditing, let editorDraft {
            ruleEditorDetailPane(
                draft: editorDraft,
                metrics: metrics
            )
        } else if supportsRuleEditing {
            detailPlaceholder(
                title: navigationState.detailTitle,
                subtitle: "从左侧列表中选择一条规则，或者创建一条新的路由规则。"
            )
        } else {
            settingsStatusPane
        }
    }

    private func generalSettingsDetailPane(
        draft: GeneralSettingsDraft,
        metrics: LayoutMetrics
    ) -> some View {
        GeneralSettingsView(
            configuration: configuration,
            availableBrowsers: availableBrowsers,
            defaultBrowserResolution: defaultBrowserResolution,
            fallbackResolution: fallbackResolution,
            launchAtLoginResolution: launchAtLoginResolution,
            draft: Binding(
                get: { draft },
                set: { self.generalSettingsDraft = $0 }
            ),
            usesCompactLayout: metrics.usesCompactDetailLayout,
            isSavingSettings: isSavingGeneralSettings,
            settingsErrorMessage: generalSettingsErrorMessage,
            settingsStatusMessage: generalSettingsStatusMessage,
            isUpdatingLaunchAtLogin: isUpdatingLaunchAtLogin,
            launchAtLoginErrorMessage: launchAtLoginErrorMessage,
            onSave: saveGeneralSettings,
            onRefreshDefaultBrowserStatus: onRefreshGeneralSettingsStatus,
            onOpenDefaultBrowserGuide: onOpenDefaultBrowserGuide,
            onSetLaunchAtLoginEnabled: setLaunchAtLoginEnabled(_:),
            onOpenLoginItemsSystemSettings: onOpenLaunchAtLoginSystemSettings
        )
    }

    private func groupEditorDetailPane(
        draft: RuleGroupEditorDraft,
        metrics: LayoutMetrics
    ) -> some View {
        RuleGroupEditorView(
            ruleCount: currentGroupRuleCount,
            draft: Binding(
                get: { draft },
                set: { self.groupEditorDraft = $0 }
            ),
            usesCompactLayout: metrics.usesCompactDetailLayout,
            isSaving: isSavingGroup,
            errorMessage: groupEditorErrorMessage,
            onSave: saveCurrentGroupDraft,
            onDelete: deleteCurrentGroup
        )
    }

    private func ruleEditorDetailPane(
        draft: RuleEditorDraft,
        metrics: LayoutMetrics
    ) -> some View {
        RuleEditorView(
            availableBrowsers: availableBrowsers,
            groups: configuration.ruleGroups,
            draft: Binding(
                get: { draft },
                set: { self.editorDraft = $0 }
            ),
            usesCompactLayout: metrics.usesCompactDetailLayout,
            isSaving: isSavingRule,
            errorMessage: editorErrorMessage,
            onSave: saveCurrentDraft
        )
    }
}
