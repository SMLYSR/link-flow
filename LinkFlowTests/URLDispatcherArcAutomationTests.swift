import XCTest
@testable import LinkFlow

final class URLDispatcherArcAutomationTests: XCTestCase {
    private let testURLString = "https://example.com/path?q=1"

    func testUD03_arcProfileIsIgnoredAndUsesAppleScriptOpen() throws {
        let arc = makeArcBrowser()
        let recorder = ArcDispatchRecorder(existingPaths: [arc.path.path])
        let arcSpaceOpener = RecordingArcSpaceOpener()
        let dispatcher = URLDispatcher(
            availableBrowsers: [arc],
            fallback: FallbackConfig(),
            fileChecker: recorder,
            workspaceOpener: recorder,
            processLauncher: recorder,
            arcSpaceOpener: arcSpaceOpener
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(
                targetBrowserId: arc.id,
                targetProfileId: "Ignored Arc Profile"
            )
        )

        XCTAssertEqual(result.method, .appleScript)
        XCTAssertEqual(result.openedBrowserId, arc.id)
        XCTAssertNil(result.openedProfileId)
        XCTAssertEqual(arcSpaceOpener.openCalls, [
            ArcOpenCall(
                url: URL(string: testURLString)!,
                applicationURL: arc.path,
                bundleId: arc.id
            )
        ])
        XCTAssertTrue(recorder.workspaceCalls.isEmpty)
        XCTAssertTrue(recorder.processArguments.isEmpty)
    }

    func testUD06_arcAutomationFailureFallsBackToWorkspaceOpen() throws {
        let arc = makeArcBrowser()
        let recorder = ArcDispatchRecorder(existingPaths: [arc.path.path])
        let arcSpaceOpener = RecordingArcSpaceOpener(error: TestArcAutomationError.failed)
        let dispatcher = URLDispatcher(
            availableBrowsers: [arc],
            fallback: FallbackConfig(),
            fileChecker: recorder,
            workspaceOpener: recorder,
            processLauncher: recorder,
            arcSpaceOpener: arcSpaceOpener
        )

        let result = try dispatcher.dispatch(
            testURLString,
            routeResult: makeRouteResult(targetBrowserId: arc.id)
        )

        XCTAssertEqual(result.method, .workspace)
        XCTAssertEqual(result.openedBrowserId, arc.id)
        XCTAssertEqual(recorder.workspaceCalls, [
            ArcWorkspaceCall(url: URL(string: testURLString)!, applicationURL: arc.path)
        ])
        XCTAssertTrue(recorder.processArguments.isEmpty)
    }

    func testDefaultArcSpaceOpenerUsesFrontWindowScriptWhenArcIsRunning() throws {
        let executor = RecordingAppleScriptExecutor()
        let launcher = RecordingApplicationLauncher()
        let runningChecker = SequenceRunningApplicationChecker(states: [true])
        let opener = DefaultArcSpaceOpener(
            scriptExecutor: executor,
            applicationLauncher: launcher,
            runningApplicationChecker: runningChecker,
            threadSleeper: NoOpThreadSleeper()
        )

        try opener.open(
            URL(string: testURLString)!,
            inCurrentSpaceOf: URL(fileURLWithPath: "/Applications/Arc.app"),
            bundleId: "company.thebrowser.Browser"
        )

        XCTAssertTrue(launcher.launchedApplications.isEmpty)
        XCTAssertEqual(executor.sources.count, 1)
        XCTAssertTrue(executor.sources[0].contains("tell front window"))
        XCTAssertTrue(executor.sources[0].contains("make new tab"))
        XCTAssertTrue(executor.sources[0].contains("select last tab"))
        XCTAssertFalse(executor.sources[0].contains("active space"))
        XCTAssertFalse(executor.sources[0].contains("focus targetSpace"))
        XCTAssertTrue(executor.sources[0].contains(testURLString))
    }

