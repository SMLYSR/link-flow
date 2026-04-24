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
            SettingsWindowContainer(appDelegate: appDelegate)
        }
    }
}

private struct SettingsWindowContainer: View {
    @ObservedObject var appDelegate: AppDelegate

    var body: some View {
        SettingsWindow(
            configuration: appDelegate.currentConfiguration,
            aboutAppInfo: appDelegate.aboutAppInfo,
            defaultBrowserResolution: appDelegate.defaultBrowserResolution,
            fallbackResolution: appDelegate.fallbackResolution,
            launchAtLoginResolution: appDelegate.launchAtLoginResolution,
            availableBrowsers: appDelegate.availableBrowsers,
            onToggleRuleEnabled: appDelegate.setRuleEnabled(_:isEnabled:),
            onReorderRules: appDelegate.setRuleOrder(_:),
            onSaveRule: appDelegate.saveRule(_:completion:),
            onSaveGroup: appDelegate.saveGroup(_:completion:),
            onDeleteGroup: appDelegate.deleteGroup(_:completion:),
            onSaveGeneralSettings: appDelegate.saveGeneralSettings(_:completion:),
            onRefreshGeneralSettingsStatus: appDelegate.refreshGeneralSettingsStatus,
            onOpenDefaultBrowserGuide: appDelegate.openDefaultBrowserGuide,
            onSetLaunchAtLoginEnabled: appDelegate.setLaunchAtLoginEnabled(_:completion:),
            onOpenLaunchAtLoginSystemSettings: appDelegate.openLaunchAtLoginSystemSettings
        )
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
        NSApp.activate(ignoringOtherApps: true)
        NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
    }

    private func quitApplication() {
        NSApplication.shared.terminate(nil)
    }
}
