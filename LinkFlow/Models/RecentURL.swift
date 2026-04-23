import Foundation

/// 最近拦截记录
internal struct RecentURL: Identifiable, Codable, Hashable {
    internal let id: UUID
    internal var url: String
    internal var matchedRuleName: String?
    internal var targetBrowserName: String
    internal var timestamp: Date

    internal init(
        id: UUID = UUID(),
        url: String,
        matchedRuleName: String? = nil,
        targetBrowserName: String,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.url = url
        self.matchedRuleName = matchedRuleName
        self.targetBrowserName = targetBrowserName
        self.timestamp = timestamp
    }
}
