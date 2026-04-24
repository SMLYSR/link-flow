import XCTest
@testable import LinkFlow

final class BrowserScannerTests: XCTestCase {
    private let chromeURL = URL(fileURLWithPath: "/Applications/Google Chrome.app")
    private let safariURL = URL(fileURLWithPath: "/Applications/Safari.app")
    private let xcodeURL = URL(fileURLWithPath: "/Applications/Xcode.app")
    private let mailURL = URL(fileURLWithPath: "/System/Applications/Mail.app")
    private let linkFlowURL = URL(fileURLWithPath: "/Applications/LinkFlow.app")
    private let arcURL = URL(fileURLWithPath: "/Applications/Arc.app")

    func testScanInstalledBrowsersReturnsHTTPSAndHTMLIntersectionOnly() {
        let scanner = makeScanner(
            httpsApplications: [chromeURL, safariURL, mailURL],
            htmlApplications: [xcodeURL, chromeURL, safariURL]
        )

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
        XCTAssertEqual(browsers.first?.icon, Data([1, 2, 3]))
    }

    func testScanInstalledBrowsersCanDeferIconLoadingForIdleMemoryBudget() {
        let scanner = makeScanner(
            httpsApplications: [chromeURL, safariURL],
            htmlApplications: [chromeURL, safariURL]
        )

        let browsers = scanner.scanInstalledBrowsers(iconLoadingMode: .deferred)

        XCTAssertEqual(browsers.map(\.id), [
            "com.google.Chrome",
            FallbackConfig.safariBrowserId
        ])
        XCTAssertTrue(browsers.allSatisfy { $0.icon == nil })
    }

    func testScanInstalledBrowsersExcludesLinkFlowItself() {
        let scanner = makeScanner(
            httpsApplications: [linkFlowURL, chromeURL],
            htmlApplications: [linkFlowURL, chromeURL],
            excludedBundleId: "com.linkflow.app"
        )

        let browsers = scanner.scanInstalledBrowsers()

        XCTAssertEqual(browsers.map(\.id), ["com.google.Chrome"])
    }

    func testScanInstalledBrowsersFiltersHTMLOnlyApplications() {
        let scanner = makeScanner(
            httpsApplications: [chromeURL],
            htmlApplications: [xcodeURL, chromeURL]
        )

        XCTAssertEqual(scanner.scanInstalledBrowsers().map(\.id), ["com.google.Chrome"])
    }

    func testScanInstalledBrowsersDeduplicatesByBundleId() {
        let duplicateChromeURL = URL(fileURLWithPath: "/Applications/Chrome Copy.app")
        let scanner = makeScanner(
            httpsApplications: [chromeURL, duplicateChromeURL],
            htmlApplications: [chromeURL, duplicateChromeURL],
            metadata: [
                chromeURL: BrowserScanner.ApplicationMetadata(
                    bundleId: "com.google.Chrome",
                    name: "Google Chrome",
                    iconData: nil
                ),
                duplicateChromeURL: BrowserScanner.ApplicationMetadata(
                    bundleId: "com.google.Chrome",
                    name: "Chrome Copy",
                    iconData: nil
                )
            ]
        )

        let browsers = scanner.scanInstalledBrowsers()

        XCTAssertEqual(browsers.map(\.id), ["com.google.Chrome"])
        XCTAssertEqual(browsers.map(\.name), ["Google Chrome"])
    }

    func testBrowserLookupUsesIntersectionScan() {
        let scanner = makeScanner(
            httpsApplications: [chromeURL, mailURL],
            htmlApplications: [chromeURL, xcodeURL]
        )

        XCTAssertEqual(scanner.browser(for: "com.google.Chrome")?.path, chromeURL)
        XCTAssertNil(scanner.browser(for: "com.apple.dt.Xcode"))
        XCTAssertNil(scanner.browser(for: "com.apple.mail"))
    }

    func testScanInstalledBrowsersAttachesParsedChromiumProfiles() {
        let chromeProfile = BrowserProfile(
            id: "Profile 1",
            displayName: "Work",
            isDefault: true
        )
        let scanner = makeScanner(
            httpsApplications: [chromeURL],
            htmlApplications: [chromeURL],
            profilesByBrowserId: [
                "com.google.Chrome": [chromeProfile]
            ]
        )

        XCTAssertEqual(scanner.scanInstalledBrowsers().first?.profiles, [chromeProfile])
    }

