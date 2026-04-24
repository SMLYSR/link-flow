import SwiftUI

internal struct RuleCardView: View {
    internal let rule: RoutingRule
    internal let isSelected: Bool
    internal let showsDragHandle: Bool
    internal let onToggleEnabled: (Bool) -> Void

    private var viewModel: RuleCardViewModel {
        RuleCardViewModel(rule: rule)
    }

    internal var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingLG) {
            HStack(alignment: .top, spacing: 14) {
                RoundedRectangle(cornerRadius: DesignTokens.spacingXS)
                    .fill(rule.isEnabled ? Color.accentColor : Color.secondary.opacity(0.45))
                    .frame(width: DesignTokens.spacingXS)
                    .frame(maxHeight: .infinity)

                VStack(alignment: .leading, spacing: 14) {
                    headerRow
                    detailsRow
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(backgroundShape.fill(backgroundColor))
        .overlay(
            backgroundShape
                .stroke(borderColor, lineWidth: DesignTokens.borderWidth)
        )
        .shadow(color: Color.black.opacity(rule.isEnabled ? 0.06 : 0.03), radius: 12, y: 6)
        .animation(DesignTokens.animationDefault, value: isSelected)
        .animation(DesignTokens.animationDefault, value: rule.isEnabled)
    }

    internal init(
        rule: RoutingRule,
        isSelected: Bool = false,
        showsDragHandle: Bool = false,
        onToggleEnabled: @escaping (Bool) -> Void
    ) {
        self.rule = rule
        self.isSelected = isSelected
        self.showsDragHandle = showsDragHandle
        self.onToggleEnabled = onToggleEnabled
    }
}

private extension RuleCardView {
    var headerRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingMD) {
            if showsDragHandle {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .help("拖拽调整规则优先级")
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(viewModel.title)
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)

                HStack(spacing: DesignTokens.spacingSM) {
                    capsuleLabel(
                        text: viewModel.matchModeLabel,
                        systemImage: "line.3.horizontal.decrease.circle"
                    )
                    capsuleLabel(
                        text: viewModel.priorityText,
                        systemImage: "number"
                    )
                    capsuleLabel(
                        text: viewModel.statusText,
                        systemImage: viewModel.statusSymbolName
                    )
                }
            }

            Spacer(minLength: DesignTokens.spacingMD)

            Toggle(
                isOn: Binding(
                    get: { rule.isEnabled },
                    set: onToggleEnabled
                )
            ) {
                Text("启用")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
            }
            .toggleStyle(.switch)
            .labelsHidden()
            .help(rule.isEnabled ? "停用这条规则" : "启用这条规则")
        }
    }

    var detailsRow: some View {
        VStack(alignment: .leading, spacing: 10) {
            metadataRow(
                title: "匹配",
                value: viewModel.patternText,
                systemImage: "link"
            )
            metadataRow(
                title: "目标",
                value: viewModel.targetText,
                systemImage: "safari"
            )
        }
    }

    func capsuleLabel(text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.system(.caption, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, DesignTokens.spacingSM)
            .padding(.vertical, 5)
            .background(
                Capsule()
                    .fill(Color.linkFlowCardBackground)
            )
    }

    func metadataRow(title: String, value: String, systemImage: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)
                .frame(width: 54, alignment: .leading)

            Text(value)
                .font(
                    title == "匹配"
                        ? .system(.callout, design: .monospaced)
                        : .system(.callout, design: .rounded)
                )
                .foregroundStyle(.primary)
                .lineLimit(1)
                .textSelection(.enabled)
        }
    }

    var backgroundShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG, style: .continuous)
    }

    var backgroundColor: Color {
        if isSelected {
            return Color.accentColor.opacity(rule.isEnabled ? 0.1 : 0.06)
        }

        return rule.isEnabled
            ? Color.linkFlowCardBackground
            : Color.linkFlowWindowBackground
    }

    var borderColor: Color {
        if isSelected {
            return Color.accentColor.opacity(0.42)
        }

        return rule.isEnabled
            ? Color.accentColor.opacity(0.16)
            : Color.linkFlowCardBorder
    }
}
