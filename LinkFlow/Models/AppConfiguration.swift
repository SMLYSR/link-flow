import Foundation

/// 应用完整配置
internal struct AppConfiguration: Codable, Hashable {
    internal static let defaultRecentURLLimit = 50

    internal var rules: [RoutingRule]
    internal var fallback: FallbackConfig
    internal var ruleGroups: [RuleGroup]
    internal var isInterceptionEnabled: Bool
    internal var recentURLLimit: Int
    internal var recentURLs: [RecentURL]

    internal init(
        rules: [RoutingRule] = [],
        fallback: FallbackConfig = FallbackConfig(),
        ruleGroups: [RuleGroup] = [],
        isInterceptionEnabled: Bool = true,
        recentURLLimit: Int = AppConfiguration.defaultRecentURLLimit,
        recentURLs: [RecentURL] = []
    ) {
        self.rules = rules
        self.fallback = fallback
        self.ruleGroups = ruleGroups
        self.isInterceptionEnabled = isInterceptionEnabled
        self.recentURLLimit = recentURLLimit
        self.recentURLs = recentURLs
    }
}

extension AppConfiguration {
    private enum CodingKeys: String, CodingKey {
        case rules
        case fallback
        case ruleGroups
        case isInterceptionEnabled
        case recentURLLimit
        case recentURLs
    }

    internal init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rules = try container.decodeIfPresent([RoutingRule].self, forKey: .rules) ?? []
        fallback = try container.decodeIfPresent(FallbackConfig.self, forKey: .fallback) ?? FallbackConfig()
        ruleGroups = try container.decodeIfPresent([RuleGroup].self, forKey: .ruleGroups) ?? []
        isInterceptionEnabled = try container.decodeIfPresent(Bool.self, forKey: .isInterceptionEnabled) ?? true
        recentURLLimit = try container.decodeIfPresent(Int.self, forKey: .recentURLLimit)
            ?? AppConfiguration.defaultRecentURLLimit
        recentURLs = try container.decodeIfPresent([RecentURL].self, forKey: .recentURLs) ?? []
    }
}
