import AppKit
import Foundation

internal protocol ArcSpaceOpening {
    func open(_ url: URL, inCurrentSpaceOf applicationURL: URL, bundleId: String) throws
}

internal struct DefaultArcSpaceOpener: ArcSpaceOpening {
    private static let launchTimeout: TimeInterval = 8
    private static let retryInterval: TimeInterval = 0.25

    private let scriptExecutor: AppleScriptExecuting
    private let applicationLauncher: ApplicationLaunching
    private let runningApplicationChecker: RunningApplicationChecking
    private let threadSleeper: ThreadSleeping

    internal init(
        scriptExecutor: AppleScriptExecuting = DefaultAppleScriptExecutor(),
        applicationLauncher: ApplicationLaunching = DefaultApplicationLauncher(),
        runningApplicationChecker: RunningApplicationChecking = DefaultRunningApplicationChecker(),
        threadSleeper: ThreadSleeping = DefaultThreadSleeper()
    ) {
        self.scriptExecutor = scriptExecutor
        self.applicationLauncher = applicationLauncher
        self.runningApplicationChecker = runningApplicationChecker
        self.threadSleeper = threadSleeper
    }

    internal func open(
        _ url: URL,
        inCurrentSpaceOf applicationURL: URL,
        bundleId: String
    ) throws {
        let source = Self.makeArcOpenScript(url: url, bundleId: bundleId)

        if runningApplicationChecker.isRunning(bundleId: bundleId) {
            try scriptExecutor.execute(source: source)
            return
        }

        try applicationLauncher.launchApplication(at: applicationURL)

        let deadline = Date().addingTimeInterval(Self.launchTimeout)
        var lastError: Error?

        while Date() <= deadline {
            guard runningApplicationChecker.isRunning(bundleId: bundleId) else {
                threadSleeper.sleep(for: Self.retryInterval)
                continue
            }

            do {
                try scriptExecutor.execute(source: source)
                return
            } catch {
                lastError = error
                threadSleeper.sleep(for: Self.retryInterval)
            }
        }

        throw lastError ?? ArcAutomationError.timeoutWaitingForWindow(bundleId: bundleId)
    }

    internal static func makeArcOpenScript(url: URL, bundleId: String) -> String {
        let escapedBundleId = appleScriptEscaped(bundleId)
        let escapedURL = appleScriptEscaped(url.absoluteString)

        return """
        tell application id "\(escapedBundleId)"
            activate
            if (count of windows) is 0 then error "Arc has no windows to target."
            tell front window
                make new tab with properties {URL:"\(escapedURL)"}
                select last tab
            end tell
        end tell
        """
    }

    private static func appleScriptEscaped(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }
}

internal enum ArcAutomationError: Error, Equatable {
    case timeoutWaitingForWindow(bundleId: String)
    case launchFailed(String)
    case scriptFailed(String)
}

internal extension ArcAutomationError {
    var isAuthorizationFailure: Bool {
        switch self {
        case .scriptFailed(let message):
            message.contains("NSAppleScriptErrorNumber = \"-1743\"") ||
            message.contains("Not authorized to send Apple events")
        case .timeoutWaitingForWindow, .launchFailed:
            false
        }
    }
}

internal protocol AppleScriptExecuting {
    func execute(source: String) throws
}

internal struct DefaultAppleScriptExecutor: AppleScriptExecuting {
    internal func execute(source: String) throws {
        var errorInfo: NSDictionary?
        let script = NSAppleScript(source: source)
        script?.executeAndReturnError(&errorInfo)

        if let errorInfo {
            throw ArcAutomationError.scriptFailed(String(describing: errorInfo))
        }
    }
}

internal protocol ApplicationLaunching {
    func launchApplication(at applicationURL: URL) throws
}

internal struct DefaultApplicationLauncher: ApplicationLaunching {
    internal func launchApplication(at applicationURL: URL) throws {
        let semaphore = DispatchSemaphore(value: 0)
        var launchError: Error?
        let configuration = NSWorkspace.OpenConfiguration()

        NSWorkspace.shared.openApplication(
            at: applicationURL,
            configuration: configuration
        ) { _, error in
            launchError = error
            semaphore.signal()
        }

        semaphore.wait()

        if let launchError {
            throw ArcAutomationError.launchFailed(String(describing: launchError))
        }
    }
}

internal protocol RunningApplicationChecking {
    func isRunning(bundleId: String) -> Bool
}

internal struct DefaultRunningApplicationChecker: RunningApplicationChecking {
    internal func isRunning(bundleId: String) -> Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: bundleId).isEmpty == false
    }
}

internal protocol ThreadSleeping {
    func sleep(for timeInterval: TimeInterval)
}

internal struct DefaultThreadSleeper: ThreadSleeping {
    internal func sleep(for timeInterval: TimeInterval) {
        Thread.sleep(forTimeInterval: timeInterval)
    }
}
