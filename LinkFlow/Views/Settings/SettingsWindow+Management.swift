import SwiftUI

extension SettingsWindow {
    var supportsRuleEditing: Bool {
        switch selection {
        case .general, .about:
            return false
        case .allRules, .group, nil:
            return true
        }
    }

    var supportsGroupManagement: Bool {
        supportsRuleEditing
    }

    var selectedGroupID: RuleGroup.ID? {
        guard case let .group(groupID) = selection else {
            return nil
        }

        return groupID
    }

    var selectedGroup: RuleGroup? {
        guard let selectedGroupID else {
            return nil
        }

        return configuration.ruleGroups.first(where: { $0.id == selectedGroupID })
    }

    var currentGroupRuleCount: Int {
        selectedGroup?.ruleIds.count ?? 0
    }

    var emptyRulesState: some View {
        VStack(spacing: DesignTokens.spacingMD) {
            Image(systemName: navigationState.emptyStateSymbolName)
                .font(.system(size: 34, weight: .medium))
                .linkFlowMonochromeSymbol(.secondary)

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

    var settingsStatusPane: some View {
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
        .padding(DesignTokens.spacingXL)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.linkFlowWindowBackground)
    }

    func detailMetric(title: String, value: String, systemImageName: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImageName)
                .frame(width: 20)
                .linkFlowMonochromeSymbol(.accentColor)

            Text(title)
                .font(.system(.body, design: .rounded))

            Spacer(minLength: 12)

            Text(value)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(DesignTokens.spacingMD)
        .linkFlowPaperCard(
            cornerRadius: DesignTokens.cornerRadius,
            shadowColor: Color.linkFlowPaperShadow.opacity(0.65)
        )
    }

    func detailPlaceholder(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
            Text(title)
                .font(.system(.title2, design: .rounded))
                .fontWeight(.semibold)

            Text(subtitle)
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)

