import Foundation

/// 应用完整配置
internal struct AppConfiguration: Codable, Hashable {
    internal var rules: [RoutingRule]
    internal var fallback: FallbackConfig
    internal var ruleGroups: [RuleGroup]
    internal var isInterceptionEnabled: Bool
    internal var recentURLs: [RecentURL]

    internal init(
        rules: [RoutingRule] = [],
        fallback: FallbackConfig = FallbackConfig(),
        ruleGroups: [RuleGroup] = [],
        isInterceptionEnabled: Bool = true,
        recentURLs: [RecentURL] = []
    ) {
        self.rules = rules
        self.fallback = fallback
        self.ruleGroups = ruleGroups
        self.isInterceptionEnabled = isInterceptionEnabled
        self.recentURLs = recentURLs
    }
}
