import AppKit
import Foundation

internal protocol InstalledBrowserResolving {
    func browser(for bundleId: String) -> DetectedBrowser?
}

internal struct WorkspaceInstalledBrowserResolver: InstalledBrowserResolving {
    private enum ProfileCapableBrowserId {
        static let chrome = "com.google.Chrome"
        static let edge = "com.microsoft.edgemac"
        static let brave = "com.brave.Browser"
    }

    private let workspace: BundleIdentifierApplicationResolving
    private let metadataProvider: BrowserApplicationMetadataProviding
    private let profileParser: BrowserProfileParsing

    internal init(
        workspace: BundleIdentifierApplicationResolving = NSWorkspace.shared,
        metadataProvider: BrowserApplicationMetadataProviding = BundleBrowserApplicationMetadataProvider(),
        profileParser: BrowserProfileParsing = ProfileParser()
    ) {
        self.workspace = workspace
        self.metadataProvider = metadataProvider
        self.profileParser = profileParser
    }

    internal func browser(for bundleId: String) -> DetectedBrowser? {
        guard let appURL = workspace.applicationURL(forBundleIdentifier: bundleId),
              let metadata = metadataProvider.metadata(for: appURL),
              metadata.bundleId == bundleId else {
            return nil
        }

        return DetectedBrowser(
            id: metadata.bundleId,
            name: metadata.name,
            path: appURL,
            profiles: profiles(for: bundleId)
        )
    }

    private func profiles(for browserId: String) -> [BrowserProfile] {
        [
            ProfileCapableBrowserId.chrome,
            ProfileCapableBrowserId.edge,
            ProfileCapableBrowserId.brave
        ].contains(browserId) ? profileParser.profiles(for: browserId) : []
    }
}

internal protocol BundleIdentifierApplicationResolving {
    func applicationURL(forBundleIdentifier bundleId: String) -> URL?
}

extension NSWorkspace: BundleIdentifierApplicationResolving {
    internal func applicationURL(forBundleIdentifier bundleId: String) -> URL? {
        urlForApplication(withBundleIdentifier: bundleId)
    }
}
