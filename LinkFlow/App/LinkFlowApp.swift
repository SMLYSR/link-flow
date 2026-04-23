import SwiftUI

@main
internal struct LinkFlowApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self)
    private var appDelegate

    internal var body: some Scene {
        WindowGroup {
            Text("LinkFlow")
                .font(.system(.title, design: .rounded))
                .frame(minWidth: 360, minHeight: 220)
        }
    }
}
