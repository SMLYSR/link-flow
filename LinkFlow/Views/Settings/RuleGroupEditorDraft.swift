import Foundation

internal struct RuleGroupEditorDraft: Equatable {
    internal struct SaveResult: Equatable {
        internal let groupID: RuleGroup.ID
        internal let configuration: AppConfiguration
    }

    internal struct DeleteResult: Equatable {
        internal let deletedGroupID: RuleGroup.ID
        internal let configuration: AppConfiguration
    }

    internal let groupID: RuleGroup.ID?
    internal var name: String
    internal var icon: String

    internal init(
        groupID: RuleGroup.ID? = nil,
        name: String,
        icon: String = "folder"
    ) {
        self.groupID = groupID
        self.name = name
        self.icon = icon
    }

    internal static func makeDraft(for group: RuleGroup? = nil) -> RuleGroupEditorDraft {
        RuleGroupEditorDraft(
            groupID: group?.id,
            name: group?.name ?? "",
            icon: group?.icon ?? "folder"
        )
    }

    internal var isSaveEnabled: Bool {
        !trimmedName.isEmpty
    }

    internal var normalizedIcon: String {
        let trimmedIcon = icon.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmedIcon.isEmpty ? "folder" : trimmedIcon
    }

    internal func applying(to configuration: AppConfiguration) -> SaveResult {
        var updatedConfiguration = configuration
        let savedGroupID = groupID ?? UUID()

        let savedGroup = RuleGroup(
            id: savedGroupID,
            name: trimmedName,
            ruleIds: existingRuleIDs(in: configuration, for: savedGroupID),
            icon: normalizedIcon
        )

        if let index = updatedConfiguration.ruleGroups.firstIndex(where: { $0.id == savedGroupID }) {
            updatedConfiguration.ruleGroups[index] = savedGroup
        } else {
            updatedConfiguration.ruleGroups.append(savedGroup)
        }

        return SaveResult(groupID: savedGroupID, configuration: updatedConfiguration)
    }

    internal func deleting(from configuration: AppConfiguration) -> DeleteResult? {
        guard let groupID else {
            return nil
        }

        var updatedConfiguration = configuration
        updatedConfiguration.ruleGroups.removeAll { $0.id == groupID }
        return DeleteResult(deletedGroupID: groupID, configuration: updatedConfiguration)
    }
}

private extension RuleGroupEditorDraft {
    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    func existingRuleIDs(
        in configuration: AppConfiguration,
        for groupID: RuleGroup.ID
    ) -> [RoutingRule.ID] {
        configuration.ruleGroups.first(where: { $0.id == groupID })?.ruleIds ?? []
    }
}
