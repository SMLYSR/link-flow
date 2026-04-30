import SwiftUI

internal struct DefaultBrowserGuide: View {
    internal let resolution: DefaultBrowserManager.Resolution?
    internal let currentDefaultBrowserName: String?
    internal let onOpenGuide: () -> Void
    internal let onRefresh: () -> Void

    internal var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
            HStack(alignment: .top, spacing: DesignTokens.spacingMD) {
                guideIcon

                VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
                    Text(title)
                        .font(.system(.headline, design: .rounded))
                        .fontWeight(.semibold)
                    Text(message)
                        .font(.system(.subheadline, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let currentDefaultBrowserName {
                Label("当前系统默认浏览器：\(currentDefaultBrowserName)", systemImage: "arrow.right.circle")
                    .font(.system(.footnote, design: .rounded))
                    .linkFlowMonochromeSymbol(.secondary)
            }

            HStack(spacing: DesignTokens.spacingSM) {
                Button {
                    onOpenGuide()
                } label: {
                    Label("设为默认浏览器", systemImage: "arrow.up.forward.app")
                }
                .buttonStyle(.borderedProminent)
                .symbolRenderingMode(.monochrome)

                Button {
                    onRefresh()
                } label: {
                    Label("刷新状态", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .symbolRenderingMode(.monochrome)
            }
        }
        .padding(DesignTokens.spacingLG)
        .frame(maxWidth: .infinity, alignment: .leading)
        .linkFlowPaperCard()
    }
}

private extension DefaultBrowserGuide {
    @ViewBuilder
    var guideIcon: some View {
        if let image = EmbeddedAppIconRenderer.makeImage(size: CGSize(width: 44, height: 44)) {
            Image(nsImage: image)
                .interpolation(.high)
                .frame(width: 44, height: 44)
                .shadow(color: Color.linkFlowPaperShadow.opacity(0.35), radius: 6, y: 2)
        } else {
            Image(systemName: "safari")
                .font(.system(size: 20, weight: .semibold))
                .linkFlowMonochromeSymbol(.accentColor)
                .frame(width: 28, height: 28)
                .background(
                    Circle()
                        .fill(Color.linkFlowAccentWash)
                )
        }
    }

    var title: String {
        switch resolution?.status {
        case .unableToDetermine:
            return "需要确认默认浏览器状态"
        case .currentDefault:
            return "LinkFlow 已是默认浏览器"
        case .notDefault, nil:
            return "将 LinkFlow 设为默认浏览器"
        }
    }

    var message: String {
        switch resolution?.status {
        case .unableToDetermine:
            return "当前无法自动确认系统默认浏览器。你可以打开系统设置手动检查，并把 LinkFlow 设为默认。"
        case .currentDefault:
            return "系统级链接已经会先进入 LinkFlow，再按你的路由规则分发。"
        case .notDefault, nil:
            return "只有先设为系统默认浏览器，外部 `http/https` 链接才会先进入 LinkFlow 的分发流程。"
        }
    }
}
