import SwiftUI

internal struct SettingsWindowRootView: View {
    @ObservedObject var appDelegate: AppDelegate

    internal var body: some View {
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
