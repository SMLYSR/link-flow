import Foundation

internal struct SettingsNavigationState {
    internal let configuration: AppConfiguration
    internal let selection: SettingsSidebarSelection?

    internal var displayedRules: [RoutingRule] {
        let rules = configuration.rules.sorted { lhs, rhs in
            lhs.priority < rhs.priority
        }

        switch selection {
        case .allRules, nil:
            return rules
        case let .group(groupID):
            guard let group = selectedGroup(id: groupID) else {
                return []
            }

            let ruleIDs = Set(group.ruleIds)
            return rules.filter { ruleIDs.contains($0.id) }
        case .general, .about:
            return []
        }
    }

    internal var navigationTitle: String {
        switch selection {
        case .allRules, nil:
            return "全部规则"
        case let .group(groupID):
            return selectedGroup(id: groupID)?.name ?? "自定义分组"
        case .general:
            return "通用设置"
        case .about:
            return "关于"
        }
    }

    internal var summarySubtitle: String {
        switch selection {
        case let .group(groupID):
            return selectedGroup(id: groupID)?.ruleIds.isEmpty == false ? "此分组中的规则" : "这个分组里还没有规则"
        case .general:
            return "系统级行为与兜底策略"
        case .about:
            return "应用名、版本与产品简介"
        case .allRules, nil:
            return "按优先级排序"
        }
    }

    internal var detailTitle: String {
        switch selection {
        case let .group(groupID):
            return selectedGroup(id: groupID)?.name ?? "自定义分组"
        case .general:
            return "通用设置"
        case .about:
            return "关于 LinkFlow"
        case .allRules, nil:
            return "规则详情"
        }
    }

    internal var detailSubtitle: String {
        switch selection {
        case let .group(groupID):
            return selectedGroup(id: groupID)?.ruleIds.isEmpty == false ? "分组导航已生效" : "等待后续规则分组功能接入"
        case .general:
            return "默认浏览器、Fallback 与登录项"
        case .about:
            return "应用图标、版本与产品简介"
        case .allRules, nil:
            return "选择规则后显示详情"
        }
    }

    internal var emptyStateTitle: String {
        switch selection {
        case let .group(groupID):
            return selectedGroup(id: groupID)?.ruleIds.isEmpty == false ? "暂无可显示规则" : "分组暂时为空"
        case .general:
            return "暂无可展示内容"
        case .about:
            return "关于 LinkFlow"
        case .allRules, nil:
            return "暂无规则"
        }
    }

    internal var emptyStateMessage: String {
        switch selection {
        case let .group(groupID):
            return selectedGroup(id: groupID)?.ruleIds.isEmpty == false
                ? "这个分组中的规则将在后续规则列表步骤里展示。"
                : "你已经可以从侧边栏切换到这个分组，规则内容会在后续步骤接入。"
        case .general:
            return "如果这里是空白，通常意味着当前没有可用浏览器可供选择。"
        case .about:
            return "详情区会显示应用图标、版本号和产品简介。"
        case .allRules, nil:
            return "规则列表会在后续步骤接入。"
        }
    }

    internal var emptyStateSymbolName: String {
        switch selection {
        case .general:
            return "slider.horizontal.3"
        case .about:
            return "info.circle"
        case let .group(groupID):
            return selectedGroup(id: groupID)?.icon ?? "folder"
        case .allRules, nil:
            return "point.topleft.down.curvedto.point.bottomright.up"
        }
    }

    private func selectedGroup(id: RuleGroup.ID) -> RuleGroup? {
        configuration.ruleGroups.first { $0.id == id }
    }
}
