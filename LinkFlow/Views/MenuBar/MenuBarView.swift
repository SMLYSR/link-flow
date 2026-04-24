import SwiftUI

internal struct MenuBarView: View {
    internal let configuration: AppConfiguration
    internal let recentURLs: [RecentURL]
    internal let onToggleInterception: (Bool) -> Void
    internal let onReopenRecent: (RecentURL) -> Void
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
        VStack(alignment: .leading, spacing: 14) {
            header
            Divider()
            recentSection
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 360)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("LinkFlow")
                    .font(.system(.title3, design: .rounded))
                    .fontWeight(.semibold)
                Text("系统级 URL 编排器")
                    .font(.system(.caption, design: .rounded))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            Toggle("拦截", isOn: toggleBinding)
                .toggleStyle(.switch)
                .font(.system(.subheadline, design: .rounded))
                .fontWeight(.medium)
                .help(configuration.isInterceptionEnabled ? "关闭链接拦截" : "开启链接拦截")
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("最近拦截")
                .font(.system(.headline, design: .rounded))
                .fontWeight(.semibold)

            if displayedRecentURLs.isEmpty {
                Text("还没有最近拦截记录")
                    .font(.system(.subheadline, design: .rounded))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(displayedRecentURLs.enumerated()), id: \.element.id) { index, recentURL in
                        RecentURLRow(recentURL: recentURL) {
                            onReopenRecent(recentURL)
                        }

                        if index < displayedRecentURLs.count - 1 {
                            Divider()
                                .padding(.leading, 12)
                        }
                    }
                }
                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                )
            }
        }
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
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
