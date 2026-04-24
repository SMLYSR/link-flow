import XCTest
@testable import LinkFlow

final class URLDispatcherTests: XCTestCase {
    private let testURLString = "https://example.com/path?q=1"

    func testUD01_chromeProfileUsesProcessArguments() throws {
        let chrome = makeBrowser(
            id: "com.google.Chrome",
            name: "Chrome",
            path: "/Applications/Google Chrome.app"
        )
        let recorder = DispatchRecorder(existingPaths: [chrome.path.path])
        let dispatcher = makeDispatcher(
            browsers: [chrome],
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(
                targetBrowserId: chrome.id,
                targetProfileId: "Profile 1"
            )
        )

        XCTAssertEqual(result.method, .process)
        XCTAssertFalse(result.usedFallback)
        XCTAssertEqual(result.openedBrowserId, chrome.id)
        XCTAssertEqual(result.openedProfileId, "Profile 1")
        XCTAssertEqual(recorder.processArguments, [
            [
                "-na",
                chrome.path.path,
                "--args",
                "--profile-directory=Profile 1",
                testURLString
            ]
        ])
        XCTAssertTrue(recorder.workspaceCalls.isEmpty)
    }

    func testUD02_safariWithoutProfileUsesWorkspaceOpen() throws {
        let safari = makeBrowser(
            id: FallbackConfig.safariBrowserId,
            name: "Safari",
            path: "/Applications/Safari.app"
        )
        let recorder = DispatchRecorder(existingPaths: [safari.path.path])
        let dispatcher = makeDispatcher(
            browsers: [safari],
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(targetBrowserId: safari.id)
        )

        XCTAssertEqual(result.method, .workspace)
        XCTAssertFalse(result.usedFallback)
        XCTAssertEqual(result.openedBrowserId, safari.id)
        XCTAssertNil(result.openedProfileId)
        XCTAssertEqual(recorder.workspaceCalls, [
            WorkspaceCall(url: URL(string: testURLString)!, applicationURL: safari.path)
        ])
        XCTAssertTrue(recorder.processArguments.isEmpty)
    }

    func testUD03_arcProfileIsIgnoredAndUsesWorkspaceOpen() throws {
        let arc = makeBrowser(
            id: "company.thebrowser.Browser",
            name: "Arc",
            path: "/Applications/Arc.app"
        )
        let recorder = DispatchRecorder(existingPaths: [arc.path.path])
        let dispatcher = makeDispatcher(
            browsers: [arc],
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(
                targetBrowserId: arc.id,
                targetProfileId: "Profile 1"
            )
        )

        XCTAssertEqual(result.method, .workspace)
        XCTAssertEqual(result.openedBrowserId, arc.id)
        XCTAssertNil(result.openedProfileId)
        XCTAssertEqual(recorder.workspaceCalls, [
            WorkspaceCall(url: URL(string: testURLString)!, applicationURL: arc.path)
        ])
        XCTAssertTrue(recorder.processArguments.isEmpty)
    }

    func testUD04_missingTargetUsesConfiguredFallback() throws {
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
        let recorder = DispatchRecorder(existingPaths: [safari.path.path])
        let dispatcher = makeDispatcher(
            browsers: [chrome, safari],
            fallback: FallbackConfig(fallbackBrowserId: safari.id),
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(targetBrowserId: chrome.id)
        )

        XCTAssertEqual(result.method, .workspace)
        XCTAssertTrue(result.usedFallback)
        XCTAssertTrue(result.requiresUserAttention)
        XCTAssertEqual(result.fallbackReason, .targetUnavailable)
        XCTAssertEqual(result.requestedBrowserId, chrome.id)
        XCTAssertEqual(result.openedBrowserId, safari.id)
        XCTAssertEqual(recorder.workspaceCalls, [
            WorkspaceCall(url: URL(string: testURLString)!, applicationURL: safari.path)
        ])
    }

