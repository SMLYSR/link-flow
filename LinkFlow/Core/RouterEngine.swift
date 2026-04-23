import Foundation

/// 基于规则优先级的 URL 路由匹配引擎
internal final class RouterEngine {
    internal struct RouteResult: Hashable {
        internal let matchedRule: RoutingRule?
        internal let targetBrowserId: String
        internal let targetProfileId: String?
        internal let isFallback: Bool
    }

    private struct CompiledRule {
        let rule: RoutingRule
        let compiledRegex: Regex<AnyRegexOutput>?
    }

    private var compiledRules: [CompiledRule]
    private var fallback: FallbackConfig
    private var isInterceptionEnabled: Bool

    internal init(configuration: AppConfiguration) {
        self.compiledRules = RouterEngine.compileRules(configuration.rules)
        self.fallback = configuration.fallback
        self.isInterceptionEnabled = configuration.isInterceptionEnabled
    }

    internal func update(configuration: AppConfiguration) {
        compiledRules = RouterEngine.compileRules(configuration.rules)
        fallback = configuration.fallback
        isInterceptionEnabled = configuration.isInterceptionEnabled
    }

    internal func route(_ rawURLString: String) -> RouteResult {
        guard isInterceptionEnabled else {
            return fallbackResult()
        }

        let candidate = rawURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard URLParser.parse(candidate) != nil else {
            return fallbackResult()
        }

        for compiledRule in compiledRules where compiledRule.rule.isEnabled {
            guard matches(compiledRule, candidate: candidate) else {
                continue
            }

            return RouteResult(
                matchedRule: compiledRule.rule,
                targetBrowserId: compiledRule.rule.targetBrowserId,
                targetProfileId: compiledRule.rule.targetProfileId,
                isFallback: false
            )
        }

        return fallbackResult()
    }

    private static func compileRules(_ rules: [RoutingRule]) -> [CompiledRule] {
        rules
            .sorted { lhs, rhs in
                lhs.priority < rhs.priority
            }
            .map { rule in
                CompiledRule(
                    rule: rule,
                    compiledRegex: compileRegexIfNeeded(for: rule)
                )
            }
    }

    private static func compileRegexIfNeeded(
        for rule: RoutingRule
    ) -> Regex<AnyRegexOutput>? {
        guard rule.matchMode == .regex else {
            return nil
        }

        return try? Regex(rule.pattern)
    }

    private func matches(_ compiledRule: CompiledRule, candidate: String) -> Bool {
        switch compiledRule.rule.matchMode {
        case .prefix:
            return candidate.hasPrefix(compiledRule.rule.pattern)
        case .regex:
            guard let regex = compiledRule.compiledRegex else {
                return false
            }

            return (try? regex.firstMatch(in: candidate)) != nil
        }
    }

    private func fallbackResult() -> RouteResult {
        RouteResult(
            matchedRule: nil,
            targetBrowserId: fallback.fallbackBrowserId,
            targetProfileId: fallback.fallbackProfileId,
            isFallback: true
        )
    }
}
