import SwiftUI

internal struct MenuBarView: View {
    internal let configuration: AppConfiguration
    internal let defaultBrowserResolution: DefaultBrowserManager.Resolution?
    internal let currentDefaultBrowserName: String?
    internal let recentURLs: [RecentURL]
    internal let onToggleInterception: (Bool) -> Void
    internal let onReopenRecent: (RecentURL) -> Void
    internal let onRefreshDefaultBrowserStatus: () -> Void
    internal let onOpenDefaultBrowserGuide: () -> Void
    internal let onOpenSettings: () -> Void
    internal let onQuit: () -> Void

    private var toggleBinding: Binding<Bool> {
        Binding(
            get: { configuration.isInterceptionEnabled },
            set: onToggleInterception
        )
    }

    private var displayedRecentURLs: [RecentURL] {
        Array(
            recentURLs
                .sorted { $0.timestamp > $1.timestamp }
                .prefix(5)
        )
    }

    internal var body: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingLG) {
            header
            if defaultBrowserResolution?.requiresGuide != false {
                Divider()
                defaultBrowserGuideSection
            }
            Divider()
            recentSection
            Divider()
            footer
        }
        .padding(DesignTokens.spacingLG)
        .frame(width: 360)
        .background(Color.linkFlowWindowBackground)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: DesignTokens.spacingMD) {
            VStack(alignment: .leading, spacing: DesignTokens.spacingXS) {
                Text("LinkFlow")
                    .font(.system(.title3, design: .rounded))
                    .fontWeight(.semibold)
                Text("系统级 URL 编排器")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: DesignTokens.spacingMD)

            Toggle("拦截", isOn: toggleBinding)
                .toggleStyle(.switch)
                .font(.system(.subheadline, design: .rounded))
                .fontWeight(.medium)
                .help(configuration.isInterceptionEnabled ? "关闭链接拦截" : "开启链接拦截")
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingMD) {
            Text("最近拦截")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)

            if displayedRecentURLs.isEmpty {
                Text("还没有最近拦截记录")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, DesignTokens.spacingMD)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(displayedRecentURLs.enumerated()), id: \.element.id) { index, recentURL in
                        RecentURLRow(recentURL: recentURL) {
                            onReopenRecent(recentURL)
                        }

                        if index < displayedRecentURLs.count - 1 {
                            Divider()
                                .padding(.leading, DesignTokens.spacingMD)
                        }
                    }
                }
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG))
                .overlay(
                    RoundedRectangle(cornerRadius: DesignTokens.cornerRadiusLG)
                        .stroke(Color.linkFlowCardBorder, lineWidth: DesignTokens.borderWidth)
                )
            }
        }
    }

    private var defaultBrowserGuideSection: some View {
        DefaultBrowserGuide(
            resolution: defaultBrowserResolution,
            currentDefaultBrowserName: currentDefaultBrowserName,
            onOpenGuide: onOpenDefaultBrowserGuide,
            onRefresh: onRefreshDefaultBrowserStatus
        )
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: DesignTokens.spacingSM) {
            Button("打开配置…", action: onOpenSettings)
                .font(.system(.body, design: .rounded))
                .frame(maxWidth: .infinity, alignment: .leading)

            Button("退出 LinkFlow", role: .destructive, action: onQuit)
                .font(.system(.body, design: .rounded))
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.borderless)
    }
}
