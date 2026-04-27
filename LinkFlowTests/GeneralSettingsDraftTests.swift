import XCTest
@testable import LinkFlow

final class GeneralSettingsDraftTests: XCTestCase {
    func testMakeDraftUsesConfigurationValues() {
        let configuration = AppConfiguration(
            fallback: FallbackConfig(
                fallbackBrowserId: "com.google.Chrome",
                fallbackProfileId: "Profile 2"
            ),
            isInterceptionEnabled: false,
            recentURLLimit: 80
        )
        let browsers = [
            DetectedBrowser(
                id: "com.google.Chrome",
                name: "Chrome",
                path: URL(fileURLWithPath: "/Applications/Google Chrome.app"),
                profiles: [
                    BrowserProfile(id: "Profile 1", displayName: "个人"),
                    BrowserProfile(id: "Profile 2", displayName: "工作")
                ]
            )
        ]

        let draft = GeneralSettingsDraft.makeDraft(
            configuration: configuration,
            availableBrowsers: browsers
        )

        XCTAssertEqual(draft.fallbackBrowserId, "com.google.Chrome")
        XCTAssertEqual(draft.fallbackProfileId, "Profile 2")
        XCTAssertFalse(draft.isInterceptionEnabled)
        XCTAssertEqual(draft.recentURLLimit, 80)
    }

    func testSelectingBrowserWithoutProfilesClearsFallbackProfile() {
        var draft = GeneralSettingsDraft(
            fallbackBrowserId: "com.google.Chrome",
            fallbackProfileId: "Profile 1",
            isInterceptionEnabled: true,
            recentURLLimit: 50
        )
        let browsers = [
            DetectedBrowser(
                id: "com.apple.Safari",
                name: "Safari",
                path: URL(fileURLWithPath: "/Applications/Safari.app")
            )
        ]

        draft.selectFallbackBrowser("com.apple.Safari", availableBrowsers: browsers)

        XCTAssertEqual(draft.fallbackBrowserId, "com.apple.Safari")
        XCTAssertNil(draft.fallbackProfileId)
    }

    func testApplyingUpdatesFallbackInterceptionAndRecentLimit() {
        let configuration = AppConfiguration()
        let draft = GeneralSettingsDraft(
            fallbackBrowserId: "com.brave.Browser",
            fallbackProfileId: "Profile 3",
            isInterceptionEnabled: false,
            recentURLLimit: 25
        )

        let updatedConfiguration = draft.applying(to: configuration)

        XCTAssertEqual(updatedConfiguration.fallback.fallbackBrowserId, "com.brave.Browser")
        XCTAssertEqual(updatedConfiguration.fallback.fallbackProfileId, "Profile 3")
        XCTAssertFalse(updatedConfiguration.isInterceptionEnabled)
        XCTAssertEqual(updatedConfiguration.recentURLLimit, 25)
    }

    func testReconcileSelectionFallsBackToFirstAvailableBrowser() {
        var draft = GeneralSettingsDraft(
            fallbackBrowserId: "missing.browser",
            fallbackProfileId: "Profile 9",
            isInterceptionEnabled: true,
            recentURLLimit: 0
        )
        let browsers = [
            DetectedBrowser(
                id: "com.google.Chrome",
                name: "Chrome",
                path: URL(fileURLWithPath: "/Applications/Google Chrome.app"),
                profiles: [
                    BrowserProfile(id: "Default", displayName: "默认", isDefault: true)
                ]
            )
        ]

        draft.reconcileSelection(availableBrowsers: browsers)

        XCTAssertEqual(draft.fallbackBrowserId, "com.google.Chrome")
        XCTAssertEqual(draft.fallbackProfileId, "Default")
        XCTAssertEqual(draft.recentURLLimit, 1)
    }

    func testSynchronizedDraftPreservesUnsavedFallbackSelectionDuringInventoryRefresh() {
        let configuration = AppConfiguration(
            fallback: FallbackConfig(fallbackBrowserId: "com.apple.Safari")
        )
        let browsers = [
            DetectedBrowser(
                id: "com.google.Chrome",
                name: "Chrome",
                path: URL(fileURLWithPath: "/Applications/Google Chrome.app"),
                profiles: [
                    BrowserProfile(id: "Profile 1", displayName: "个人"),
                    BrowserProfile(id: "Profile 2", displayName: "工作")
                ]
            ),
            DetectedBrowser(
                id: "com.apple.Safari",
                name: "Safari",
                path: URL(fileURLWithPath: "/Applications/Safari.app")
            )
        ]
        let currentDraft = GeneralSettingsDraft(
            fallbackBrowserId: "com.google.Chrome",
            fallbackProfileId: "Profile 2",
            isInterceptionEnabled: true,
            recentURLLimit: 50
        )

        let synchronizedDraft = GeneralSettingsDraft.synchronizedDraft(
            currentDraft: currentDraft,
            configuration: configuration,
            availableBrowsers: browsers
        )

        XCTAssertEqual(synchronizedDraft.fallbackBrowserId, "com.google.Chrome")
        XCTAssertEqual(synchronizedDraft.fallbackProfileId, "Profile 2")
    }
}
