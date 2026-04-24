import SwiftUI

internal struct SettingsWindow: View {
    internal let configuration: AppConfiguration
    internal let availableBrowsers: [DetectedBrowser]
    internal let onToggleRuleEnabled: (RoutingRule.ID, Bool) -> Void
    internal let onReorderRules: ([RoutingRule]) -> Void
    internal let onSaveRule: (
        RuleEditorDraft,
        @escaping (Result<RuleEditorDraft.SaveResult, Error>) -> Void
    ) -> Void

    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var selection: SettingsSidebarSelection? = .allRules
    @State private var selectedRuleID: RoutingRule.ID?
    @State private var editorDraft: RuleEditorDraft?
    @State private var editorErrorMessage: String?
    @State private var isSavingRule = false

    private var navigationState: SettingsNavigationState {
        SettingsNavigationState(
            configuration: configuration,
            selection: selection
        )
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
        .onAppear(perform: synchronizeEditorContext)
        .onChange(of: selection) { _ in
            synchronizeEditorContext()
        }
        .onChange(of: configuration) { _ in
            synchronizeEditorContext()
        }
    }

    private var ruleSummary: some View {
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

                if supportsRuleEditing {
                    Button {
                        startCreatingRule()
                    } label: {
                        Label("新建规则", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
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
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var detailPane: some View {
        Group {
            if supportsRuleEditing, let editorDraft {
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

private extension SettingsWindow {
    var supportsRuleEditing: Bool {
        switch selection {
        case .general, .about:
            return false
        case .allRules, .group, nil:
            return true
        }
    }

    var selectedGroupID: RuleGroup.ID? {
        guard case let .group(groupID) = selection else {
            return nil
        }

        return groupID
    }

    private var emptyRulesState: some View {
        VStack(spacing: 12) {
            Image(systemName: navigationState.emptyStateSymbolName)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.secondary)

            Text(navigationState.emptyStateTitle)
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)

            Text(navigationState.emptyStateMessage)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var settingsStatusPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(navigationState.detailTitle)
                    .font(.system(.title2, design: .rounded))
                    .fontWeight(.semibold)
                Text(navigationState.detailSubtitle)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                detailMetric(
                    title: "全局拦截",
                    value: configuration.isInterceptionEnabled ? "开启" : "暂停",
                    systemImageName: configuration.isInterceptionEnabled ? "bolt.fill" : "pause.circle"
                )
                detailMetric(
                    title: "兜底浏览器",
                    value: configuration.fallback.fallbackBrowserId,
                    systemImageName: "safari"
                )
                detailMetric(
                    title: "最近记录",
                    value: "\(configuration.recentURLs.count)",
                    systemImageName: "clock.arrow.circlepath"
                )
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func detailMetric(title: String, value: String, systemImageName: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImageName)
                .frame(width: 20)
                .foregroundStyle(Color.accentColor)

            Text(title)
                .font(.system(.body, design: .rounded))

            Spacer(minLength: 12)

            Text(value)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }

    private func detailPlaceholder(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.system(.title2, design: .rounded))
                .fontWeight(.semibold)

            Text(subtitle)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private func synchronizeEditorContext() {
        guard supportsRuleEditing else {
            selectedRuleID = nil
            editorDraft = nil
            editorErrorMessage = nil
            return
        }

        if let selectedRule = selectedRule,
           navigationState.displayedRules.contains(where: { $0.id == selectedRule.id }) {
            editorDraft = RuleEditorDraft.makeDraft(
                for: selectedRule,
                configuration: configuration,
                preferredGroupID: selectedGroupID,
                availableBrowsers: availableBrowsers
            )
            return
        }

        guard let firstRule = navigationState.displayedRules.first else {
            selectedRuleID = nil
            editorDraft = nil
            editorErrorMessage = nil
            return
        }

        selectedRuleID = firstRule.id
        editorDraft = RuleEditorDraft.makeDraft(
            for: firstRule,
            configuration: configuration,
            preferredGroupID: selectedGroupID,
            availableBrowsers: availableBrowsers
        )
    }

    private var selectedRule: RoutingRule? {
        guard let selectedRuleID else {
            return nil
        }

        return configuration.rules.first(where: { $0.id == selectedRuleID })
    }

    private func selectRule(withID ruleID: RoutingRule.ID) {
        guard let rule = configuration.rules.first(where: { $0.id == ruleID }) else {
            return
        }

        selectedRuleID = ruleID
        editorErrorMessage = nil
        editorDraft = RuleEditorDraft.makeDraft(
            for: rule,
            configuration: configuration,
            preferredGroupID: selectedGroupID,
            availableBrowsers: availableBrowsers
        )
    }

    private func startCreatingRule() {
        selectedRuleID = nil
        editorErrorMessage = nil
        editorDraft = RuleEditorDraft.makeDraft(
            configuration: configuration,
            preferredGroupID: selectedGroupID,
            availableBrowsers: availableBrowsers
        )
    }

    private func saveCurrentDraft() {
        guard let editorDraft else {
            return
        }

        isSavingRule = true
        editorErrorMessage = nil

        onSaveRule(editorDraft) { result in
            isSavingRule = false

            switch result {
            case let .success(saveResult):
                selectedRuleID = saveResult.ruleID
                self.editorDraft = RuleEditorDraft.makeDraft(
                    for: saveResult.configuration.rules.first(where: { $0.id == saveResult.ruleID }),
                    configuration: saveResult.configuration,
                    preferredGroupID: selectedGroupID,
                    availableBrowsers: availableBrowsers
                )
            case let .failure(error):
                editorErrorMessage = saveErrorMessage(for: error)
            }
        }
    }

    private func saveErrorMessage(for error: Error) -> String {
        if let validationError = error as? RuleStore.ValidationError {
            switch validationError {
            case let .invalidRegex(_, ruleName, pattern):
                return "无法保存规则“\(ruleName)”，正则表达式无效：\(pattern)"
            }
        }

        return "保存规则时发生错误，请稍后重试。"
    }
}
