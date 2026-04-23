import SwiftUI

@main
internal struct LinkFlowApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self)
    private var appDelegate

    internal var body: some Scene {
        MenuBarExtra {
            Text("LinkFlow")
                .font(.system(.headline, design: .rounded))
                .padding(16)
                .frame(minWidth: 220)
        } label: {
            Image(systemName: "link")
                .accessibilityLabel("LinkFlow")
        }
        .menuBarExtraStyle(.window)
    }
}
