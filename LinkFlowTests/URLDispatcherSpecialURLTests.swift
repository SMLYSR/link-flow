import XCTest
@testable import LinkFlow

final class URLDispatcherSpecialURLTests: XCTestCase {
    func testDispatchEncodesRawURLContainingChineseAndSpacesForWorkspaceOpen() throws {
        let safari = makeBrowser(
            id: FallbackConfig.safariBrowserId,
            name: "Safari",
            path: "/Applications/Safari.app"
        )
        let rawURLString = "https://example.com/路径 with space?q=中文 空格"
        let recorder = DispatchRecorder(existingPaths: [safari.path.path])
        let dispatcher = makeDispatcher(
            browsers: [safari],
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            rawURLString,
            routeResult: makeRouteResult(targetBrowserId: safari.id)
        )

        XCTAssertEqual(result.method, .workspace)
        XCTAssertEqual(result.openedBrowserId, safari.id)
        XCTAssertEqual(recorder.workspaceCalls.count, 1)
        XCTAssertEqual(
            recorder.workspaceCalls.first?.url.absoluteString,
            "https://example.com/%E8%B7%AF%E5%BE%84%20with%20space?q=%E4%B8%AD%E6%96%87%20%E7%A9%BA%E6%A0%BC"
        )
    }

    func testDispatchEncodesLongURLForChromiumProfileLaunch() throws {
        let chrome = makeBrowser(
            id: "com.google.Chrome",
            name: "Chrome",
            path: "/Applications/Google Chrome.app"
        )
        let longSegment = String(repeating: "segment-", count: 256)
        let rawURLString = "https://example.com/\(longSegment)tail?q=%E5%B7%B2%E7%BC%96%E7%A0%81"
        let recorder = DispatchRecorder(existingPaths: [chrome.path.path])
        let dispatcher = makeDispatcher(
            browsers: [chrome],
            recorder: recorder
        )

        let result = try dispatcher.dispatch(
            rawURLString,
            routeResult: makeRouteResult(
                targetBrowserId: chrome.id,
                targetProfileId: "Profile 1"
            )
        )

        XCTAssertEqual(result.method, .process)
        XCTAssertEqual(result.openedProfileId, "Profile 1")
        XCTAssertEqual(recorder.processArguments.count, 1)
        XCTAssertEqual(recorder.processArguments.first?[0...3], [
            "-na",
            chrome.path.path,
            "--args",
            "--profile-directory=Profile 1"
        ])
        XCTAssertEqual(recorder.processArguments.first?.last, rawURLString)
    }
}

private struct WorkspaceCall: Equatable {
    let url: URL
    let applicationURL: URL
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
