import SwiftUI

internal extension Color {
    static var linkFlowWindowBackground: Color {
        Color(nsColor: .windowBackgroundColor)
    }

    static var linkFlowPanelBackground: Color {
        Color(nsColor: .textBackgroundColor)
    }

    static var linkFlowCardBackground: Color {
        Color(nsColor: .controlBackgroundColor)
    }

    static var linkFlowSeparator: Color {
        Color(nsColor: .separatorColor)
    }

    static var linkFlowCardBorder: Color {
        linkFlowSeparator.opacity(0.35)
    }
}
