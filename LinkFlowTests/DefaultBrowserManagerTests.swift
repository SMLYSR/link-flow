import XCTest
@testable import LinkFlow

final class DefaultBrowserManagerTests: XCTestCase {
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
