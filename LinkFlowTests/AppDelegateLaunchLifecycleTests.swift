import AppKit
import XCTest
@testable import LinkFlow

final class AppDelegateLaunchLifecycleTests: XCTestCase {
    func testPrepareColdStartLaunchStateStartsTrackerAndRegistersURLHandlerOnlyOnce() {
        let defaultBrowserManager = TrackingDefaultBrowserManager(
            resolutions: [
                DefaultBrowserManager.Resolution(
                    status: .currentDefault,
                    currentDefaultBrowserURL: Bundle.main.bundleURL,
                    guideURL: DefaultBrowserManager.defaultGuideURL
                )
            ]
        )
        let tracker = TrackingColdStartPerformanceTracker()
        let appleEventRegistrar = RecordingAppleEventHandlerRegistrar()
        let delegate = AppDelegate(
            defaultBrowserManager: defaultBrowserManager,
            coldStartPerformanceTracker: tracker,
            deferredLaunchScheduler: { _ in },
            appleEventHandlerRegistrar: appleEventRegistrar,
            defaultBrowserGuidePrompter: { false },
            defaultBrowserGuideOpener: { _ in }
        )

        delegate.prepareColdStartLaunchStateIfNeeded(phase: "willFinishLaunching")
        delegate.prepareColdStartLaunchStateIfNeeded(phase: "didFinishLaunching")

        XCTAssertEqual(tracker.beginCallCount, 1)
        XCTAssertEqual(appleEventRegistrar.setCallCount, 1)
        XCTAssertTrue(
            appleEventRegistrar.lastSelector == #selector(
                AppDelegate.handleGetURL(event:replyEvent:)
            )
        )
    }

    func testApplicationWillTerminateRemovesURLHandler() {
        let defaultBrowserManager = TrackingDefaultBrowserManager(
            resolutions: [
                DefaultBrowserManager.Resolution(
                    status: .currentDefault,
                    currentDefaultBrowserURL: Bundle.main.bundleURL,
                    guideURL: DefaultBrowserManager.defaultGuideURL
                )
            ]
        )
        let appleEventRegistrar = RecordingAppleEventHandlerRegistrar()
        let delegate = AppDelegate(
            defaultBrowserManager: defaultBrowserManager,
            deferredLaunchScheduler: { _ in },
            appleEventHandlerRegistrar: appleEventRegistrar,
            defaultBrowserGuidePrompter: { false },
            defaultBrowserGuideOpener: { _ in }
        )

        delegate.prepareColdStartLaunchStateIfNeeded(phase: "willFinishLaunching")
        delegate.applicationWillTerminate(Notification(name: NSApplication.willTerminateNotification))

        XCTAssertEqual(appleEventRegistrar.removeCallCount, 1)
    }
}

private final class RecordingAppleEventHandlerRegistrar: AppleEventHandling {
    private(set) var setCallCount = 0
    private(set) var removeCallCount = 0
    private(set) var lastSelector: Selector?

    func setURLHandler(_ handler: Any, selector: Selector) {
        setCallCount += 1
        lastSelector = selector
    }

    func removeURLHandler() {
        removeCallCount += 1
    }
}

private final class TrackingColdStartPerformanceTracker: ColdStartPerformanceTracking {
    private(set) var beginCallCount = 0

    func beginIfNeeded() {
        beginCallCount += 1
    }

    func markPhaseIfNeeded(_ phase: String) {}

    func completeIfNeeded(openedBrowserId: String, usedFallback: Bool) -> Duration? {
        nil
    }
}

private final class TrackingDefaultBrowserManager: DefaultBrowserStatusChecking {
    private let resolutions: [DefaultBrowserManager.Resolution]
    private var currentIndex = 0

    init(resolutions: [DefaultBrowserManager.Resolution]) {
        self.resolutions = resolutions
    }

    func checkStatus() -> DefaultBrowserManager.Resolution {
        let safeIndex = min(currentIndex, resolutions.count - 1)
        let resolution = resolutions[safeIndex]
        currentIndex += 1
        return resolution
    }
}
