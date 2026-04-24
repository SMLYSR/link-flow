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
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("设置…") {
                    appDelegate.showSettingsWindow()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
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

    private var currentDefaultBrowserName: String? {
        guard let currentDefaultBrowserURL = appDelegate.defaultBrowserResolution?.currentDefaultBrowserURL else {
            return nil
        }

        let browserName = currentDefaultBrowserURL
            .deletingPathExtension()
            .lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return browserName.isEmpty ? nil : browserName
    }

    private var recentURLs: [RecentURL] {
        Array(appDelegate.currentConfiguration.recentURLs.suffix(5).reversed())
    }

    var body: some View {
        MenuBarView(
            configuration: appDelegate.currentConfiguration,
            defaultBrowserResolution: appDelegate.defaultBrowserResolution,
            currentDefaultBrowserName: currentDefaultBrowserName,
            recentURLs: recentURLs,
            onToggleInterception: appDelegate.setInterceptionEnabled(_:),
            onReopenRecent: appDelegate.reopenRecentURL(_:),
            onRefreshDefaultBrowserStatus: appDelegate.refreshGeneralSettingsStatus,
            onOpenDefaultBrowserGuide: appDelegate.openDefaultBrowserGuide,
            onOpenSettings: openSettings,
            onQuit: quitApplication
        )
    }

    private func openSettings() {
        appDelegate.showSettingsWindow()
    }

    private func quitApplication() {
        NSApplication.shared.terminate(nil)
    }
}
