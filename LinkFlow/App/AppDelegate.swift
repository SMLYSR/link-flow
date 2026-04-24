import AppKit
import Combine
import OSLog

internal final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    internal private(set) var lastReceivedURL: String?
    @Published internal private(set) var fallbackResolution: FallbackResolver.Resolution?
    @Published internal private(set) var currentConfiguration = AppConfiguration()
    @Published internal private(set) var defaultBrowserResolution: DefaultBrowserManager.Resolution?

    private let urlEventProcessor = SerialURLProcessor()
    private var cancellables = Set<AnyCancellable>()
    private var ruleStore: RuleStore?
    private var routerEngine: RouterEngine?
    private var availableBrowsers: [DetectedBrowser] = []
    private var effectiveFallback = FallbackConfig()
    private let browserScanner = BrowserScanner()
    private let fallbackResolver = FallbackResolver()
    private let defaultBrowserManager: DefaultBrowserStatusChecking

    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
        category: "AppDelegate"
    )

    internal override init() {
        defaultBrowserManager = DefaultBrowserManager()
        super.init()
    }

    internal init(defaultBrowserManager: DefaultBrowserStatusChecking) {
        self.defaultBrowserManager = defaultBrowserManager
        super.init()
    }

    internal func applicationDidFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURL(event:replyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )

        logger.info("Registered URL Apple Event handler")
        refreshDefaultBrowserStatus(context: "launch")
        initializeRoutingPipeline()
    }

    internal func applicationDidBecomeActive(_ notification: Notification) {
        refreshDefaultBrowserStatus(context: "becomeActive")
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

        enqueueURLForProcessing(urlString)
    }

    private func processQueuedURL(_ rawURLString: String) {
        publishLastReceivedURL(rawURLString)

        guard let parsedURL = URLParser.parse(rawURLString) else {
            routeToFallback(rawURLString, reason: .urlParsingFailed)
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
            routeToFallback(rawURLString, reason: .routeFallback)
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
            appendRecentURL(
                rawURLString,
                matchedRuleName: routeResult.matchedRule?.name,
                openedBrowserId: dispatchResult.openedBrowserId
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
            logger.error(
                """
                Failed to dispatch URL: \
                url=\(rawURLString, privacy: .public), \
                error=\(String(describing: error), privacy: .public)
                """
            )
        }
    }

    private func routeToFallback(
        _ rawURLString: String,
        reason: URLDispatcher.FallbackReason
    ) {
        let dispatcher = URLDispatcher(
            availableBrowsers: availableBrowsers,
            fallback: effectiveFallback
        )

        do {
            let dispatchResult = try dispatcher.dispatchFallback(rawURLString, reason: reason)
            appendRecentURL(
                rawURLString,
                matchedRuleName: nil,
                openedBrowserId: dispatchResult.openedBrowserId
            )
            logger.notice(
                """
                Fallback URL handling: \
                reason=\(reason.rawValue, privacy: .public), \
                openedBrowserId=\(dispatchResult.openedBrowserId, privacy: .public), \
                url=\(rawURLString, privacy: .public)
                """
            )
        } catch {
            logger.error(
                """
                Failed fallback URL handling: \
                reason=\(reason.rawValue, privacy: .public), \
                url=\(rawURLString, privacy: .public), \
                error=\(String(describing: error), privacy: .public)
                """
            )
        }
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
        publishFallbackResolution(resolution)
        effectiveFallback = resolution.effectiveFallback

        var effectiveConfiguration = configuration
        effectiveConfiguration.fallback = resolution.effectiveFallback

        if let routerEngine {
            routerEngine.update(configuration: effectiveConfiguration)
        } else {
            routerEngine = RouterEngine(configuration: effectiveConfiguration)
        }

        if resolution.requiresAttention {
            logger.notice(
                """
                Fallback requires attention: \
                status=\(resolution.status.rawValue, privacy: .public), \
                configuredBrowserId=\(resolution.configuredFallback.fallbackBrowserId, privacy: .public), \
                effectiveBrowserId=\(resolution.effectiveFallback.fallbackBrowserId, privacy: .public)
                """
            )
        }

        publishCurrentConfiguration(configuration)
    }

    private func refreshDefaultBrowserStatus(context: String) {
        let resolution = defaultBrowserManager.checkStatus()
        defaultBrowserResolution = resolution

        if resolution.requiresGuide {
            logger.notice(
                """
                Default browser requires guide: \
                context=\(context, privacy: .public), \
                status=\(resolution.status.rawValue, privacy: .public), \
                guideURL=\(resolution.guideURL.absoluteString, privacy: .public)
                """
            )
        }
    }
}

