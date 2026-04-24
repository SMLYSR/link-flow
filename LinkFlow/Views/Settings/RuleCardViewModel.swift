import Foundation

internal struct RuleCardViewModel: Equatable {
    internal let rule: RoutingRule

    internal var title: String {
        rule.name
    }

    internal var matchModeLabel: String {
        switch rule.matchMode {
        case .prefix:
            return "前缀"
        case .regex:
            return "正则"
        }
    }

    internal var patternText: String {
        rule.pattern
    }

    internal var targetText: String {
        guard let profile = rule.targetProfileId, !profile.isEmpty else {
            return browserName
        }

        return "\(browserName) (\(profile))"
    }

    internal var browserName: String {
        switch rule.targetBrowserId {
        case "com.apple.Safari":
            return "Safari"
        case "com.google.Chrome":
            return "Chrome"
        case "com.microsoft.edgemac":
            return "Edge"
        case "com.brave.Browser":
            return "Brave"
        case "company.thebrowser.Browser":
            return "Arc"
        default:
            let components = rule.targetBrowserId.split(separator: ".")
            if let lastComponent = components.last, !lastComponent.isEmpty {
                return lastComponent.replacingOccurrences(of: "-", with: " ")
            }

            return rule.targetBrowserId
        }
    }

    internal var statusText: String {
        rule.isEnabled ? "已启用" : "已停用"
    }

    internal var statusSymbolName: String {
        rule.isEnabled ? "bolt.fill" : "pause.circle.fill"
    }

    internal var priorityText: String {
        "#\(rule.priority)"
    }
}
