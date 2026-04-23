import XCTest
@testable import LinkFlow

final class URLDispatcherBoundaryTests: XCTestCase {
    private let testURLString = "https://example.com/path?q=1"

    func testURLParsingFailureCanStillOpenOriginalURLInFallbackBrowser() throws {
        let rawURLString = "file:///tmp/linkflow-p1-012.html"
        XCTAssertNil(URLParser.parse(rawURLString))

        let safari = makeBrowser(
            id: FallbackConfig.safariBrowserId,
            name: "Safari",
            path: "/Applications/Safari.app"
        )
        let recorder = BoundaryDispatchRecorder(existingPaths: [safari.path.path])
        let dispatcher = makeDispatcher(
            browsers: [safari],
            fallback: FallbackConfig(fallbackBrowserId: safari.id),
            recorder: recorder
        )

        let result = try dispatcher.dispatchFallback(rawURLString)

        XCTAssertEqual(result.method, .workspace)
        XCTAssertTrue(result.usedFallback)
        XCTAssertFalse(result.requiresUserAttention)
        XCTAssertEqual(result.fallbackReason, .urlParsingFailed)
        XCTAssertEqual(result.openedBrowserId, safari.id)
        XCTAssertEqual(recorder.workspaceCalls, [
            BoundaryWorkspaceCall(url: URL(string: rawURLString)!, applicationURL: safari.path)
        ])
    }

    func testMissingChromiumProfileUsesDefaultProfile() throws {
        let chrome = DetectedBrowser(
            id: "com.google.Chrome",
            name: "Chrome",
            path: URL(fileURLWithPath: "/Applications/Google Chrome.app"),
            profiles: [
                BrowserProfile(id: "Default", displayName: "Personal", isDefault: true),
                BrowserProfile(id: "Profile 1", displayName: "Work")
            ]
        )
        let recorder = BoundaryDispatchRecorder(existingPaths: [chrome.path.path])
        let dispatcher = makeDispatcher(
            browsers: [chrome],
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(
                targetBrowserId: chrome.id,
                targetProfileId: "Deleted Profile"
            )
        )

        XCTAssertEqual(result.method, .process)
        XCTAssertEqual(result.openedProfileId, "Default")
        XCTAssertEqual(recorder.processArguments, [
            [
                "-na",
                chrome.path.path,
                "--args",
                "--profile-directory=Default",
                testURLString
            ]
        ])
    }

    private func makeDispatcher(
        browsers: [DetectedBrowser],
        fallback: FallbackConfig = FallbackConfig(),
        recorder: BoundaryDispatchRecorder
    ) -> URLDispatcher {
        URLDispatcher(
            availableBrowsers: browsers,
            fallback: fallback,
            fileChecker: recorder,
            workspaceOpener: recorder,
            processLauncher: recorder
        )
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

private struct BoundaryWorkspaceCall: Equatable {
    let url: URL
    let applicationURL: URL
}

private final class BoundaryDispatchRecorder: BrowserFileChecking,
    WorkspaceURLOpening,
    BrowserProcessLaunching {
    private let existingPaths: Set<String>
    private(set) var workspaceCalls: [BoundaryWorkspaceCall] = []
    private(set) var processArguments: [[String]] = []

    init(existingPaths: Set<String>) {
        self.existingPaths = existingPaths
    }

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path)
    }

    func open(_ url: URL, withApplicationAt applicationURL: URL) throws {
        workspaceCalls.append(
            BoundaryWorkspaceCall(url: url, applicationURL: applicationURL)
        )
    }

    func launchOpen(arguments: [String]) throws {
        processArguments.append(arguments)
    }
}
