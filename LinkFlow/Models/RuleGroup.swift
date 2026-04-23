import Foundation

/// 规则分组
internal struct RuleGroup: Identifiable, Codable, Hashable {
    internal let id: UUID
    internal var name: String
    internal var ruleIds: [UUID]
    internal var icon: String

    internal init(
        id: UUID = UUID(),
        name: String,
        ruleIds: [UUID] = [],
        icon: String
    ) {
        self.id = id
        self.name = name
        self.ruleIds = ruleIds
        self.icon = icon
    }
}
