import Foundation

internal extension AppDelegate {
    struct RoutingSnapshot {
        let routeResult: RouterEngine.RouteResult?
        let fallback: FallbackConfig
        let availableBrowsers: [DetectedBrowser]
    }

    func dispatchParsedURL(_ rawURLString: String) {
        coldStartPerformanceTracker.markPhaseIfNeeded("dispatchStarted")
        let routingSnapshot = currentRoutingSnapshot(for: rawURLString)

        guard let routeResult = routingSnapshot.routeResult else {
            routeToFallback(
                rawURLString,
                reason: .routeFallback,
                availableBrowsers: routingSnapshot.availableBrowsers,
                fallback: routingSnapshot.fallback
            )
            return
        }

        let dispatcher = URLDispatcher(
            availableBrowsers: routingSnapshot.availableBrowsers,
            fallback: routingSnapshot.fallback,
            browserResolver: installedBrowserResolver,
            phaseRecorder: coldStartPerformanceTracker.markPhaseIfNeeded(_:)
        )

        do {
            let dispatchResult = try dispatcher.dispatch(
                rawURLString,
                routeResult: routeResult
            )
            coldStartPerformanceTracker.markPhaseIfNeeded("dispatcherReturned")
            coldStartPerformanceTracker.completeIfNeeded(
                openedBrowserId: dispatchResult.openedBrowserId,
                usedFallback: dispatchResult.usedFallback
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

    func refreshDeferredLaunchState() {
        coldStartPerformanceTracker.markPhaseIfNeeded("deferredLaunchStarted")
        refreshDefaultBrowserStatus(context: "launch")
        refreshLaunchAtLoginStatus(context: "launch")
        coldStartPerformanceTracker.markPhaseIfNeeded("deferredLaunchCompleted")
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard shouldTerminateForDuplicateLaunch == false else {
            return
        }
        refreshDefaultBrowserStatus(context: "becomeActive")
        refreshLaunchAtLoginStatus(context: "becomeActive")
    }

    func applicationWillTerminate(_ notification: Notification) {
        appleEventHandlerRegistrar.removeURLHandler()
    }

    func updateRoutingConfiguration(_ configuration: AppConfiguration) {
        routingStateQueue.sync {
            effectiveFallback = configuration.fallback

            if let routerEngine {
                routerEngine.update(configuration: configuration)
            } else {
                routerEngine = RouterEngine(configuration: configuration)
            }
        }
    }

    func refreshBrowserInventoryAndFallback(configuration: AppConfiguration) {
        let availableBrowsers = browserScanner.scanInstalledBrowsers(
            iconLoadingMode: .deferred
        )
        let resolution = fallbackResolver.resolve(
            configuration: configuration,
            availableBrowsers: availableBrowsers
        )

        routingStateQueue.sync {
            installedBrowsers = availableBrowsers
            effectiveFallback = resolution.effectiveFallback
        }

        publishAvailableBrowsers(availableBrowsers)
        publishFallbackResolution(resolution)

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
    }

    func currentRoutingSnapshot(for rawURLString: String) -> RoutingSnapshot {
        routingStateQueue.sync {
            RoutingSnapshot(
                routeResult: routerEngine?.route(rawURLString),
                fallback: effectiveFallback,
                availableBrowsers: installedBrowsers
            )
        }
    }

    func currentEffectiveFallback() -> FallbackConfig {
        routingStateQueue.sync {
            effectiveFallback
        }
    }

    func currentInstalledBrowsers() -> [DetectedBrowser] {
        routingStateQueue.sync {
            installedBrowsers
        }
    }
}