internal extension AppDelegate {
    func setInterceptionEnabled(_ isEnabled: Bool) {
        guard currentConfiguration.isInterceptionEnabled != isEnabled else {
            return
        }

        urlEventProcessor.enqueue { [weak self] in
            guard let self, let ruleStore = self.ruleStore else {
                return
            }

            do {
                try ruleStore.update { configuration in
                    configuration.isInterceptionEnabled = isEnabled
                }
            } catch {
                self.logger.error(
                    """
                    Failed to update interception state: \
                    enabled=\(isEnabled, privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )
            }
        }
    }

    func setRuleEnabled(_ ruleID: RoutingRule.ID, isEnabled: Bool) {
        guard let existingRule = currentConfiguration.rules.first(where: { $0.id == ruleID }),
              existingRule.isEnabled != isEnabled else {
            return
        }

        urlEventProcessor.enqueue { [weak self] in
            guard let self, let ruleStore = self.ruleStore else {
                return
            }

            do {
                try ruleStore.update { configuration in
                    guard let index = configuration.rules.firstIndex(where: { $0.id == ruleID }) else {
                        return
                    }

                    configuration.rules[index].isEnabled = isEnabled
                }
            } catch {
                self.logger.error(
                    """
                    Failed to update rule state: \
                    ruleID=\(ruleID.uuidString, privacy: .public), \
                    enabled=\(isEnabled, privacy: .public), \
                    error=\(String(describing: error), privacy: .public)
                    """
                )
            }
        }
    }

    func reopenRecentURL(_ recentURL: RecentURL) {
        logger.info(
            """
            Reopening recent URL: \
            url=\(recentURL.url, privacy: .public), \
            targetBrowser=\(recentURL.targetBrowserName, privacy: .public)
            """
        )
        enqueueURLForProcessing(recentURL.url)
    }
}

private extension AppDelegate {
    func enqueueURLForProcessing(_ rawURLString: String) {
        logger.info("Queued URL Apple Event: \(rawURLString, privacy: .public)")
        urlEventProcessor.enqueue { [weak self] in
            self?.processQueuedURL(rawURLString)
        }
    }

    func appendRecentURL(
        _ rawURLString: String,
        matchedRuleName: String?,
        openedBrowserId: String
    ) {
        guard let ruleStore else {
            return
        }

        do {
            try ruleStore.addRecentURL(
                RecentURL(
                    url: rawURLString,
                    matchedRuleName: matchedRuleName,
                    targetBrowserName: browserName(for: openedBrowserId)
                )
            )
        } catch {
            logger.error(
                """
                Failed to persist recent URL: \
                url=\(rawURLString, privacy: .public), \
                openedBrowserId=\(openedBrowserId, privacy: .public), \
                error=\(String(describing: error), privacy: .public)
                """
            )
        }
    }

    func browserName(for browserId: String) -> String {
        if let browser = availableBrowsers.first(where: { $0.id == browserId }) {
            return browser.name
        }

        if browserId == FallbackConfig.safariBrowserId {
            return "Safari"
        }

        return browserId
    }

    func publishCurrentConfiguration(_ configuration: AppConfiguration) {
        if Thread.isMainThread {
            currentConfiguration = configuration
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.currentConfiguration = configuration
        }
    }

    func publishFallbackResolution(_ resolution: FallbackResolver.Resolution) {
        if Thread.isMainThread {
            fallbackResolution = resolution
            return
        }

        DispatchQueue.main.async { [weak self] in
            self?.fallbackResolution = resolution
        }
    }

    func publishLastReceivedURL(_ rawURLString: String) {
        DispatchQueue.main.async { [weak self] in
            self?.lastReceivedURL = rawURLString
        }
    }
}
