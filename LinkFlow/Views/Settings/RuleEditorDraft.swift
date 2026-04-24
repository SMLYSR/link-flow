import Foundation

internal struct RuleEditorDraft: Equatable {
    internal struct SaveResult: Equatable {
        internal let ruleID: RoutingRule.ID
        internal let configuration: AppConfiguration
    }

    internal let ruleID: RoutingRule.ID?
    internal var name: String
    internal var matchMode: RoutingRule.MatchMode
    internal var pattern: String
    internal var targetBrowserId: String
    internal var targetProfileId: String?
    internal var groupID: RuleGroup.ID?

    internal init(
        ruleID: RoutingRule.ID? = nil,
        name: String,
        matchMode: RoutingRule.MatchMode,
        pattern: String,
        targetBrowserId: String,
        targetProfileId: String? = nil,
        groupID: RuleGroup.ID? = nil
    ) {
        self.ruleID = ruleID
        self.name = name
        self.matchMode = matchMode
        self.pattern = pattern
        self.targetBrowserId = targetBrowserId
        self.targetProfileId = targetProfileId
        self.groupID = groupID
    }

    internal static func makeDraft(
        for rule: RoutingRule? = nil,
        configuration: AppConfiguration,
        preferredGroupID: RuleGroup.ID? = nil,
        availableBrowsers: [DetectedBrowser]
    ) -> RuleEditorDraft {
        let targetBrowserId = preferredBrowserID(
            existingRule: rule,
            configuration: configuration,
            availableBrowsers: availableBrowsers
        )
        let groupID = existingGroupID(
            for: rule?.id,
            groups: configuration.ruleGroups
        ) ?? preferredGroupID

        var draft = RuleEditorDraft(
            ruleID: rule?.id,
            name: rule?.name ?? "",
            matchMode: rule?.matchMode ?? .prefix,
            pattern: rule?.pattern ?? "",
            targetBrowserId: targetBrowserId,
            targetProfileId: rule?.targetProfileId,
            groupID: groupID
        )
        draft.reconcileSelection(availableBrowsers: availableBrowsers)
        return draft
    }

    internal var isSaveEnabled: Bool {
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !pattern.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
            !targetBrowserId.isEmpty
    }

    internal mutating func reconcileSelection(availableBrowsers: [DetectedBrowser]) {
        guard let browser = availableBrowsers.first(where: { $0.id == targetBrowserId }) else {
            targetProfileId = nil
            return
        }

        if browser.profiles.contains(where: { $0.id == targetProfileId }) == false {
            targetProfileId = nil
        }
    }

    internal func applying(to configuration: AppConfiguration) -> SaveResult {
        var updatedConfiguration = configuration
        let savedRuleID = ruleID ?? UUID()
        let existingPriority = configuration.rules.first(where: { $0.id == savedRuleID })?.priority
        let nextPriority = (configuration.rules.map(\.priority).max() ?? 0) + 1

        let savedRule = RoutingRule(
            id: savedRuleID,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            isEnabled: configuration.rules.first(where: { $0.id == savedRuleID })?.isEnabled ?? true,
            matchMode: matchMode,
            pattern: pattern.trimmingCharacters(in: .whitespacesAndNewlines),
            targetBrowserId: targetBrowserId,
            targetProfileId: normalizedProfileID,
            priority: existingPriority ?? nextPriority
        )

        if let index = updatedConfiguration.rules.firstIndex(where: { $0.id == savedRuleID }) {
            updatedConfiguration.rules[index] = savedRule
        } else {
            updatedConfiguration.rules.append(savedRule)
        }

        updatedConfiguration.ruleGroups = updatedConfiguration.ruleGroups.map { group in
            var updatedGroup = group
            updatedGroup.ruleIds.removeAll { $0 == savedRuleID }

            if updatedGroup.id == groupID {
                updatedGroup.ruleIds.append(savedRuleID)
            }

            return updatedGroup
        }

        return SaveResult(ruleID: savedRuleID, configuration: updatedConfiguration)
    }
}

private extension RuleEditorDraft {
    var normalizedProfileID: String? {
        guard let targetProfileId, !targetProfileId.isEmpty else {
            return nil
        }

        return targetProfileId
    }

    static func existingGroupID(
        for ruleID: RoutingRule.ID?,
        groups: [RuleGroup]
    ) -> RuleGroup.ID? {
        guard let ruleID else {
            return nil
        }

        return groups.first(where: { $0.ruleIds.contains(ruleID) })?.id
    }

    static func preferredBrowserID(
        existingRule: RoutingRule?,
        configuration: AppConfiguration,
        availableBrowsers: [DetectedBrowser]
    ) -> String {
        if let existingRule {
            return existingRule.targetBrowserId
        }

        if let firstAvailableBrowser = availableBrowsers.first {
            return firstAvailableBrowser.id
        }

        return configuration.fallback.fallbackBrowserId
    }
}
