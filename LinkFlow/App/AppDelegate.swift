import AppKit
import Combine
import OSLog

internal final class AppDelegate: NSObject, NSApplicationDelegate, ObservableObject {
    internal var lastReceivedURL: String?
    @Published internal var fallbackResolution: FallbackResolver.Resolution?
    @Published internal var currentConfiguration = AppConfiguration()
    @Published internal var defaultBrowserResolution: DefaultBrowserManager.Resolution?
    @Published internal var launchAtLoginResolution: LaunchAtLoginManager.Resolution?
    @Published internal var availableBrowsers: [DetectedBrowser] = []
    @Published internal var aboutAppInfo = AboutAppInfoProvider.load()

    internal let urlEventProcessor = SerialURLProcessor()
    private var cancellables = Set<AnyCancellable>()
    internal var ruleStore: RuleStore?
    private var routerEngine: RouterEngine?
    private var effectiveFallback = FallbackConfig()
    private let browserScanner = BrowserScanner()
    private let fallbackResolver = FallbackResolver()
    let defaultBrowserManager: DefaultBrowserStatusChecking
    let launchAtLoginManager: LaunchAtLoginManager
    let defaultBrowserGuidePrompter: () -> Bool
    let defaultBrowserGuideOpener: (URL) -> Void
    internal lazy var settingsWindowPresenter = SettingsWindowPresenter(appDelegate: self)

    internal let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
        category: "AppDelegate"
    )

    internal override init() {
        defaultBrowserManager = DefaultBrowserManager()
        launchAtLoginManager = LaunchAtLoginManager()
        defaultBrowserGuidePrompter = AppDelegate.presentDefaultBrowserGuideConfirmation
        defaultBrowserGuideOpener = { guideURL in
            NSWorkspace.shared.open(guideURL)
        }
        super.init()
    }

    internal init(
        defaultBrowserManager: DefaultBrowserStatusChecking,
        launchAtLoginManager: LaunchAtLoginManager = LaunchAtLoginManager(),
        defaultBrowserGuidePrompter: @escaping () -> Bool = AppDelegate.presentDefaultBrowserGuideConfirmation,
        defaultBrowserGuideOpener: @escaping (URL) -> Void = { guideURL in
            NSWorkspace.shared.open(guideURL)
        }
    ) {
        self.defaultBrowserManager = defaultBrowserManager
        self.launchAtLoginManager = launchAtLoginManager
        self.defaultBrowserGuidePrompter = defaultBrowserGuidePrompter
        self.defaultBrowserGuideOpener = defaultBrowserGuideOpener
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
        refreshLaunchAtLoginStatus(context: "launch")
        initializeRoutingPipeline()
    }

    internal func applicationDidBecomeActive(_ notification: Notification) {
        refreshDefaultBrowserStatus(context: "becomeActive")
        refreshLaunchAtLoginStatus(context: "becomeActive")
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
        let availableBrowsers = browserScanner.scanInstalledBrowsers(
            iconLoadingMode: .deferred
        )
        publishAvailableBrowsers(availableBrowsers)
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
        publishDefaultBrowserResolution(resolution)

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

    private func refreshLaunchAtLoginStatus(context: String) {
        let resolution = launchAtLoginManager.checkStatus()
        publishLaunchAtLoginResolution(resolution)

        if resolution.requiresSystemSettingsApproval {
            logger.notice(
                "Launch at login requires approval: context=\(context, privacy: .public)"
            )
        }
    }

    private static func presentDefaultBrowserGuideConfirmation() -> Bool {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = "将 LinkFlow 设为默认浏览器"
        alert.informativeText = "接下来系统会打开“桌面与程序坞”设置，请在默认网页浏览器一项里选择 LinkFlow。"
        alert.alertStyle = .informational
        alert.addButton(withTitle: "打开系统设置")
        alert.addButton(withTitle: "取消")
        return alert.runModal() == .alertFirstButtonReturn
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

    func showSettingsWindow() {
        settingsWindowPresenter.show()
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

}
