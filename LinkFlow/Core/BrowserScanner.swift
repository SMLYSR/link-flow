import AppKit
import CoreServices
import Foundation

/// 使用 Launch Services 交集过滤探测系统浏览器
internal final class BrowserScanner {
    internal enum IconLoadingMode {
        case eager
        case deferred
    }

    internal struct ApplicationMetadata: Hashable {
        internal let bundleId: String
        internal let name: String
        internal let iconData: Data?
    }

    private enum ProfileCapableBrowserId {
        static let chrome = "com.google.Chrome"
        static let edge = "com.microsoft.edgemac"
        static let brave = "com.brave.Browser"
    }

    private let discovery: BrowserApplicationDiscovering
    private let metadataProvider: BrowserApplicationMetadataProviding
    private let profileParser: BrowserProfileParsing
    private let excludedBundleId: String

    internal init(
        discovery: BrowserApplicationDiscovering = LSBrowserDiscovery(),
        metadataProvider: BrowserApplicationMetadataProviding = BundleBrowserApplicationMetadataProvider(),
        profileParser: BrowserProfileParsing = ProfileParser(),
        excludedBundleId: String = Bundle.main.bundleIdentifier ?? "com.linkflow.app"
    ) {
        self.discovery = discovery
        self.metadataProvider = metadataProvider
        self.profileParser = profileParser
        self.excludedBundleId = excludedBundleId
    }

    internal func scanInstalledBrowsers(
        iconLoadingMode: IconLoadingMode = .eager
    ) -> [DetectedBrowser] {
        let htmlApplicationKeys = Set(
            discovery.applicationURLsSupportingHTMLDocuments().map {
                Self.applicationKey(for: $0)
            }
        )
        var seenBundleIds = Set<String>()

        return discovery.applicationURLsSupportingHTTPS().compactMap { appURL in
            guard htmlApplicationKeys.contains(Self.applicationKey(for: appURL)),
                  let metadata = metadataProvider.metadata(for: appURL),
                  metadata.bundleId != excludedBundleId,
                  seenBundleIds.insert(metadata.bundleId).inserted else {
                return nil
            }

            return DetectedBrowser(
                id: metadata.bundleId,
                name: metadata.name,
                path: appURL,
                icon: iconLoadingMode == .eager ? metadata.iconData : nil,
                profiles: profiles(for: metadata.bundleId)
            )
        }
    }

    internal func browser(for bundleId: String) -> DetectedBrowser? {
        scanInstalledBrowsers(iconLoadingMode: .deferred).first { $0.id == bundleId }
    }

    private static func applicationKey(for appURL: URL) -> String {
        appURL.standardizedFileURL.path
    }

    private func profiles(for browserId: String) -> [BrowserProfile] {
        guard isChromiumProfileCapable(browserId: browserId) else {
            return []
        }

        return profileParser.profiles(for: browserId)
    }

    private func isChromiumProfileCapable(browserId: String) -> Bool {
        [
            ProfileCapableBrowserId.chrome,
            ProfileCapableBrowserId.edge,
            ProfileCapableBrowserId.brave
        ].contains(browserId)
    }
}

internal protocol BrowserApplicationDiscovering {
    func applicationURLsSupportingHTTPS() -> [URL]
    func applicationURLsSupportingHTMLDocuments() -> [URL]
}

internal protocol BrowserApplicationMetadataProviding {
    func metadata(for appURL: URL) -> BrowserScanner.ApplicationMetadata?
}

internal protocol BrowserProfileParsing {
    func profiles(for browserId: String) -> [BrowserProfile]
}

internal struct LSBrowserDiscovery: BrowserApplicationDiscovering {
    private let httpsProbeURL = URL(string: "https://example.com")!
    private let htmlProbeURL = FileManager.default.temporaryDirectory
        .appendingPathComponent("linkflow-browser-scan.html")

    internal func applicationURLsSupportingHTTPS() -> [URL] {
        applicationURLs(for: httpsProbeURL)
    }

    internal func applicationURLsSupportingHTMLDocuments() -> [URL] {
        ensureHTMLProbeExists()
        return applicationURLs(for: htmlProbeURL)
    }

    private func applicationURLs(for url: URL) -> [URL] {
        guard let applications = LSCopyApplicationURLsForURL(
            url as CFURL,
            .viewer
        )?.takeRetainedValue() as? [URL] else {
            return []
        }

        return applications
    }

    private func ensureHTMLProbeExists() {
        guard FileManager.default.fileExists(atPath: htmlProbeURL.path) == false else {
            return
        }

        let contents = Data("<!doctype html>".utf8)
        try? contents.write(to: htmlProbeURL, options: .atomic)
    }
}

internal struct BundleBrowserApplicationMetadataProvider: BrowserApplicationMetadataProviding {
    internal func metadata(for appURL: URL) -> BrowserScanner.ApplicationMetadata? {
        guard let bundle = Bundle(url: appURL),
              let bundleId = bundle.bundleIdentifier else {
            return nil
        }

        return BrowserScanner.ApplicationMetadata(
            bundleId: bundleId,
            name: displayName(for: bundle, appURL: appURL),
            iconData: iconData(for: appURL)
        )
    }

    private func displayName(for bundle: Bundle, appURL: URL) -> String {
        if let localizedName = bundle.localizedInfoDictionary?["CFBundleDisplayName"]
            as? String {
            return localizedName
        }

        if let localizedName = bundle.localizedInfoDictionary?["CFBundleName"]
            as? String {
            return localizedName
        }

        if let displayName = bundle.infoDictionary?["CFBundleDisplayName"] as? String {
            return displayName
        }

        if let bundleName = bundle.infoDictionary?["CFBundleName"] as? String {
            return bundleName
        }

        return appURL.deletingPathExtension().lastPathComponent
    }

    private func iconData(for appURL: URL) -> Data? {
        let image = NSWorkspace.shared.icon(forFile: appURL.path)
        guard let tiffData = image.tiffRepresentation,
              let representation = NSBitmapImageRep(data: tiffData) else {
            return nil
        }

        return representation.representation(using: .png, properties: [:])
    }
}
