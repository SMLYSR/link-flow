import SwiftUI

@main
internal struct LinkFlowApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self)
    private var appDelegate

    internal var body: some Scene {
        MenuBarExtra {
            MenuBarPopoverContainer(appDelegate: appDelegate)
        } label: {
            MenuBarIconContainer(appDelegate: appDelegate)
        }
        .menuBarExtraStyle(.window)

        Settings {
            Text("LinkFlow settings will land in p3-201.")
                .font(.system(.body, design: .rounded))
                .padding(24)
                .frame(minWidth: 360, minHeight: 180)
        }
    }
}

private struct MenuBarIconContainer: View {
    @ObservedObject var appDelegate: AppDelegate

    private var iconState: MenuBarIconState {
        MenuBarIconState.resolve(
            isInterceptionEnabled: appDelegate.currentConfiguration.isInterceptionEnabled,
            defaultBrowserResolution: appDelegate.defaultBrowserResolution,
            fallbackResolution: appDelegate.fallbackResolution
        )
    }

    var body: some View {
        MenuBarIconView(state: iconState)
    }
}

private struct MenuBarPopoverContainer: View {
    @ObservedObject var appDelegate: AppDelegate

    private var recentURLs: [RecentURL] {
        Array(appDelegate.currentConfiguration.recentURLs.suffix(5).reversed())
    }

    var body: some View {
        MenuBarView(
            configuration: appDelegate.currentConfiguration,
            recentURLs: recentURLs,
            onToggleInterception: appDelegate.setInterceptionEnabled(_:),
            onReopenRecent: appDelegate.reopenRecentURL(_:),
            onOpenSettings: openSettings,
            onQuit: quitApplication
        )
    }

    private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }

    private func quitApplication() {
        NSApplication.shared.terminate(nil)
    }
}
