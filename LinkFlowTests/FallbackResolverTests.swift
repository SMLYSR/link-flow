import XCTest
@testable import LinkFlow

final class FallbackResolverTests: XCTestCase {
    func testConfiguredFallbackAvailableUsesConfiguredBrowser() {
        let chrome = makeBrowser(
            id: "com.google.Chrome",
            name: "Chrome",
            path: "/Applications/Google Chrome.app"
        )
        let resolver = FallbackResolver(
            fileChecker: StubFileChecker(existingPaths: [chrome.path.path])
        )
        let configuration = AppConfiguration(
            fallback: FallbackConfig(
                fallbackBrowserId: chrome.id,
                fallbackProfileId: "Profile 1"
            )
        )

        let resolution = resolver.resolve(
            configuration: configuration,
            availableBrowsers: [chrome]
        )

        XCTAssertEqual(resolution.status, .available)
        XCTAssertFalse(resolution.requiresAttention)
        XCTAssertEqual(resolution.effectiveFallback.fallbackBrowserId, chrome.id)
        XCTAssertEqual(resolution.effectiveFallback.fallbackProfileId, "Profile 1")
        XCTAssertNil(resolution.unavailableBrowserId)
    }

    func testMissingConfiguredFallbackUsesSafariAndRequiresAttention() {
        let chrome = makeBrowser(
            id: "com.google.Chrome",
            name: "Chrome",
            path: "/Applications/Google Chrome.app"
        )
        let safari = makeBrowser(
            id: FallbackConfig.safariBrowserId,
            name: "Safari",
            path: "/Applications/Safari.app"
        )
        let resolver = FallbackResolver(
            fileChecker: StubFileChecker(existingPaths: [safari.path.path])
        )
        let configuration = AppConfiguration(
            fallback: FallbackConfig(fallbackBrowserId: chrome.id)
        )

        let resolution = resolver.resolve(
            configuration: configuration,
            availableBrowsers: [chrome, safari]
        )

        XCTAssertEqual(resolution.status, .configuredBrowserUnavailable)
        XCTAssertTrue(resolution.requiresAttention)
        XCTAssertEqual(
            resolution.effectiveFallback.fallbackBrowserId,
            FallbackConfig.safariBrowserId
        )
        XCTAssertNil(resolution.effectiveFallback.fallbackProfileId)
        XCTAssertEqual(resolution.unavailableBrowserId, chrome.id)
    }

    func testMissingSafariReportsUnavailableForMenuBarStatus() {
        let chrome = makeBrowser(
            id: "com.google.Chrome",
            name: "Chrome",
            path: "/Applications/Google Chrome.app"
        )
        let resolver = FallbackResolver(fileChecker: StubFileChecker(existingPaths: []))
        let configuration = AppConfiguration(
            fallback: FallbackConfig(fallbackBrowserId: chrome.id)
        )

        let resolution = resolver.resolve(
            configuration: configuration,
            availableBrowsers: [chrome]
        )

        XCTAssertEqual(resolution.status, .safariUnavailable)
        XCTAssertTrue(resolution.requiresAttention)
        XCTAssertEqual(
            resolution.effectiveFallback.fallbackBrowserId,
            FallbackConfig.safariBrowserId
        )
        XCTAssertEqual(resolution.unavailableBrowserId, chrome.id)
    }

    private func makeBrowser(
        id: String,
        name: String,
        path: String
    ) -> DetectedBrowser {
        DetectedBrowser(
            id: id,
            name: name,
            path: URL(fileURLWithPath: path)
        )
    }
}

private struct StubFileChecker: BrowserFileChecking {
    let existingPaths: Set<String>

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path)
    }
}
