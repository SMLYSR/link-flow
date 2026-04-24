import SwiftUI

internal enum MenuBarIconState: Hashable {
    case active
    case paused
    case attention

    internal static func resolve(
        isInterceptionEnabled: Bool,
        defaultBrowserResolution: DefaultBrowserManager.Resolution?,
        fallbackResolution: FallbackResolver.Resolution?
    ) -> MenuBarIconState {
        if defaultBrowserResolution?.requiresGuide == true
            || fallbackResolution?.requiresAttention == true {
            return .attention
        }

        return isInterceptionEnabled ? .active : .paused
    }

    internal var accessibilityLabel: String {
        switch self {
        case .active:
            return "LinkFlow active"
        case .paused:
            return "LinkFlow paused"
        case .attention:
            return "LinkFlow needs attention"
        }
    }

    fileprivate var symbolName: String {
        switch self {
        case .active, .attention:
            return "link.circle.fill"
        case .paused:
            return "link.circle"
        }
    }

    fileprivate var foregroundColor: Color {
        switch self {
        case .active:
            return .accentColor
        case .paused:
            return .secondary
        case .attention:
            return .primary
        }
    }
}

internal struct MenuBarIconView: View {
    internal let state: MenuBarIconState

    internal var body: some View {
        ZStack(alignment: .topTrailing) {
            Image(systemName: state.symbolName)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(state.foregroundColor)

            if state == .attention {
                Circle()
                    .fill(Color.red)
                    .frame(width: 6, height: 6)
                    .offset(x: 3, y: -3)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: 18, height: 18)
        .accessibilityLabel(state.accessibilityLabel)
    }
}
