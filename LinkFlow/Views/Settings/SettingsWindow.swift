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

    @State var columnVisibility: NavigationSplitViewVisibility = .all
    @State var selection: SettingsSidebarSelection? = .allRules
    @State var selectedRuleID: RoutingRule.ID?
    @State var editorDraft: RuleEditorDraft?
    @State var editorErrorMessage: String?
    @State var isSavingRule = false
    @State var groupEditorDraft: RuleGroupEditorDraft?
    @State var groupEditorErrorMessage: String?
    @State var isSavingGroup = false
    @State var generalSettingsDraft: GeneralSettingsDraft?
    @State var generalSettingsErrorMessage: String?
    @State var isSavingGeneralSettings = false
    @State var isUpdatingLaunchAtLogin = false
    @State var launchAtLoginErrorMessage: String?

    var navigationState: SettingsNavigationState {
        SettingsNavigationState(
            configuration: configuration,
            selection: selection
        )
    }

    var preferredColumnVisibility: NavigationSplitViewVisibility {
        Self.preferredColumnVisibility(for: selection)
    }

    internal var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            SidebarView(
                groups: configuration.ruleGroups,
                selection: $selection
            )
            .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 260)
        } content: {
            ruleSummary
                .navigationTitle(navigationState.navigationTitle)
                .navigationSplitViewColumnWidth(min: 280, ideal: 360, max: 460)
        } detail: {
            detailPane
                .navigationTitle("详情")
        }
        .frame(minWidth: 860, idealWidth: 980, minHeight: 560, idealHeight: 640)
        .onAppear {
            synchronizeEditorContext()
            synchronizeColumnVisibility()
        }
        .onChange(of: selection) { newSelection in
            if case .group = newSelection {
                selectedRuleID = nil
            }
            synchronizeEditorContext()
            synchronizeColumnVisibility()
        }
        .onChange(of: configuration) { _ in
            synchronizeEditorContext()
        }
        .onChange(of: availableBrowsers) { _ in
            synchronizeEditorContext()
        }
        .onAppear(perform: onRefreshGeneralSettingsStatus)
    }

    func synchronizeColumnVisibility() {
        let preferredVisibility = preferredColumnVisibility

        if columnVisibility != preferredVisibility {
            columnVisibility = preferredVisibility
        }
    }

    static func preferredColumnVisibility(
        for selection: SettingsSidebarSelection?
    ) -> NavigationSplitViewVisibility {
        switch selection {
        case .general, .about:
            return .doubleColumn
        case .allRules, .group, nil:
            return .all
        }
    }

    private var ruleSummary: some View {
        Group {
            if selection == .general {
                settingsOverviewPane
            } else if selection == .about {
                aboutOverviewPane
            } else {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(navigationState.navigationTitle)
                                .font(.system(.title2, design: .rounded))
                                .fontWeight(.semibold)
                            Text(navigationState.summarySubtitle)
                                .font(.system(.subheadline, design: .rounded))
                                .foregroundStyle(.secondary)
                        }

                        Spacer(minLength: 16)

                        if supportsGroupManagement {
                            Button {
                                startCreatingGroup()
                            } label: {
                                Label("新建分组", systemImage: "folder.badge.plus")
                            }
                            .buttonStyle(.bordered)
                            .symbolRenderingMode(.monochrome)
                        }

                        if selectedGroup != nil {
                            Button {
                                startEditingSelectedGroup()
                            } label: {
                                Label("编辑分组", systemImage: "slider.horizontal.3")
                            }
                            .buttonStyle(.bordered)
                            .symbolRenderingMode(.monochrome)
                        }

                        if supportsRuleEditing {
                            Button {
                                startCreatingRule()
                            } label: {
                                Label("新建规则", systemImage: "plus")
                            }
                            .buttonStyle(.borderedProminent)
                            .symbolRenderingMode(.monochrome)
                        }

                        Text("\(navigationState.displayedRules.count)")
                            .font(.system(.title3, design: .rounded))
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    if navigationState.displayedRules.isEmpty {
                        emptyRulesState
                    } else {
                        RuleListView(
                            allRules: configuration.rules,
                            displayedRules: navigationState.displayedRules,
                            selectedRuleID: selectedRuleID,
                            onToggleRuleEnabled: onToggleRuleEnabled,
                            onSelectRule: selectRule(withID:),
                            onReorderRules: onReorderRules
                        )
                    }
                }
                .padding(DesignTokens.spacingXL)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(Color.linkFlowPanelBackground)
            }
        }
    }

    private var detailPane: some View {
        Group {
            if selection == .general, let generalSettingsDraft {
                GeneralSettingsView(
                    configuration: configuration,
                    availableBrowsers: availableBrowsers,
                    defaultBrowserResolution: defaultBrowserResolution,
                    fallbackResolution: fallbackResolution,
                    launchAtLoginResolution: launchAtLoginResolution,
                    draft: Binding(
                        get: { generalSettingsDraft },
                        set: { self.generalSettingsDraft = $0 }
                    ),
                    isSavingSettings: isSavingGeneralSettings,
                    settingsErrorMessage: generalSettingsErrorMessage,
                    isUpdatingLaunchAtLogin: isUpdatingLaunchAtLogin,
                    launchAtLoginErrorMessage: launchAtLoginErrorMessage,
                    onSave: saveGeneralSettings,
                    onRefreshDefaultBrowserStatus: onRefreshGeneralSettingsStatus,
                    onOpenDefaultBrowserGuide: onOpenDefaultBrowserGuide,
                    onSetLaunchAtLoginEnabled: setLaunchAtLoginEnabled(_:),
                    onOpenLoginItemsSystemSettings: onOpenLaunchAtLoginSystemSettings
                )
            } else if selection == .about {
                AboutView(appInfo: aboutAppInfo)
            } else if let groupEditorDraft {
                RuleGroupEditorView(
                    ruleCount: currentGroupRuleCount,
                    draft: Binding(
                        get: { groupEditorDraft },
                        set: { self.groupEditorDraft = $0 }
                    ),
                    isSaving: isSavingGroup,
                    errorMessage: groupEditorErrorMessage,
                    onSave: saveCurrentGroupDraft,
                    onDelete: deleteCurrentGroup
                )
            } else if supportsRuleEditing, let editorDraft {
                RuleEditorView(
                    availableBrowsers: availableBrowsers,
                    groups: configuration.ruleGroups,
                    draft: Binding(
                        get: { editorDraft },
                        set: { self.editorDraft = $0 }
                    ),
                    isSaving: isSavingRule,
                    errorMessage: editorErrorMessage,
                    onSave: saveCurrentDraft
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
    }
}