    func testScanInstalledBrowsersKeepsArcProfilesEmpty() {
        let arcProfile = BrowserProfile(
            id: "Profile 1",
            displayName: "Ignored",
            isDefault: true
        )
        let scanner = makeScanner(
            httpsApplications: [arcURL],
            htmlApplications: [arcURL],
            profilesByBrowserId: [
                "company.thebrowser.Browser": [arcProfile]
            ]
        )

        let arc = scanner.scanInstalledBrowsers().first

        XCTAssertEqual(arc?.id, "company.thebrowser.Browser")
        XCTAssertEqual(arc?.name, "Arc")
        XCTAssertEqual(arc?.profiles, [])
    }

    func testScanInstalledBrowsersReturnsChromeSafariAndArcWhenTheyCoexist() {
        let chromeProfile = BrowserProfile(
            id: "Profile 1",
            displayName: "Work",
            isDefault: true
        )
        let scanner = makeScanner(
            httpsApplications: [chromeURL, safariURL, arcURL],
            htmlApplications: [chromeURL, safariURL, arcURL],
            profilesByBrowserId: [
                "com.google.Chrome": [chromeProfile],
                "company.thebrowser.Browser": [
                    BrowserProfile(
                        id: "Profile 9",
                        displayName: "Should Stay Ignored",
                        isDefault: true
                    )
                ]
            ]
        )

        let browsers = scanner.scanInstalledBrowsers(iconLoadingMode: .deferred)

        XCTAssertEqual(
            browsers.map(\.id),
            [
                "com.google.Chrome",
                FallbackConfig.safariBrowserId,
                "company.thebrowser.Browser"
            ]
        )
        XCTAssertEqual(
            browsers.map(\.name),
            ["Google Chrome", "Safari", "Arc"]
        )
        XCTAssertEqual(browsers[0].profiles, [chromeProfile])
        XCTAssertEqual(browsers[1].profiles, [])
        XCTAssertEqual(browsers[2].profiles, [])
        XCTAssertTrue(browsers.allSatisfy { $0.icon == nil })
    }

    private func makeScanner(
        httpsApplications: [URL],
        htmlApplications: [URL],
        excludedBundleId: String = "com.linkflow.app",
        metadata: [URL: BrowserScanner.ApplicationMetadata]? = nil,
        profilesByBrowserId: [String: [BrowserProfile]] = [:]
    ) -> BrowserScanner {
        BrowserScanner(
            discovery: StubBrowserApplicationDiscovery(
                httpsApplications: httpsApplications,
                htmlApplications: htmlApplications
            ),
            metadataProvider: StubBrowserApplicationMetadataProvider(
                metadataByURL: metadata ?? defaultMetadata()
            ),
            profileParser: StubBrowserProfileParser(
                profilesByBrowserId: profilesByBrowserId
            ),
            excludedBundleId: excludedBundleId
        )
    }

    private func defaultMetadata() -> [URL: BrowserScanner.ApplicationMetadata] {
        [
            chromeURL: BrowserScanner.ApplicationMetadata(
                bundleId: "com.google.Chrome",
                name: "Google Chrome",
                iconData: Data([1, 2, 3])
            ),
            safariURL: BrowserScanner.ApplicationMetadata(
                bundleId: FallbackConfig.safariBrowserId,
                name: "Safari",
                iconData: Data([4, 5, 6])
            ),
            xcodeURL: BrowserScanner.ApplicationMetadata(
                bundleId: "com.apple.dt.Xcode",
                name: "Xcode",
                iconData: nil
            ),
            mailURL: BrowserScanner.ApplicationMetadata(
                bundleId: "com.apple.mail",
                name: "Mail",
                iconData: nil
            ),
            linkFlowURL: BrowserScanner.ApplicationMetadata(
                bundleId: "com.linkflow.app",
                name: "LinkFlow",
                iconData: nil
            ),
            arcURL: BrowserScanner.ApplicationMetadata(
                bundleId: "company.thebrowser.Browser",
                name: "Arc",
                iconData: Data([7, 8, 9])
            )
        ]
    }
}

private struct StubBrowserApplicationDiscovery: BrowserApplicationDiscovering {
    let httpsApplications: [URL]
    let htmlApplications: [URL]

    func applicationURLsSupportingHTTPS() -> [URL] {
        httpsApplications
    }

    func applicationURLsSupportingHTMLDocuments() -> [URL] {
        htmlApplications
    }
}

private struct StubBrowserApplicationMetadataProvider: BrowserApplicationMetadataProviding {
    let metadataByURL: [URL: BrowserScanner.ApplicationMetadata]

    func metadata(for appURL: URL) -> BrowserScanner.ApplicationMetadata? {
        metadataByURL[appURL]
    }
}

private struct StubBrowserProfileParser: BrowserProfileParsing {
    let profilesByBrowserId: [String: [BrowserProfile]]

    func profiles(for browserId: String) -> [BrowserProfile] {
        profilesByBrowserId[browserId] ?? []
    }
}
