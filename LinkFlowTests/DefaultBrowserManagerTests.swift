import Combine
import XCTest
@testable import LinkFlow

final class DefaultBrowserManagerTests: XCTestCase {
    private var cancellables: Set<AnyCancellable> = []

    func testCurrentDefaultBrowserDoesNotRequireGuide() {
        let linkFlowURL = URL(fileURLWithPath: "/Applications/LinkFlow.app")
        let manager = DefaultBrowserManager(
            bundleURL: linkFlowURL,
            browserResolver: StubDefaultBrowserResolver(defaultBrowserURL: linkFlowURL)
        )

        let resolution = manager.checkStatus()

        XCTAssertEqual(resolution.status, .currentDefault)
        XCTAssertFalse(resolution.requiresGuide)
        XCTAssertEqual(resolution.currentDefaultBrowserURL, linkFlowURL)
    }

    func testNonDefaultBrowserRequiresGuide() {
        let linkFlowURL = URL(fileURLWithPath: "/Applications/LinkFlow.app")
        let safariURL = URL(fileURLWithPath: "/Applications/Safari.app")
        let manager = DefaultBrowserManager(
            bundleURL: linkFlowURL,
            browserResolver: StubDefaultBrowserResolver(defaultBrowserURL: safariURL)
        )

        let resolution = manager.checkStatus()

        XCTAssertEqual(resolution.status, .notDefault)
        XCTAssertTrue(resolution.requiresGuide)
        XCTAssertEqual(resolution.currentDefaultBrowserURL, safariURL)
        XCTAssertEqual(resolution.guideURL, DefaultBrowserManager.defaultGuideURL)
    }

    func testUnableToDetermineDefaultBrowserRequiresGuide() {
        let manager = DefaultBrowserManager(
            bundleURL: URL(fileURLWithPath: "/Applications/LinkFlow.app"),
            browserResolver: StubDefaultBrowserResolver(defaultBrowserURL: nil)
        )

        let resolution = manager.checkStatus()

        XCTAssertEqual(resolution.status, .unableToDetermine)
        XCTAssertTrue(resolution.requiresGuide)
        XCTAssertNil(resolution.currentDefaultBrowserURL)
    }

    func testDefaultBrowserRevocationIsDetectedOnNextCheck() {
        let linkFlowURL = URL(fileURLWithPath: "/Applications/LinkFlow.app")
        let resolver = MutableDefaultBrowserResolver(defaultBrowserURL: linkFlowURL)
        let manager = DefaultBrowserManager(
            bundleURL: linkFlowURL,
            browserResolver: resolver
        )

        XCTAssertEqual(manager.checkStatus().status, .currentDefault)

        resolver.defaultBrowserURL = URL(fileURLWithPath: "/Applications/Safari.app")

        let resolution = manager.checkStatus()
        XCTAssertEqual(resolution.status, .notDefault)
        XCTAssertTrue(resolution.requiresGuide)
    }

