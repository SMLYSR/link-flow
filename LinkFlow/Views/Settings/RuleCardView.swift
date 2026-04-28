import SwiftUI

internal struct RuleCardView: View {
    internal let rule: RoutingRule
    internal let isSelected: Bool
    internal let showsDragHandle: Bool
    internal let areControlsEnabled: Bool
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
        .linkFlowPaperCard(
            fillColor: backgroundColor,
            borderColor: borderColor,
            shadowColor: Color.linkFlowPaperShadow.opacity(rule.isEnabled ? 1 : 0.65)
        )
        .animation(DesignTokens.animationDefault, value: isSelected)
        .animation(DesignTokens.animationDefault, value: rule.isEnabled)
    }

    internal init(
        rule: RoutingRule,
        isSelected: Bool = false,
        showsDragHandle: Bool = false,
        areControlsEnabled: Bool = true,
        onToggleEnabled: @escaping (Bool) -> Void
    ) {
        self.rule = rule
        self.isSelected = isSelected
        self.showsDragHandle = showsDragHandle
        self.areControlsEnabled = areControlsEnabled
        self.onToggleEnabled = onToggleEnabled
    }
}

private extension RuleCardView {
    var headerRow: some View {
        HStack(alignment: .top, spacing: DesignTokens.spacingMD) {
            if showsDragHandle {
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 13, weight: .semibold))
                    .linkFlowMonochromeSymbol(Color.secondary.opacity(0.65))
                    .help("拖拽调整规则优先级")
            }

            VStack(alignment: .leading, spacing: 10) {
                Text(viewModel.title)
                    .font(.system(.headline, design: .rounded))
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                capsuleCluster
            }
            .frame(maxWidth: .infinity, alignment: .leading)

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
            .disabled(!areControlsEnabled)
            .help(rule.isEnabled ? "停用这条规则" : "启用这条规则")
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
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

    var capsuleCluster: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: DesignTokens.spacingSM) {
                capsuleItems
            }

            VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
                HStack(spacing: DesignTokens.spacingSM) {
                    capsuleLabel(
                        text: viewModel.matchModeLabel,
                        systemImage: "line.3.horizontal.decrease.circle"
                    )
                    capsuleLabel(
                        text: viewModel.priorityText,
                        systemImage: "number"
                    )
                }

                capsuleLabel(
                    text: viewModel.statusText,
                    systemImage: viewModel.statusSymbolName
                )
            }
        }
    }

    @ViewBuilder
    var capsuleItems: some View {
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

    func capsuleLabel(text: String, systemImage: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .linkFlowMonochromeSymbol(.secondary)

            Text(text)
                .font(.system(.caption, design: .rounded))
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
            .padding(.horizontal, DesignTokens.spacingSM)
            .padding(.vertical, 5)
            .fixedSize(horizontal: true, vertical: true)
            .layoutPriority(1)
            .background(
                Capsule()
                    .fill(Color.linkFlowCardBackground)
            )
    }

    func metadataRow(title: String, value: String, systemImage: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Label(title, systemImage: systemImage)
                .font(.system(.caption, design: .rounded))
                .linkFlowMonochromeSymbol(.secondary)
                .frame(width: 54, alignment: .leading)

            Text(value)
                .font(
                    title == "匹配"
                        ? .system(.callout, design: .monospaced)
                        : .system(.callout, design: .rounded)
                )
                .foregroundStyle(.primary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
    }

    var backgroundColor: Color {
        if isSelected {
            return Color.linkFlowAccentWash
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
