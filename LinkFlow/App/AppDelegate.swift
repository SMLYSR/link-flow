import AppKit
import Combine
import OSLog

internal protocol AppleEventHandling {
    func setURLHandler(_ handler: Any, selector: Selector)
    func removeURLHandler()
}

internal struct SystemAppleEventHandlerRegistrar: AppleEventHandling {
    func setURLHandler(_ handler: Any, selector: Selector) {
        NSAppleEventManager.shared().setEventHandler(
            handler,
            andSelector: selector,
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    func removeURLHandler() {
        NSAppleEventManager.shared().removeEventHandler(
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }
}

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
    var routerEngine: RouterEngine?
    var effectiveFallback = FallbackConfig()
    var installedBrowsers: [DetectedBrowser] = []
    let browserScanner = BrowserScanner()
    let fallbackResolver = FallbackResolver()
    let installedBrowserResolver: InstalledBrowserResolving
    let coldStartPerformanceTracker: ColdStartPerformanceTracking
    let deferredLaunchScheduler: (@escaping () -> Void) -> Void
    let routingStateQueue = DispatchQueue(
        label: "com.linkflow.app.routing-state",
        qos: .userInitiated
    )
    let defaultBrowserManager: DefaultBrowserStatusChecking
    let launchAtLoginManager: LaunchAtLoginManager
    let defaultBrowserGuidePrompter: () -> Bool
    let defaultBrowserGuideOpener: (URL) -> Void
    let appleEventHandlerRegistrar: AppleEventHandling
    let runningApplicationQuery: RunningApplicationQuerying
    let duplicateLaunchPrompter: () -> Void
    let applicationTerminator: () -> Void
    internal lazy var settingsWindowPresenter = SettingsWindowPresenter(appDelegate: self)

    internal let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
        category: "AppDelegate"
    )
    private var hasPreparedColdStartLaunchState = false
    var shouldTerminateForDuplicateLaunch = false

    internal override init() {
        defaultBrowserManager = DefaultBrowserManager()
        launchAtLoginManager = LaunchAtLoginManager()
        installedBrowserResolver = WorkspaceInstalledBrowserResolver()
        coldStartPerformanceTracker = ColdStartPerformanceTracker()
        deferredLaunchScheduler = AppDelegate.makeDeferredLaunchScheduler()
        appleEventHandlerRegistrar = SystemAppleEventHandlerRegistrar()
        defaultBrowserGuidePrompter = AppDelegate.presentDefaultBrowserGuideConfirmation
        defaultBrowserGuideOpener = { guideURL in
            NSWorkspace.shared.open(guideURL)
        }
        runningApplicationQuery = WorkspaceRunningApplicationQuery()
        duplicateLaunchPrompter = AppDelegate.presentDuplicateLaunchAlert
        applicationTerminator = {
            NSApp.terminate(nil)
        }
        super.init()
    }

    internal init(
        defaultBrowserManager: DefaultBrowserStatusChecking,
        launchAtLoginManager: LaunchAtLoginManager = LaunchAtLoginManager(),
        installedBrowserResolver: InstalledBrowserResolving = WorkspaceInstalledBrowserResolver(),
        coldStartPerformanceTracker: ColdStartPerformanceTracking = ColdStartPerformanceTracker(),
        deferredLaunchScheduler: @escaping (@escaping () -> Void) -> Void = AppDelegate.makeDeferredLaunchScheduler(),
        appleEventHandlerRegistrar: AppleEventHandling = SystemAppleEventHandlerRegistrar(),
        defaultBrowserGuidePrompter: @escaping () -> Bool = AppDelegate.presentDefaultBrowserGuideConfirmation,
        defaultBrowserGuideOpener: @escaping (URL) -> Void = { guideURL in
            NSWorkspace.shared.open(guideURL)
        },
        runningApplicationQuery: RunningApplicationQuerying = WorkspaceRunningApplicationQuery(),
        duplicateLaunchPrompter: @escaping () -> Void = AppDelegate.presentDuplicateLaunchAlert,
        applicationTerminator: @escaping () -> Void = {
            NSApp.terminate(nil)
        }
    ) {
        self.defaultBrowserManager = defaultBrowserManager
        self.launchAtLoginManager = launchAtLoginManager
        self.installedBrowserResolver = installedBrowserResolver
        self.coldStartPerformanceTracker = coldStartPerformanceTracker
        self.deferredLaunchScheduler = deferredLaunchScheduler
        self.appleEventHandlerRegistrar = appleEventHandlerRegistrar
        self.defaultBrowserGuidePrompter = defaultBrowserGuidePrompter
        self.defaultBrowserGuideOpener = defaultBrowserGuideOpener
        self.runningApplicationQuery = runningApplicationQuery
        self.duplicateLaunchPrompter = duplicateLaunchPrompter
        self.applicationTerminator = applicationTerminator
        super.init()
    }

    internal func applicationWillFinishLaunching(_ notification: Notification) {
        if handleDuplicateLaunchIfNeeded() {
            return
        }
        prepareColdStartLaunchStateIfNeeded(phase: "willFinishLaunching")
    }

    internal func applicationDidFinishLaunching(_ notification: Notification) {
        guard shouldTerminateForDuplicateLaunch == false else {
            return
        }
        prepareColdStartLaunchStateIfNeeded(phase: "didFinishLaunching")
        initializeRoutingPipeline()
        deferredLaunchScheduler { [weak self] in
            self?.refreshDeferredLaunchState()
        }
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

        dispatchParsedURL(rawURLString)
    }

    func routeToFallback(
        _ rawURLString: String,
        reason: URLDispatcher.FallbackReason,
        availableBrowsers: [DetectedBrowser]? = nil,
        fallback: FallbackConfig? = nil
    ) {
        let dispatcher = URLDispatcher(
            availableBrowsers: availableBrowsers ?? currentInstalledBrowsers(),
            fallback: fallback ?? currentEffectiveFallback(),
            browserResolver: installedBrowserResolver,
            phaseRecorder: coldStartPerformanceTracker.markPhaseIfNeeded(_:)
        )

        do {
            let dispatchResult = try dispatcher.dispatchFallback(rawURLString, reason: reason)
            coldStartPerformanceTracker.markPhaseIfNeeded("dispatcherReturned")
            coldStartPerformanceTracker.completeIfNeeded(
                openedBrowserId: dispatchResult.openedBrowserId,
                usedFallback: dispatchResult.usedFallback
            )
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
        updateRoutingConfiguration(configuration)
        publishCurrentConfiguration(configuration)
        deferredLaunchScheduler { [weak self] in
            self?.refreshBrowserInventoryAndFallback(configuration: configuration)
        }
    }

    func refreshDefaultBrowserStatus(context: String) {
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

    func refreshLaunchAtLoginStatus(context: String) {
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
        alert.icon = EmbeddedAppIconRenderer.makeImage(size: CGSize(width: 96, height: 96))
        alert.addButton(withTitle: "打开系统设置")
        alert.addButton(withTitle: "取消")
        return alert.runModal() == .alertFirstButtonReturn
    }

    private static func makeDeferredLaunchScheduler() -> (@escaping () -> Void) -> Void {
        { task in
            DispatchQueue.global(qos: .utility).async(execute: task)
        }
    }

    internal func prepareColdStartLaunchStateIfNeeded(phase: String) {
        guard hasPreparedColdStartLaunchState == false else {
            return
        }

        hasPreparedColdStartLaunchState = true
        coldStartPerformanceTracker.beginIfNeeded()
        appleEventHandlerRegistrar.setURLHandler(
            self,
            selector: #selector(handleGetURL(event:replyEvent:))
        )
        logger.info(
            "Registered URL Apple Event handler: phase=\(phase, privacy: .public)"
        )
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

internal extension AppDelegate {
    func enqueueURLForProcessing(_ rawURLString: String) {
        logger.info("Queued URL Apple Event: \(rawURLString, privacy: .public)")
        coldStartPerformanceTracker.markPhaseIfNeeded("urlQueued")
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