    func testAppDelegateRefreshesDefaultBrowserStatusOnBecomeActive() {
        let linkFlowURL = URL(fileURLWithPath: "/Applications/LinkFlow.app")
        let manager = TrackingDefaultBrowserManager(resolutions: [
            DefaultBrowserManager.Resolution(
                status: .currentDefault,
                currentDefaultBrowserURL: linkFlowURL,
                guideURL: DefaultBrowserManager.defaultGuideURL
            ),
            DefaultBrowserManager.Resolution(
                status: .notDefault,
                currentDefaultBrowserURL: URL(fileURLWithPath: "/Applications/Safari.app"),
                guideURL: DefaultBrowserManager.defaultGuideURL
            )
        ])
        let delegate = AppDelegate(defaultBrowserManager: manager)

        delegate.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))
        delegate.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))

        XCTAssertEqual(manager.checkCallCount, 2)
        XCTAssertEqual(delegate.defaultBrowserResolution?.status, .notDefault)
        XCTAssertTrue(delegate.defaultBrowserResolution?.requiresGuide == true)
    }

    func testAppDelegatePublishesDefaultBrowserStatusChangesForUIUpdates() {
        let linkFlowURL = URL(fileURLWithPath: "/Applications/LinkFlow.app")
        let manager = TrackingDefaultBrowserManager(resolutions: [
            DefaultBrowserManager.Resolution(
                status: .currentDefault,
                currentDefaultBrowserURL: linkFlowURL,
                guideURL: DefaultBrowserManager.defaultGuideURL
            ),
            DefaultBrowserManager.Resolution(
                status: .notDefault,
                currentDefaultBrowserURL: URL(fileURLWithPath: "/Applications/Safari.app"),
                guideURL: DefaultBrowserManager.defaultGuideURL
            )
        ])
        let delegate = AppDelegate(defaultBrowserManager: manager)
        let expectation = expectation(description: "Publishes default browser status changes")
        expectation.expectedFulfillmentCount = 1
        var publishedStatuses: [DefaultBrowserManager.Status] = []

        delegate.$defaultBrowserResolution
            .compactMap { $0?.status }
            .sink { status in
                publishedStatuses.append(status)

                if publishedStatuses.count == 2 {
                    expectation.fulfill()
                }
            }
            .store(in: &cancellables)

        delegate.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))
        delegate.applicationDidBecomeActive(Notification(name: NSApplication.didBecomeActiveNotification))

        wait(for: [expectation], timeout: 1.0)
        XCTAssertEqual(publishedStatuses, [.currentDefault, .notDefault])
    }

    func testOpenDefaultBrowserGuideOpensResolvedURLAfterConfirmation() {
        let guideURL = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension")!
        let delegate = AppDelegate(
            defaultBrowserManager: TrackingDefaultBrowserManager(resolutions: [
                DefaultBrowserManager.Resolution(
                    status: .notDefault,
                    currentDefaultBrowserURL: URL(fileURLWithPath: "/Applications/Safari.app"),
                    guideURL: guideURL
                )
            ]),
            defaultBrowserGuidePrompter: { true },
            defaultBrowserGuideOpener: { openedURL in
                XCTAssertEqual(openedURL, guideURL)
            }
        )
        delegate.defaultBrowserResolution = DefaultBrowserManager.Resolution(
            status: .notDefault,
            currentDefaultBrowserURL: URL(fileURLWithPath: "/Applications/Safari.app"),
            guideURL: guideURL
        )

        delegate.openDefaultBrowserGuide()
    }

    func testOpenDefaultBrowserGuideDoesNotOpenURLWhenConfirmationCancelled() {
        let delegate = AppDelegate(
            defaultBrowserManager: TrackingDefaultBrowserManager(resolutions: [
                DefaultBrowserManager.Resolution(
                    status: .notDefault,
                    currentDefaultBrowserURL: URL(fileURLWithPath: "/Applications/Safari.app"),
                    guideURL: DefaultBrowserManager.defaultGuideURL
                )
            ]),
            defaultBrowserGuidePrompter: { false },
            defaultBrowserGuideOpener: { _ in
                XCTFail("System Settings should not open when the user cancels the confirmation alert")
            }
        )
        delegate.defaultBrowserResolution = DefaultBrowserManager.Resolution(
            status: .notDefault,
            currentDefaultBrowserURL: URL(fileURLWithPath: "/Applications/Safari.app"),
            guideURL: DefaultBrowserManager.defaultGuideURL
        )

        delegate.openDefaultBrowserGuide()
    }
}

private struct StubDefaultBrowserResolver: DefaultBrowserResolving {
    let defaultBrowserURL: URL?

    func applicationURL(toOpen url: URL) -> URL? {
        defaultBrowserURL
    }
}

private final class MutableDefaultBrowserResolver: DefaultBrowserResolving {
    var defaultBrowserURL: URL?

    init(defaultBrowserURL: URL?) {
        self.defaultBrowserURL = defaultBrowserURL
    }

    func applicationURL(toOpen url: URL) -> URL? {
        defaultBrowserURL
    }
}

private final class TrackingDefaultBrowserManager: DefaultBrowserStatusChecking {
    private var queuedResolutions: [DefaultBrowserManager.Resolution]
    private(set) var checkCallCount = 0

    init(resolutions: [DefaultBrowserManager.Resolution]) {
        queuedResolutions = resolutions
    }

    func checkStatus() -> DefaultBrowserManager.Resolution {
        checkCallCount += 1

        if queuedResolutions.count > 1 {
            return queuedResolutions.removeFirst()
        }

        return queuedResolutions[0]
    }
}
