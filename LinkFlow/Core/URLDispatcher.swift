import AppKit
import Foundation
import OSLog

/// 将路由决策转换为系统级浏览器打开动作
internal final class URLDispatcher {
    internal enum DispatchMethod: String, Hashable {
        case process
        case workspace
    }

    internal enum FallbackReason: String, Hashable {
        case urlParsingFailed
        case routeFallback
        case targetUnavailable
        case fallbackUnavailable
    }

    internal enum DispatchError: Error, Equatable {
        case invalidURL(String)
        case browserUnavailable(String)
    }

    internal struct DispatchResult: Hashable {
        internal let requestedBrowserId: String
        internal let openedBrowserId: String
        internal let openedProfileId: String?
        internal let method: DispatchMethod
        internal let usedFallback: Bool
        internal let fallbackReason: FallbackReason?

        internal var requiresUserAttention: Bool {
            fallbackReason == .targetUnavailable || fallbackReason == .fallbackUnavailable
        }
    }

    private static let chromeBrowserId = "com.google.Chrome"
    private static let edgeBrowserId = "com.microsoft.edgemac"
    private static let braveBrowserId = "com.brave.Browser"
    private static let safariPath = "/Applications/Safari.app"

    private let browsersById: [String: DetectedBrowser]
    private let fallback: FallbackConfig
    private let fileChecker: BrowserFileChecking
    private let workspaceOpener: WorkspaceURLOpening
    private let processLauncher: BrowserProcessLaunching
    private let browserResolver: InstalledBrowserResolving
    private let logger: Logger
    private let phaseRecorder: ((String) -> Void)?

    internal init(
        availableBrowsers: [DetectedBrowser],
        fallback: FallbackConfig,
        fileChecker: BrowserFileChecking = FileManager.default,
        workspaceOpener: WorkspaceURLOpening = DefaultWorkspaceURLOpener(),
        processLauncher: BrowserProcessLaunching = OpenProcessLauncher(),
        browserResolver: InstalledBrowserResolving = WorkspaceInstalledBrowserResolver(),
        phaseRecorder: ((String) -> Void)? = nil,
        logger: Logger = Logger(
            subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
            category: "URLDispatcher"
        )
    ) {
        self.browsersById = Dictionary(
            uniqueKeysWithValues: availableBrowsers.map { ($0.id, $0) }
        )
        self.fallback = fallback
        self.fileChecker = fileChecker
        self.workspaceOpener = workspaceOpener
        self.processLauncher = processLauncher
        self.browserResolver = browserResolver
        self.phaseRecorder = phaseRecorder
        self.logger = logger
    }

    internal func dispatch(
        _ rawURLString: String,
        routeResult: RouterEngine.RouteResult
    ) throws -> DispatchResult {
        let url = try dispatchURL(from: rawURLString)
        let request = DispatchRequest(
            browserId: routeResult.targetBrowserId,
            profileId: routeResult.targetProfileId
        )

        if let browser = availableBrowser(for: request.browserId) {
            return try open(
                url,
                browser: browser,
                profileId: request.profileId,
                context: DispatchContext(
                    requestedBrowserId: request.browserId,
                    usedFallback: routeResult.isFallback,
                    fallbackReason: routeResult.isFallback ? .routeFallback : nil
                )
            )
        }

        logger.notice(
            """
            Target browser unavailable: \
            browserId=\(request.browserId, privacy: .public), \
            url=\(rawURLString, privacy: .public)
            """
        )

        return try dispatchToFallback(
            url,
            requestedBrowserId: request.browserId,
            reason: .targetUnavailable
        )
    }

    internal func dispatchFallback(
        _ rawURLString: String,
        reason: FallbackReason = .urlParsingFailed
    ) throws -> DispatchResult {
        let url = try fallbackURL(from: rawURLString)
        return try dispatchToFallback(
            url,
            requestedBrowserId: fallback.fallbackBrowserId,
            reason: reason
        )
    }

    private func dispatchToFallback(
        _ url: URL,
        requestedBrowserId: String,
        reason: FallbackReason
    ) throws -> DispatchResult {
        if let fallbackBrowser = availableBrowser(for: fallback.fallbackBrowserId) {
            return try open(
                url,
                browser: fallbackBrowser,
                profileId: fallback.fallbackProfileId,
                context: DispatchContext(
                    requestedBrowserId: requestedBrowserId,
                    usedFallback: true,
                    fallbackReason: reason
                )
            )
        }

        logger.notice(
            """
            Fallback browser unavailable, trying Safari: \
            browserId=\(self.fallback.fallbackBrowserId, privacy: .public), \
            requestedBrowserId=\(requestedBrowserId, privacy: .public)
            """
        )

        guard let safari = availableSafariBrowser() else {
            throw DispatchError.browserUnavailable(FallbackConfig.safariBrowserId)
        }

        return try open(
            url,
            browser: safari,
            profileId: nil,
            context: DispatchContext(
                requestedBrowserId: requestedBrowserId,
                usedFallback: true,
                fallbackReason: .fallbackUnavailable
            )
        )
    }

