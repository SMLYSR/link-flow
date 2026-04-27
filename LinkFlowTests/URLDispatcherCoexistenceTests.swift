import XCTest
@testable import LinkFlow

final class URLDispatcherCoexistenceTests: XCTestCase {
    private let testURLString = "https://example.com/path?q=1"

    func testDispatchUsesExpectedHandoffForChromeSafariAndArcCoexistence() throws {
        let browsers = CoexistingBrowsers()
        let recorder = CoexistenceDispatchRecorder(
            existingPaths: [
                browsers.chrome.path.path,
                browsers.safari.path.path,
                browsers.arc.path.path
            ]
        )
        let arcSpaceOpener = CoexistenceArcSpaceOpener()
        let dispatcher = URLDispatcher(
            availableBrowsers: [browsers.chrome, browsers.safari, browsers.arc],
            fallback: FallbackConfig(),
            fileChecker: recorder,
            workspaceOpener: recorder,
            processLauncher: recorder,
            arcSpaceOpener: arcSpaceOpener
        )

        let chromeResult = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(
                targetBrowserId: browsers.chrome.id,
                targetProfileId: "Profile 1"
            )
        )
        let safariResult = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(targetBrowserId: browsers.safari.id)
        )
        let arcResult = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(
                targetBrowserId: browsers.arc.id,
                targetProfileId: "Ignored Arc Profile"
            )
        )

        assertDispatchResults(
            chromeResult: chromeResult,
            safariResult: safariResult,
            arcResult: arcResult,
            browsers: browsers
        )
        assertRecorderCalls(recorder, browsers: browsers)
        XCTAssertEqual(arcSpaceOpener.openedURLs, [URL(string: testURLString)!])
    }

    private func makeRouteResult(
        targetBrowserId: String,
        targetProfileId: String? = nil
    ) -> RouterEngine.RouteResult {
        RouterEngine.RouteResult(
            matchedRule: nil,
            targetBrowserId: targetBrowserId,
            targetProfileId: targetProfileId,
            isFallback: false
        )
    }

    private func assertDispatchResult(
        _ result: URLDispatcher.DispatchResult,
        method: URLDispatcher.DispatchMethod,
        openedBrowserId: String,
        openedProfileId: String? = nil
    ) {
        XCTAssertEqual(result.method, method)
        XCTAssertEqual(result.openedBrowserId, openedBrowserId)
        XCTAssertEqual(result.openedProfileId, openedProfileId)
    }

    private func assertDispatchResults(
        chromeResult: URLDispatcher.DispatchResult,
        safariResult: URLDispatcher.DispatchResult,
        arcResult: URLDispatcher.DispatchResult,
        browsers: CoexistingBrowsers
    ) {
        assertDispatchResult(
            chromeResult,
            method: .process,
            openedBrowserId: browsers.chrome.id,
            openedProfileId: "Profile 1"
        )
        assertDispatchResult(
            safariResult,
            method: .workspace,
            openedBrowserId: browsers.safari.id
        )
        assertDispatchResult(
            arcResult,
            method: .appleScript,
            openedBrowserId: browsers.arc.id
        )
    }

    private func assertRecorderCalls(
        _ recorder: CoexistenceDispatchRecorder,
        browsers: CoexistingBrowsers
    ) {
        XCTAssertEqual(recorder.processArguments, [
            [
                "-na",
                browsers.chrome.path.path,
                "--args",
                "--profile-directory=Profile 1",
                testURLString
            ]
        ])
        XCTAssertEqual(recorder.workspaceCalls, [
            CoexistenceWorkspaceCall(
                url: URL(string: testURLString)!,
                applicationURL: browsers.safari.path
            )
        ])
    }
}

private struct CoexistingBrowsers {
    let chrome = DetectedBrowser(
        id: "com.google.Chrome",
        name: "Chrome",
        path: URL(fileURLWithPath: "/Applications/Google Chrome.app")
    )
    let safari = DetectedBrowser(
        id: FallbackConfig.safariBrowserId,
        name: "Safari",
        path: URL(fileURLWithPath: "/Applications/Safari.app")
    )
    let arc = DetectedBrowser(
        id: "company.thebrowser.Browser",
        name: "Arc",
        path: URL(fileURLWithPath: "/Applications/Arc.app")
    )
}

private struct CoexistenceWorkspaceCall: Equatable {
    let url: URL
    let applicationURL: URL
}

private final class CoexistenceDispatchRecorder: BrowserFileChecking,
    WorkspaceURLOpening,
    BrowserProcessLaunching {
    private let existingPaths: Set<String>
    private(set) var workspaceCalls: [CoexistenceWorkspaceCall] = []
    private(set) var processArguments: [[String]] = []

    init(existingPaths: Set<String>) {
        self.existingPaths = existingPaths
    }

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path)
    }

    func open(_ url: URL, withApplicationAt applicationURL: URL) throws {
        workspaceCalls.append(
            CoexistenceWorkspaceCall(url: url, applicationURL: applicationURL)
        )
    }

    func launchOpen(arguments: [String]) throws {
        processArguments.append(arguments)
    }
}

private final class CoexistenceArcSpaceOpener: ArcSpaceOpening {
    private(set) var openedURLs: [URL] = []

    func open(_ url: URL, inCurrentSpaceOf applicationURL: URL, bundleId: String) throws {
        openedURLs.append(url)
    }
}
