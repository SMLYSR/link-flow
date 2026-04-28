import SwiftUI

internal struct SettingsWindow: View {
    internal let configuration: AppConfiguration
    internal let aboutAppInfo: AboutAppInfo
    internal let defaultBrowserResolution: DefaultBrowserManager.Resolution?
    internal let fallbackResolution: FallbackResolver.Resolution?
    internal let launchAtLoginResolution: LaunchAtLoginManager.Resolution?
    internal let availableBrowsers: [DetectedBrowser]
    internal let onToggleRuleEnabled: (RoutingRule.ID, Bool) -> Void
    internal let onReorderRules: ([RoutingRule]) -> Void
    internal let onSaveRule: (
        RuleEditorDraft,
        @escaping (Result<RuleEditorDraft.SaveResult, Error>) -> Void
    ) -> Void
    internal let onSaveGroup: (
        RuleGroupEditorDraft,
        @escaping (Result<RuleGroupEditorDraft.SaveResult, Error>) -> Void
    ) -> Void
    internal let onDeleteGroup: (
        RuleGroup.ID,
        @escaping (Result<RuleGroupEditorDraft.DeleteResult, Error>) -> Void
    ) -> Void
    internal let onSaveGeneralSettings: (
        GeneralSettingsDraft,
        @escaping (Result<AppConfiguration, Error>) -> Void
    ) -> Void
    internal let onRefreshGeneralSettingsStatus: () -> Void
    internal let onOpenDefaultBrowserGuide: () -> Void
    internal let onSetLaunchAtLoginEnabled: (
        Bool,
        @escaping (Result<LaunchAtLoginManager.Resolution, Error>) -> Void
    ) -> Void
    internal let onOpenLaunchAtLoginSystemSettings: () -> Void

    @State var selection: SettingsSidebarSelection? = .allRules
    @State var isSidebarCollapsed = false
    @State var isRuleReordering = false
    @State var selectedRuleID: RoutingRule.ID?
    @State var editorDraft: RuleEditorDraft?
    @State var editorErrorMessage: String?
    @State var isSavingRule = false
    @State var groupEditorDraft: RuleGroupEditorDraft?
    @State var groupEditorErrorMessage: String?
    @State var isSavingGroup = false
    @State var generalSettingsDraft: GeneralSettingsDraft?
    @State var generalSettingsErrorMessage: String?
    @State var generalSettingsStatusMessage: String?
    @State var isSavingGeneralSettings = false
    @State var isUpdatingLaunchAtLogin = false
    @State var launchAtLoginErrorMessage: String?
}