            Spacer()
        }
        .padding(DesignTokens.spacingXL)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color.linkFlowWindowBackground)
    }

    func synchronizeEditorContext() {
        if synchronizeGeneralSettingsIfNeeded() {
            return
        }

        guard supportsRuleEditing else {
            resetDetailState()
            return
        }

        guard synchronizeGroupSelectionValidity() else {
            return
        }

        if synchronizeGroupEditorIfNeeded() {
            return
        }

        if synchronizeRuleEditorIfNeeded() {
            return
        }

        if synchronizeSelectedGroupFallbackIfNeeded() {
            return
        }

        selectFirstDisplayedRuleIfNeeded()
    }

    func selectRule(withID ruleID: RoutingRule.ID) {
        guard let rule = configuration.rules.first(where: { $0.id == ruleID }) else {
            return
        }

        isRuleReordering = false
        selectedRuleID = ruleID
        editorErrorMessage = nil
        groupEditorDraft = nil
        groupEditorErrorMessage = nil
        generalSettingsDraft = nil
        generalSettingsErrorMessage = nil
        editorDraft = makeRuleDraft(for: rule)
    }

    func startCreatingRule() {
        isRuleReordering = false
        selectedRuleID = nil
        editorErrorMessage = nil
        groupEditorDraft = nil
        groupEditorErrorMessage = nil
        generalSettingsDraft = nil
        generalSettingsErrorMessage = nil
        editorDraft = RuleEditorDraft.makeDraft(
            configuration: configuration,
            preferredGroupID: selectedGroupID,
            availableBrowsers: availableBrowsers
        )
    }

    func startCreatingGroup() {
        if !supportsRuleEditing {
            selection = .allRules
        }

        isRuleReordering = false
        selectedRuleID = nil
        editorDraft = nil
        editorErrorMessage = nil
        groupEditorErrorMessage = nil
        generalSettingsDraft = nil
        generalSettingsErrorMessage = nil
        groupEditorDraft = RuleGroupEditorDraft.makeDraft()
    }

    func startEditingSelectedGroup() {
        guard let selectedGroup else {
            return
        }

        isRuleReordering = false
        selectedRuleID = nil
        editorDraft = nil
        editorErrorMessage = nil
        groupEditorErrorMessage = nil
        generalSettingsDraft = nil
        generalSettingsErrorMessage = nil
        groupEditorDraft = RuleGroupEditorDraft.makeDraft(for: selectedGroup)
    }

    func saveCurrentDraft() {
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
                groupEditorDraft = nil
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

    func saveCurrentGroupDraft() {
        guard let groupEditorDraft else {
            return
        }

        isSavingGroup = true
        groupEditorErrorMessage = nil

        onSaveGroup(groupEditorDraft) { result in
            isSavingGroup = false

            switch result {
            case let .success(saveResult):
                selectedRuleID = nil
                selection = .group(saveResult.groupID)
                self.groupEditorDraft = RuleGroupEditorDraft.makeDraft(
                    for: saveResult.configuration.ruleGroups.first(where: { $0.id == saveResult.groupID })
                )
            case let .failure(error):
                groupEditorErrorMessage = groupSaveErrorMessage(for: error)
            }
        }
    }

    func deleteCurrentGroup() {
        guard let groupID = groupEditorDraft?.groupID else {
            return
        }

        isSavingGroup = true
        groupEditorErrorMessage = nil

        onDeleteGroup(groupID) { result in
            isSavingGroup = false

            switch result {
            case .success:
                selectedRuleID = nil
                selection = .allRules
                groupEditorDraft = nil
                groupEditorErrorMessage = nil
            case let .failure(error):
                groupEditorErrorMessage = groupSaveErrorMessage(for: error)
            }
        }
    }

    var selectedRule: RoutingRule? {
        guard let selectedRuleID else {
            return nil
        }

        return configuration.rules.first(where: { $0.id == selectedRuleID })
    }

    func saveErrorMessage(for error: Error) -> String {
        if let validationError = error as? RuleStore.ValidationError {
            switch validationError {
            case let .invalidRegex(_, ruleName, pattern):
                return "无法保存规则“\(ruleName)”，正则表达式无效：\(pattern)"
            }
        }

        if error.localizedDescription.isEmpty {
            return "保存时发生错误，请稍后重试。"
        }

        return "保存时发生错误，请稍后重试。 \(error.localizedDescription)"
    }

    func groupSaveErrorMessage(for error: Error) -> String {
        "保存分组时发生错误，请稍后重试。\(error.localizedDescription.isEmpty ? "" : " \(error.localizedDescription)")"
    }

    func synchronizeGroupSelectionValidity() -> Bool {
        guard let selectedGroupID,
              configuration.ruleGroups.contains(where: { $0.id == selectedGroupID }) == false else {
            return true
        }

        selection = .allRules
        resetDetailState()
        return false
    }

    func synchronizeGroupEditorIfNeeded() -> Bool {
        guard let selectedGroup,
              case .group = selection,
              selectedRuleID == nil else {
            return false
        }

        editorDraft = nil
        editorErrorMessage = nil
        groupEditorDraft = RuleGroupEditorDraft.makeDraft(for: selectedGroup)
        return true
    }

    func synchronizeRuleEditorIfNeeded() -> Bool {
        guard let selectedRule,
              navigationState.displayedRules.contains(where: { $0.id == selectedRule.id }) else {
            return false
        }

        groupEditorDraft = nil
        groupEditorErrorMessage = nil
        editorDraft = makeRuleDraft(for: selectedRule)
        return true
    }

    func synchronizeSelectedGroupFallbackIfNeeded() -> Bool {
        guard let selectedGroup else {
            return false
        }

        selectedRuleID = nil
        editorDraft = nil
        editorErrorMessage = nil
        groupEditorDraft = RuleGroupEditorDraft.makeDraft(for: selectedGroup)
        return true
    }

    func selectFirstDisplayedRuleIfNeeded() {
        guard let firstRule = navigationState.displayedRules.first else {
            resetDetailState()
            return
        }
        selectedRuleID = firstRule.id
        groupEditorDraft = nil
        groupEditorErrorMessage = nil
        editorDraft = makeRuleDraft(for: firstRule)
    }

    func makeRuleDraft(for rule: RoutingRule?) -> RuleEditorDraft {
        RuleEditorDraft.makeDraft(
            for: rule,
            configuration: configuration,
            preferredGroupID: selectedGroupID,
            availableBrowsers: availableBrowsers
        )
    }
    func resetDetailState() {
        selectedRuleID = nil
        editorDraft = nil
        editorErrorMessage = nil
        groupEditorDraft = nil
        groupEditorErrorMessage = nil
        generalSettingsDraft = nil
        generalSettingsErrorMessage = nil
        launchAtLoginErrorMessage = nil
    }
}
