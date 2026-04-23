import AppKit
import Foundation

/// MVP 阶段的硬编码浏览器白名单定位器
internal final class BrowserScanner {
    internal struct BrowserDefinition: Hashable {
        internal let bundleId: String
        internal let name: String
    }

    internal static let hardcodedDefinitions: [BrowserDefinition] = [
        BrowserDefinition(bundleId: "com.google.Chrome", name: "Google Chrome"),
        BrowserDefinition(bundleId: "com.microsoft.edgemac", name: "Microsoft Edge"),
        BrowserDefinition(bundleId: "com.brave.Browser", name: "Brave Browser"),
        BrowserDefinition(bundleId: FallbackConfig.safariBrowserId, name: "Safari"),
        BrowserDefinition(bundleId: "company.thebrowser.Browser", name: "Arc"),
        BrowserDefinition(bundleId: "org.mozilla.firefox", name: "Firefox")
    ]

    internal static var allowedBundleIds: [String] {
        hardcodedDefinitions.map(\.bundleId)
    }

    private let definitions: [BrowserDefinition]
    private let appLocator: BrowserAppLocating

    internal init(
        definitions: [BrowserDefinition] = BrowserScanner.hardcodedDefinitions,
        appLocator: BrowserAppLocating = NSWorkspace.shared
    ) {
        self.definitions = definitions
        self.appLocator = appLocator
    }

    internal func scanInstalledBrowsers() -> [DetectedBrowser] {
        definitions.compactMap { definition in
            browser(for: definition.bundleId)
        }
    }

    internal func browser(for bundleId: String) -> DetectedBrowser? {
        guard let definition = definitions.first(where: { $0.bundleId == bundleId }),
              let path = appLocator.applicationURL(for: definition.bundleId) else {
            return nil
        }

        return DetectedBrowser(
            id: definition.bundleId,
            name: definition.name,
            path: path
        )
    }
}

internal protocol BrowserAppLocating {
    func applicationURL(for bundleIdentifier: String) -> URL?
}

extension NSWorkspace: BrowserAppLocating {
    internal func applicationURL(for bundleIdentifier: String) -> URL? {
        urlForApplication(withBundleIdentifier: bundleIdentifier)
    }
}
