import Foundation

internal struct RuleEditorDraft: Equatable {
    internal struct RegexValidation: Equatable {
        internal let isValid: Bool
        internal let message: String?

        internal static let valid = RegexValidation(isValid: true, message: nil)
    }

    internal struct TestURLFeedback: Equatable {
        internal let isMatch: Bool
        internal let message: String
    }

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
            !targetBrowserId.isEmpty &&
            regexValidation.isValid
    }

    internal var regexValidation: RegexValidation {
        guard matchMode == .regex else {
            return .valid
        }

        let trimmedPattern = pattern.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPattern.isEmpty else {
            return RegexValidation(
                isValid: false,
                message: "请输入正则表达式。"
            )
        }

        do {
            _ = try Regex(trimmedPattern)
            return .valid
        } catch {
            return RegexValidation(
                isValid: false,
                message: "正则语法无效，请检查括号、转义和字符类。"
            )
        }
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

    internal func testURLFeedback(for testURL: String) -> TestURLFeedback? {
        let trimmedURL = testURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedURL.isEmpty else {
            return nil
        }

        switch matchMode {
        case .prefix:
            let isMatch = trimmedURL.hasPrefix(pattern)
            return TestURLFeedback(
                isMatch: isMatch,
                message: isMatch ? "这个 URL 会命中当前前缀规则。" : "这个 URL 不会命中当前前缀规则。"
            )
        case .regex:
            guard regexValidation.isValid else {
                return TestURLFeedback(
                    isMatch: false,
                    message: "修复正则语法后才能测试匹配结果。"
                )
            }

            do {
                let regex = try Regex(pattern.trimmingCharacters(in: .whitespacesAndNewlines))
                let isMatch = trimmedURL.wholeMatch(of: regex) != nil ||
                    trimmedURL.firstMatch(of: regex) != nil
                return TestURLFeedback(
                    isMatch: isMatch,
                    message: isMatch ? "这个 URL 会命中当前正则规则。" : "这个 URL 不会命中当前正则规则。"
                )
            } catch {
                return TestURLFeedback(
                    isMatch: false,
                    message: "修复正则语法后才能测试匹配结果。"
                )
            }
        }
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
