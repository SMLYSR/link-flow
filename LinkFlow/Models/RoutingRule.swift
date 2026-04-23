import Foundation

/// URL 路由规则
internal struct RoutingRule: Identifiable, Codable, Hashable {
    internal enum MatchMode: String, Codable, CaseIterable, Hashable {
        case prefix
        case regex
    }

    internal let id: UUID
    internal var name: String
    internal var isEnabled: Bool
    internal var matchMode: MatchMode
    internal var pattern: String
    internal var targetBrowserId: String
    internal var targetProfileId: String?
    internal var priority: Int

    internal init(
        id: UUID = UUID(),
        name: String,
        isEnabled: Bool = true,
        matchMode: MatchMode,
        pattern: String,
        targetBrowserId: String,
        targetProfileId: String? = nil,
        priority: Int
    ) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
        self.matchMode = matchMode
        self.pattern = pattern
        self.targetBrowserId = targetBrowserId
        self.targetProfileId = targetProfileId
        self.priority = priority
    }
}