    func testDefaultArcSpaceOpenerLaunchesArcAndRetriesUntilWindowRestores() throws {
        let executor = RecordingAppleScriptExecutor(failuresBeforeSuccess: 1)
        let launcher = RecordingApplicationLauncher()
        let runningChecker = SequenceRunningApplicationChecker(states: [false, true, true])
        let sleeper = NoOpThreadSleeper()
        let opener = DefaultArcSpaceOpener(
            scriptExecutor: executor,
            applicationLauncher: launcher,
            runningApplicationChecker: runningChecker,
            threadSleeper: sleeper
        )

        try opener.open(
            URL(string: testURLString)!,
            inCurrentSpaceOf: URL(fileURLWithPath: "/Applications/Arc.app"),
            bundleId: "company.thebrowser.Browser"
        )

        XCTAssertEqual(
            launcher.launchedApplications,
            [URL(fileURLWithPath: "/Applications/Arc.app")]
        )
        XCTAssertEqual(executor.sources.count, 2)
        XCTAssertGreaterThanOrEqual(sleeper.sleepIntervals.count, 1)
    }
}

private struct ArcOpenCall: Equatable {
    let url: URL
    let applicationURL: URL
    let bundleId: String
}

private struct ArcWorkspaceCall: Equatable {
    let url: URL
    let applicationURL: URL
}

private enum TestArcAutomationError: Error {
    case failed
}

private func makeArcBrowser() -> DetectedBrowser {
    DetectedBrowser(
        id: "company.thebrowser.Browser",
        name: "Arc",
        path: URL(fileURLWithPath: "/Applications/Arc.app")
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

private final class ArcDispatchRecorder: BrowserFileChecking,
    WorkspaceURLOpening,
    BrowserProcessLaunching {
    private let existingPaths: Set<String>
    private(set) var workspaceCalls: [ArcWorkspaceCall] = []
    private(set) var processArguments: [[String]] = []

    init(existingPaths: Set<String>) {
        self.existingPaths = existingPaths
    }

    func fileExists(atPath path: String) -> Bool {
        existingPaths.contains(path)
    }

    func open(_ url: URL, withApplicationAt applicationURL: URL) throws {
        workspaceCalls.append(
            ArcWorkspaceCall(url: url, applicationURL: applicationURL)
        )
    }

    func launchOpen(arguments: [String]) throws {
        processArguments.append(arguments)
    }
}

private final class RecordingArcSpaceOpener: ArcSpaceOpening {
    private let error: Error?
    private(set) var openCalls: [ArcOpenCall] = []

    init(error: Error? = nil) {
        self.error = error
    }

    func open(_ url: URL, inCurrentSpaceOf applicationURL: URL, bundleId: String) throws {
        openCalls.append(
            ArcOpenCall(
                url: url,
                applicationURL: applicationURL,
                bundleId: bundleId
            )
        )

        if let error {
            throw error
        }
    }
}

private final class RecordingAppleScriptExecutor: AppleScriptExecuting {
    private let failuresBeforeSuccess: Int
    private(set) var sources: [String] = []

    init(failuresBeforeSuccess: Int = 0) {
        self.failuresBeforeSuccess = failuresBeforeSuccess
    }

    func execute(source: String) throws {
        sources.append(source)

        if sources.count <= failuresBeforeSuccess {
            throw TestArcAutomationError.failed
        }
    }
}

private final class RecordingApplicationLauncher: ApplicationLaunching {
    private(set) var launchedApplications: [URL] = []

    func launchApplication(at applicationURL: URL) throws {
        launchedApplications.append(applicationURL)
    }
}

private final class SequenceRunningApplicationChecker: RunningApplicationChecking {
    private let states: [Bool]
    private var index = 0

    init(states: [Bool]) {
        self.states = states
    }

    func isRunning(bundleId: String) -> Bool {
        guard states.isEmpty == false else {
            return false
        }

        let value = index < states.count ? states[index] : states[states.count - 1]
        index += 1
        return value
    }
}

private final class NoOpThreadSleeper: ThreadSleeping {
    private(set) var sleepIntervals: [TimeInterval] = []

    func sleep(for timeInterval: TimeInterval) {
        sleepIntervals.append(timeInterval)
    }
}
