import AppKit
import Combine
import OSLog

internal final class AppDelegate: NSObject, NSApplicationDelegate {
    internal private(set) var lastReceivedURL: String?
    internal private(set) var fallbackResolution: FallbackResolver.Resolution?

    private let urlEventQueue = DispatchQueue(
        label: "com.linkflow.app.url-events",
        qos: .userInitiated
    )
    private var cancellables = Set<AnyCancellable>()
    private var ruleStore: RuleStore?
    private var routerEngine: RouterEngine?
    private var availableBrowsers: [DetectedBrowser] = []
    private var effectiveFallback = FallbackConfig()
    private let browserScanner = BrowserScanner()
    private let fallbackResolver = FallbackResolver()

    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
        category: "AppDelegate"
    )

    internal func applicationDidFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURL(event:replyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )

        logger.info("Registered URL Apple Event handler")
        initializeRoutingPipeline()
    }

    internal func applicationWillTerminate(_ notification: Notification) {
        NSAppleEventManager.shared().removeEventHandler(
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    @objc internal func handleGetURL(
        event: NSAppleEventDescriptor,
        replyEvent: NSAppleEventDescriptor
    ) {
        guard let urlString = event
            .paramDescriptor(forKeyword: keyDirectObject)?
            .stringValue else {
            logger.error("Received URL Apple Event without a direct object")
            return
        }

        logger.info("Queued URL Apple Event: \(urlString, privacy: .public)")
        urlEventQueue.async { [weak self] in
            self?.processQueuedURL(urlString)
        }
    }

    private func processQueuedURL(_ rawURLString: String) {
        DispatchQueue.main.async { [weak self] in
            self?.lastReceivedURL = rawURLString
        }

        guard let parsedURL = URLParser.parse(rawURLString) else {
            routeToFallback(rawURLString, reason: "URL parsing failed")
            return
        }

        logger.info(
            """
            Parsed URL Apple Event: scheme=\(parsedURL.scheme, privacy: .public), \
            host=\(parsedURL.host, privacy: .public), \
            path=\(parsedURL.path, privacy: .public)
            """
        )

        guard let routerEngine else {
            routeToFallback(rawURLString, reason: "Routing pipeline unavailable")
            return
        }

        let routeResult = routerEngine.route(rawURLString)
        let dispatcher = URLDispatcher(
            availableBrowsers: availableBrowsers,
            fallback: effectiveFallback
        )

        do {
            let dispatchResult = try dispatcher.dispatch(
                rawURLString,
                routeResult: routeResult
            )
            logger.info(
                """
                Dispatched URL Apple Event: \
                openedBrowserId=\(dispatchResult.openedBrowserId, privacy: .public), \
                usedFallback=\(dispatchResult.usedFallback, privacy: .public), \
                fallbackReason=\(dispatchResult.fallbackReason?.rawValue ?? "none", privacy: .public)
                """
            )
        } catch {
            let errorDescription = String(describing: error)
            logger.error(
                """
                Failed to dispatch URL: \
                url=\(rawURLString, privacy: .public), \
                error=\(errorDescription, privacy: .public)
                """
            )
        }
    }

    private func routeToFallback(_ rawURLString: String, reason: String) {
        logger.warning(
            "Fallback URL handling: reason=\(reason, privacy: .public), url=\(rawURLString, privacy: .public)"
        )
    }

    private func initializeRoutingPipeline() {
        do {
            let store = try RuleStore()
            ruleStore = store
            reloadRoutingPipeline(configuration: store.configuration)

            store.configurationDidChange
                .sink { [weak self] configuration in
                    self?.reloadRoutingPipeline(configuration: configuration)
                }
                .store(in: &cancellables)
        } catch {
            logger.error(
                "Failed to initialize routing pipeline: \(String(describing: error), privacy: .public)"
            )
        }
    }

    private func reloadRoutingPipeline(configuration: AppConfiguration) {
        availableBrowsers = browserScanner.scanInstalledBrowsers()
        let resolution = fallbackResolver.resolve(
            configuration: configuration,
            availableBrowsers: availableBrowsers
        )
        fallbackResolution = resolution
        effectiveFallback = resolution.effectiveFallback

        var effectiveConfiguration = configuration
        effectiveConfiguration.fallback = resolution.effectiveFallback

        if let routerEngine {
            routerEngine.update(configuration: effectiveConfiguration)
        } else {
            routerEngine = RouterEngine(configuration: effectiveConfiguration)
        }

        if resolution.requiresAttention {
            logger.warning(
                """
                Fallback requires attention: \
                status=\(resolution.status.rawValue, privacy: .public), \
                configuredBrowserId=\(resolution.configuredFallback.fallbackBrowserId, privacy: .public), \
                effectiveBrowserId=\(resolution.effectiveFallback.fallbackBrowserId, privacy: .public)
                """
            )
        }
    }
}
