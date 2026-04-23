import AppKit
import Foundation

/// 检测 LinkFlow 是否仍是系统默认浏览器，并暴露后续引导 UI 所需状态。
internal final class DefaultBrowserManager {
    internal enum Status: String, Hashable {
        case currentDefault
        case notDefault
        case unableToDetermine
    }

    internal struct Resolution: Hashable {
        internal let status: Status
        internal let currentDefaultBrowserURL: URL?
        internal let guideURL: URL

        internal var requiresGuide: Bool {
            status != .currentDefault
        }
    }

    internal static let defaultGuideURL = URL(
        string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension"
    )!

    private let bundleURL: URL
    private let browserResolver: DefaultBrowserResolving
    private let probeURL: URL
    private let guideURL: URL

    internal init(
        bundleURL: URL = Bundle.main.bundleURL,
        browserResolver: DefaultBrowserResolving = NSWorkspace.shared,
        probeURL: URL = URL(string: "https://example.com")!,
        guideURL: URL = DefaultBrowserManager.defaultGuideURL
    ) {
        self.bundleURL = bundleURL.standardizedFileURL
        self.browserResolver = browserResolver
        self.probeURL = probeURL
        self.guideURL = guideURL
    }

    internal func checkStatus() -> Resolution {
        guard let currentDefault = browserResolver.applicationURL(toOpen: probeURL) else {
            return Resolution(
                status: .unableToDetermine,
                currentDefaultBrowserURL: nil,
                guideURL: guideURL
            )
        }

        let status: Status = currentDefault.standardizedFileURL == bundleURL
            ? .currentDefault
            : .notDefault

        return Resolution(
            status: status,
            currentDefaultBrowserURL: currentDefault,
            guideURL: guideURL
        )
    }
}

internal protocol DefaultBrowserStatusChecking {
    func checkStatus() -> DefaultBrowserManager.Resolution
}

internal protocol DefaultBrowserResolving {
    func applicationURL(toOpen url: URL) -> URL?
}

extension DefaultBrowserManager: DefaultBrowserStatusChecking {}

extension NSWorkspace: DefaultBrowserResolving {
    internal func applicationURL(toOpen url: URL) -> URL? {
        urlForApplication(toOpen: url)
    }
}
