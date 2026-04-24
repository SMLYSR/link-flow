import SwiftUI

internal struct RecentURLRow: View {
    internal let recentURL: RecentURL
    internal let action: () -> Void

    private var displayURL: String {
        guard let components = URLComponents(string: recentURL.url) else {
            return recentURL.url
        }

        let host = components.host ?? recentURL.url
        let path = components.path
        let base = path.isEmpty ? host : "\(host)\(path)"

        guard let query = components.percentEncodedQuery, query.isEmpty == false else {
            return base
        }

        return "\(base)?…"
    }

    private var routeDescription: String {
        recentURL.matchedRuleName ?? "Fallback"
    }

    internal var body: some View {
        Button(action: action) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "arrowshape.turn.up.right")
                    .font(.system(size: 14, weight: .semibold))
                    .linkFlowMonochromeSymbol(.secondary)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 4) {
                    Text(displayURL)
                        .font(.system(.subheadline, design: .rounded))
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text("\(routeDescription) -> \(recentURL.targetBrowserName)")
                        .font(.system(.caption, design: .rounded))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(recentURL.timestamp, style: .time)
                    .font(.system(.caption2, design: .rounded))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .symbolRenderingMode(.monochrome)
        .help(recentURL.url)
    }
}
