import XCTest
@testable import LinkFlow

final class BrowserScannerTests: XCTestCase {
    func testHardcodedAllowedListContainsSixMainBrowserBundleIds() {
        XCTAssertEqual(
            BrowserScanner.allowedBundleIds,
            [
                "com.google.Chrome",
                "com.microsoft.edgemac",
                "com.brave.Browser",
                FallbackConfig.safariBrowserId,
                "company.thebrowser.Browser",
                "org.mozilla.firefox"
            ]
        )
    }

    func testScanInstalledBrowsersResolvesKnownBundleIds() {
        let locator = StubBrowserAppLocator(
            pathsByBundleId: [
                "com.google.Chrome": "/Applications/Google Chrome.app",
                FallbackConfig.safariBrowserId: "/Applications/Safari.app"
            ]
        )
        let scanner = BrowserScanner(appLocator: locator)

        let browsers = scanner.scanInstalledBrowsers()

        XCTAssertEqual(browsers.map(\.id), [
            "com.google.Chrome",
            FallbackConfig.safariBrowserId
        ])
        XCTAssertEqual(browsers.map(\.name), ["Google Chrome", "Safari"])
        XCTAssertEqual(
            browsers.map(\.path.path),
            ["/Applications/Google Chrome.app", "/Applications/Safari.app"]
        )
    }

    func testMissingBundleIdsAreSkipped() {
        let scanner = BrowserScanner(appLocator: StubBrowserAppLocator(pathsByBundleId: [:]))

        XCTAssertTrue(scanner.scanInstalledBrowsers().isEmpty)
        XCTAssertNil(scanner.browser(for: "com.google.Chrome"))
    }

    func testLookupRejectsUnknownBundleIdEvenWhenLocatorHasPath() {
        let scanner = BrowserScanner(
            appLocator: StubBrowserAppLocator(
                pathsByBundleId: [
                    "com.unknown.Browser": "/Applications/Unknown.app"
                ]
            )
        )

        XCTAssertNil(scanner.browser(for: "com.unknown.Browser"))
    }
}

private struct StubBrowserAppLocator: BrowserAppLocating {
    let pathsByBundleId: [String: String]

    func applicationURL(for bundleIdentifier: String) -> URL? {
        guard let path = pathsByBundleId[bundleIdentifier] else {
            return nil
        }

        return URL(fileURLWithPath: path)
    }
}