    private func open(
        _ url: URL,
        browser: DetectedBrowser,
        profileId: String?,
        context: DispatchContext
    ) throws -> DispatchResult {
        let effectiveProfileId = resolvedProfileId(
            for: browser,
            requestedProfileId: profileId
        )

        if let effectiveProfileId, isChromiumProfileCapable(browserId: browser.id) {
            let arguments = [
                "-na",
                browser.path.path,
                "--args",
                "--profile-directory=\(effectiveProfileId)",
                url.absoluteString
            ]
            phaseRecorder?("browserHandoffInvoked")
            try processLauncher.launchOpen(arguments: arguments)
            phaseRecorder?("browserHandoffReturned")

            return DispatchResult(
                requestedBrowserId: context.requestedBrowserId,
                openedBrowserId: browser.id,
                openedProfileId: effectiveProfileId,
                method: .process,
                usedFallback: context.usedFallback,
                fallbackReason: context.fallbackReason
            )
        }

        phaseRecorder?("browserHandoffInvoked")
        try workspaceOpener.open(url, withApplicationAt: browser.path)
        phaseRecorder?("browserHandoffReturned")

        return DispatchResult(
            requestedBrowserId: context.requestedBrowserId,
            openedBrowserId: browser.id,
            openedProfileId: nil,
            method: .workspace,
            usedFallback: context.usedFallback,
            fallbackReason: context.fallbackReason
        )
    }

    private func dispatchURL(from rawURLString: String) throws -> URL {
        let candidate = rawURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard URLParser.parse(candidate) != nil else {
            throw DispatchError.invalidURL(rawURLString)
        }

        if let url = URLComponents(string: candidate)?.url {
            return url
        }

        guard let encodedCandidate = candidate.addingPercentEncoding(
            withAllowedCharacters: .urlFragmentAllowed
        ),
              let url = URLComponents(string: encodedCandidate)?.url else {
            throw DispatchError.invalidURL(rawURLString)
        }

        return url
    }

    private func fallbackURL(from rawURLString: String) throws -> URL {
        let candidate = rawURLString.trimmingCharacters(in: .whitespacesAndNewlines)
        guard candidate.isEmpty == false else {
            throw DispatchError.invalidURL(rawURLString)
        }

        if let url = URL(string: candidate), url.scheme != nil {
            return url
        }

        guard let encodedCandidate = candidate.addingPercentEncoding(
            withAllowedCharacters: .urlFragmentAllowed
        ),
              let url = URL(string: encodedCandidate),
              url.scheme != nil else {
            throw DispatchError.invalidURL(rawURLString)
        }

        return url
    }

    private func availableBrowser(for browserId: String) -> DetectedBrowser? {
        guard let browser = browsersById[browserId] ?? browserResolver.browser(for: browserId),
              fileChecker.fileExists(atPath: browser.path.path) else {
            return nil
        }

        return browser
    }

    private func availableSafariBrowser() -> DetectedBrowser? {
        if let safari = availableBrowser(for: FallbackConfig.safariBrowserId) {
            return safari
        }

        let safari = DetectedBrowser(
            id: FallbackConfig.safariBrowserId,
            name: "Safari",
            path: URL(fileURLWithPath: URLDispatcher.safariPath)
        )

        guard fileChecker.fileExists(atPath: safari.path.path) else {
            return nil
        }

        return safari
    }

    private func isChromiumProfileCapable(browserId: String) -> Bool {
        [
            URLDispatcher.chromeBrowserId,
            URLDispatcher.edgeBrowserId,
            URLDispatcher.braveBrowserId
        ].contains(browserId)
    }
}

private extension URLDispatcher {
    func resolvedProfileId(
        for browser: DetectedBrowser,
        requestedProfileId: String?
    ) -> String? {
        guard let requestedProfileId,
              isChromiumProfileCapable(browserId: browser.id) else {
            return nil
        }

        guard browser.profiles.isEmpty == false else {
            return requestedProfileId
        }

        if browser.profiles.contains(where: { $0.id == requestedProfileId }) {
            return requestedProfileId
        }

        return browser.profiles.first(where: \.isDefault)?.id
    }
}

private struct DispatchRequest {
    let browserId: String
    let profileId: String?
}

private struct DispatchContext {
    let requestedBrowserId: String
    let usedFallback: Bool
    let fallbackReason: URLDispatcher.FallbackReason?
}

internal protocol BrowserFileChecking {
    func fileExists(atPath path: String) -> Bool
}

extension FileManager: BrowserFileChecking {}

internal protocol WorkspaceURLOpening {
    func open(_ url: URL, withApplicationAt applicationURL: URL) throws
}

internal struct DefaultWorkspaceURLOpener: WorkspaceURLOpening {
    internal func open(_ url: URL, withApplicationAt applicationURL: URL) throws {
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open(
            [url],
            withApplicationAt: applicationURL,
            configuration: configuration,
            completionHandler: nil
        )
    }
}

internal protocol BrowserProcessLaunching {
    func launchOpen(arguments: [String]) throws
}

internal struct OpenProcessLauncher: BrowserProcessLaunching {
    internal func launchOpen(arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = arguments
        try process.run()
    }
}
