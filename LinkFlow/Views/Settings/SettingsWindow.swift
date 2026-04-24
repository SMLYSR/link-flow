import SwiftUI

internal struct SettingsWindow: View {
    internal let configuration: AppConfiguration

    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var selection: SettingsWindowSection? = .allRules

    internal var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            List(selection: $selection) {
                Section("规则") {
                    navigationRow(.allRules)
                    navigationRow(.development)
                    navigationRow(.social)
                    navigationRow(.finance)
                }

                Section {
                    navigationRow(.general)
                    navigationRow(.about)
                }
            }
            .listStyle(.sidebar)
            .navigationTitle("LinkFlow")
            .navigationSplitViewColumnWidth(min: 180, ideal: 220, max: 260)
        } content: {
            ruleSummary
                .navigationTitle(selection?.title ?? SettingsWindowSection.allRules.title)
                .navigationSplitViewColumnWidth(min: 280, ideal: 360, max: 460)
        } detail: {
            detailPane
                .navigationTitle("详情")
        }
        .frame(minWidth: 860, idealWidth: 980, minHeight: 560, idealHeight: 640)
    }

    private func navigationRow(_ section: SettingsWindowSection) -> some View {
        Label(section.title, systemImage: section.systemImageName)
            .tag(section)
    }

    private var ruleSummary: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(selection?.title ?? SettingsWindowSection.allRules.title)
                        .font(.system(.title2, design: .rounded))
                        .fontWeight(.semibold)
                    Text(summarySubtitle)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 16)

                Text("\(displayedRules.count)")
                    .font(.system(.title3, design: .rounded))
                    .fontWeight(.semibold)
                    .foregroundStyle(.secondary)
            }

            Divider()

            if displayedRules.isEmpty {
                emptyRulesState
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(displayedRules) { rule in
                            ruleRow(rule)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private var detailPane: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text(detailTitle)
                    .font(.system(.title2, design: .rounded))
                    .fontWeight(.semibold)
                Text(detailSubtitle)
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                detailMetric(
                    title: "全局拦截",
                    value: configuration.isInterceptionEnabled ? "开启" : "暂停",
                    systemImageName: configuration.isInterceptionEnabled ? "bolt.fill" : "pause.circle"
                )
                detailMetric(
                    title: "兜底浏览器",
                    value: configuration.fallback.fallbackBrowserId,
                    systemImageName: "safari"
                )
                detailMetric(
                    title: "最近记录",
                    value: "\(configuration.recentURLs.count)",
                    systemImageName: "clock.arrow.circlepath"
                )
            }

            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var displayedRules: [RoutingRule] {
        let rules = configuration.rules.sorted { lhs, rhs in
            lhs.priority < rhs.priority
        }

        guard let selection else {
            return rules
        }

        switch selection {
        case .allRules:
            return rules
        case .development, .social, .finance:
            return []
        case .general, .about:
            return []
        }
    }

    private var emptyRulesState: some View {
        VStack(spacing: 12) {
            Image(systemName: "point.topleft.down.curvedto.point.bottomright.up")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(.secondary)

            Text("暂无规则")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)

            Text("规则列表会在后续步骤接入。")
                .font(.system(.subheadline, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var summarySubtitle: String {
        switch selection {
        case .general:
            return "通用设置"
        case .about:
            return "应用信息"
        default:
            return "按优先级排序"
        }
    }

    private var detailTitle: String {
        switch selection {
        case .general:
            return "通用设置"
        case .about:
            return "关于 LinkFlow"
        default:
            return "规则详情"
        }
    }

    private var detailSubtitle: String {
        switch selection {
        case .general:
            return "当前配置状态"
        case .about:
            return "版本与运行信息"
        default:
            return "选择规则后显示详情"
        }
    }

    private func ruleRow(_ rule: RoutingRule) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: rule.isEnabled ? "checkmark.circle.fill" : "pause.circle")
                    .foregroundStyle(rule.isEnabled ? Color.accentColor : Color.secondary)

                Text(rule.name)
                    .font(.system(.headline, design: .rounded))
                    .lineLimit(1)

                Spacer(minLength: 12)

                Text(rule.matchMode.rawValue)
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Text(rule.pattern)
                .font(.system(.callout, design: .monospaced))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(rule.targetBrowserId)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.secondary.opacity(0.16), lineWidth: 1)
        )
    }

    private func detailMetric(title: String, value: String, systemImageName: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: systemImageName)
                .frame(width: 20)
                .foregroundStyle(Color.accentColor)

            Text(title)
                .font(.system(.body, design: .rounded))

            Spacer(minLength: 12)

            Text(value)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(12)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}

private enum SettingsWindowSection: Hashable {
    case allRules
    case development
    case social
    case finance
    case general
    case about

    var title: String {
        switch self {
        case .allRules:
            return "全部规则"
        case .development:
            return "开发"
        case .social:
            return "社交"
        case .finance:
            return "金融"
        case .general:
            return "通用设置"
        case .about:
            return "关于"
        }
    }

    var systemImageName: String {
        switch self {
        case .allRules:
            return "list.bullet.rectangle"
        case .development:
            return "hammer"
        case .social:
            return "bubble.left.and.bubble.right"
        case .finance:
            return "creditcard"
        case .general:
            return "gearshape"
        case .about:
            return "info.circle"
        }
    }

}
