import SwiftUI

extension SettingsWindow {
    var navigationState: SettingsNavigationState {
        SettingsNavigationState(
            configuration: configuration,
            selection: selection
        )
    }

    var usesSettingsDetailLayout: Bool {
        Self.usesSettingsDetailLayout(for: selection)
    }

    var layoutMetrics: LayoutMetrics {
        Self.layoutMetrics(
            configuration: configuration,
            selection: selection,
            availableBrowsers: availableBrowsers
        )
    }

    internal var body: some View {
        Group {
            if usesSettingsDetailLayout {
                settingsSplitView
            } else {
                rulesSplitView
            }
        }
        .frame(
            minWidth: usesSettingsDetailLayout
                ? layoutMetrics.settingsWindowMinWidth
                : layoutMetrics.rulesWindowMinWidth,
            idealWidth: usesSettingsDetailLayout
                ? layoutMetrics.settingsWindowIdealWidth
                : layoutMetrics.rulesWindowIdealWidth,
            minHeight: 560,
            idealHeight: 640
        )
        .onAppear {
            synchronizeEditorContext()
        }
        .onChange(of: selection) { newSelection in
            if case .group = newSelection {
                selectedRuleID = nil
            }
            synchronizeEditorContext()
        }
        .onChange(of: configuration) { _ in
            synchronizeEditorContext()
        }
        .onChange(of: availableBrowsers) { _ in
            synchronizeEditorContext()
        }
        .onAppear(perform: onRefreshGeneralSettingsStatus)
    }

    static func usesSettingsDetailLayout(
        for selection: SettingsSidebarSelection?
    ) -> Bool {
        switch selection {
        case .general, .about:
            return true
        case .allRules, .group, nil:
            return false
        }
    }

    private var sidebarColumn: some View {
        SidebarView(
            groups: configuration.ruleGroups,
            selection: $selection
        )
        .navigationSplitViewColumnWidth(
            min: layoutMetrics.sidebarMinWidth,
            ideal: layoutMetrics.sidebarIdealWidth,
            max: layoutMetrics.sidebarMaxWidth
        )
    }

    private var rulesSplitView: some View {
        NavigationSplitView {
            sidebarColumn
        } content: {
            ruleSummary
                .navigationTitle(navigationState.navigationTitle)
                .frame(
                    minWidth: layoutMetrics.summaryMinWidth,
                    idealWidth: layoutMetrics.summaryIdealWidth,
                    maxWidth: .infinity,
                    maxHeight: .infinity,
                    alignment: .topLeading
                )
                .navigationSplitViewColumnWidth(
                    min: layoutMetrics.summaryMinWidth,
                    ideal: layoutMetrics.summaryIdealWidth,
                    max: layoutMetrics.summaryMaxWidth
                )
        } detail: {
            detailPane
                .navigationTitle("详情")
                .frame(
                    minWidth: layoutMetrics.detailMinWidth,
                    idealWidth: layoutMetrics.detailIdealWidth,
                    maxWidth: .infinity,
                    maxHeight: .infinity,
                    alignment: .topLeading
                )
                .navigationSplitViewColumnWidth(
                    min: layoutMetrics.detailMinWidth,
                    ideal: layoutMetrics.detailIdealWidth,
                    max: layoutMetrics.detailMaxWidth
                )
        }
    }

    private var settingsSplitView: some View {
        NavigationSplitView {
            sidebarColumn
        } detail: {
            detailPane
                .frame(
                    minWidth: layoutMetrics.detailMinWidth,
                    idealWidth: layoutMetrics.detailIdealWidth,
                    maxWidth: .infinity,
                    maxHeight: .infinity,
                    alignment: .topLeading
                )
                .navigationTitle(navigationState.navigationTitle)
                .navigationSplitViewColumnWidth(
                    min: layoutMetrics.detailMinWidth,
                    ideal: layoutMetrics.detailIdealWidth,
                    max: layoutMetrics.detailMaxWidth
                )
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
                    settingsStatusMessage: generalSettingsStatusMessage,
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