    func testUD05_missingFallbackHardFallsBackToSafari() throws {
        let chrome = makeBrowser(
            id: "com.google.Chrome",
            name: "Chrome",
            path: "/Applications/Google Chrome.app"
        )
        let edge = makeBrowser(
            id: "com.microsoft.edgemac",
            name: "Microsoft Edge",
            path: "/Applications/Microsoft Edge.app"
        )
        let safari = makeBrowser(
            id: FallbackConfig.safariBrowserId,
            name: "Safari",
            path: "/Applications/Safari.app"
        )
        let recorder = DispatchRecorder(existingPaths: [safari.path.path])
        let dispatcher = makeDispatcher(
            browsers: [chrome, edge, safari],
            fallback: FallbackConfig(fallbackBrowserId: edge.id),
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(targetBrowserId: chrome.id)
        )

        XCTAssertEqual(result.method, .workspace)
        XCTAssertTrue(result.usedFallback)
        XCTAssertTrue(result.requiresUserAttention)
        XCTAssertEqual(result.fallbackReason, .fallbackUnavailable)
        XCTAssertEqual(result.requestedBrowserId, chrome.id)
        XCTAssertEqual(result.openedBrowserId, safari.id)
        XCTAssertEqual(recorder.workspaceCalls, [
            WorkspaceCall(url: URL(string: testURLString)!, applicationURL: safari.path)
        ])
    }

    func testRouteFallbackOpensConfiguredFallback() throws {
        let safari = makeBrowser(
            id: FallbackConfig.safariBrowserId,
            name: "Safari",
            path: "/Applications/Safari.app"
        )
        let recorder = DispatchRecorder(existingPaths: [safari.path.path])
        let dispatcher = makeDispatcher(
            browsers: [safari],
            fallback: FallbackConfig(fallbackBrowserId: safari.id),
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(
                targetBrowserId: safari.id,
                isFallback: true
            )
        )

        XCTAssertEqual(result.method, .workspace)
        XCTAssertTrue(result.usedFallback)
        XCTAssertFalse(result.requiresUserAttention)
        XCTAssertEqual(result.fallbackReason, .routeFallback)
        XCTAssertEqual(result.openedBrowserId, safari.id)
        XCTAssertEqual(recorder.workspaceCalls, [
            WorkspaceCall(url: URL(string: testURLString)!, applicationURL: safari.path)
        ])
    }

    func testDispatchCanResolveTargetBrowserWithoutPreloadedInventory() throws {
        let chrome = makeBrowser(
            id: "com.google.Chrome",
            name: "Chrome",
            path: "/Applications/Google Chrome.app"
        )
        let recorder = DispatchRecorder(existingPaths: [chrome.path.path])
        let dispatcher = URLDispatcher(
            availableBrowsers: [],
            fallback: FallbackConfig(),
            fileChecker: recorder,
            workspaceOpener: recorder,
            processLauncher: recorder,
            browserResolver: StubInstalledBrowserResolver(browser: chrome)
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(targetBrowserId: chrome.id)
        )

        XCTAssertEqual(result.openedBrowserId, chrome.id)
        XCTAssertEqual(result.method, .workspace)
        XCTAssertEqual(recorder.workspaceCalls, [
            WorkspaceCall(url: URL(string: testURLString)!, applicationURL: chrome.path)
        ])
    }

    private func makeDispatcher(
        browsers: [DetectedBrowser],
        fallback: FallbackConfig = FallbackConfig(),
        recorder: DispatchRecorder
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
        targetProfileId: String? = nil,
        isFallback: Bool = false
    ) -> RouterEngine.RouteResult {
        RouterEngine.RouteResult(
            matchedRule: nil,
            targetBrowserId: targetBrowserId,
            targetProfileId: targetProfileId,
            isFallback: isFallback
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

private struct WorkspaceCall: Equatable {
    let url: URL
    let applicationURL: URL
}

private struct StubInstalledBrowserResolver: InstalledBrowserResolving {
    let browser: DetectedBrowser?

    func browser(for bundleId: String) -> DetectedBrowser? {
        guard browser?.id == bundleId else {
            return nil
        }

        return browser
    }
}

private final class DispatchRecorder: BrowserFileChecking,
    WorkspaceURLOpening,
    BrowserProcessLaunching {
    private let existingPaths: Set<String>
    private(set) var workspaceCalls: [WorkspaceCall] = []
    private(set) var processArguments: [[String]] = []

    init(existingPaths: Set<String>) {
        self.existingPaths = existingPaths
    }

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path)
    }

    func open(_ url: URL, withApplicationAt applicationURL: URL) throws {
        workspaceCalls.append(
            WorkspaceCall(url: url, applicationURL: applicationURL)
        )
    }

    func launchOpen(arguments: [String]) throws {
        processArguments.append(arguments)
    }
}
