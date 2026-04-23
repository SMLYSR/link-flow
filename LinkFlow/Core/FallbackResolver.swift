import Foundation

/// 校验兜底浏览器并计算运行时实际使用的 Fallback
internal final class FallbackResolver {
    internal enum Status: String, Hashable {
        case available
        case configuredBrowserUnavailable
        case safariUnavailable
    }

    internal struct Resolution: Hashable {
        internal let configuredFallback: FallbackConfig
        internal let effectiveFallback: FallbackConfig
        internal let status: Status
        internal let unavailableBrowserId: String?

        internal var requiresAttention: Bool {
            status != .available
        }
    }

    private static let safariPath = "/Applications/Safari.app"

    private let fileChecker: BrowserFileChecking

    internal init(fileChecker: BrowserFileChecking = FileManager.default) {
        self.fileChecker = fileChecker
    }

    internal func resolve(
        configuration: AppConfiguration,
        availableBrowsers: [DetectedBrowser]
    ) -> Resolution {
        let configuredFallback = configuration.fallback

        if availableBrowser(
            for: configuredFallback.fallbackBrowserId,
            in: availableBrowsers
        ) != nil {
            return Resolution(
                configuredFallback: configuredFallback,
                effectiveFallback: configuredFallback,
                status: .available,
                unavailableBrowserId: nil
            )
        }

        let safariFallback = FallbackConfig()
        if safariBrowser(in: availableBrowsers) != nil {
            return Resolution(
                configuredFallback: configuredFallback,
                effectiveFallback: safariFallback,
                status: .configuredBrowserUnavailable,
                unavailableBrowserId: configuredFallback.fallbackBrowserId
            )
        }

        return Resolution(
            configuredFallback: configuredFallback,
            effectiveFallback: safariFallback,
            status: .safariUnavailable,
            unavailableBrowserId: configuredFallback.fallbackBrowserId
        )
    }

    private func availableBrowser(
        for browserId: String,
        in browsers: [DetectedBrowser]
    ) -> DetectedBrowser? {
        guard let browser = browsers.first(where: { $0.id == browserId }),
              fileChecker.fileExists(atPath: browser.path.path) else {
            return nil
        }

        return browser
    }

    private func safariBrowser(in browsers: [DetectedBrowser]) -> DetectedBrowser? {
        if let safari = availableBrowser(
            for: FallbackConfig.safariBrowserId,
            in: browsers
        ) {
            return safari
        }

        let safari = DetectedBrowser(
            id: FallbackConfig.safariBrowserId,
            name: "Safari",
            path: URL(fileURLWithPath: FallbackResolver.safariPath)
        )

        guard fileChecker.fileExists(atPath: safari.path.path) else {
            return nil
        }

        return safari
    }
}
