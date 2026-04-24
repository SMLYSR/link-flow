import Foundation
import OSLog

internal protocol ColdStartPerformanceTracking {
    func beginIfNeeded()
    func markPhaseIfNeeded(_ phase: String)
    @discardableResult
    func completeIfNeeded(openedBrowserId: String, usedFallback: Bool) -> Duration?
}

internal final class ColdStartPerformanceTracker: ColdStartPerformanceTracking {
    private let signposter: OSSignposter
    private let logger: Logger
    private let now: () -> ContinuousClock.Instant
    private let stateLock = NSLock()

    private var startedAt: ContinuousClock.Instant?
    private var intervalState: OSSignpostIntervalState?
    private var hasCompleted = false
    private var recordedPhases = Set<String>()

    internal init(
        signposter: OSSignposter = OSSignposter(
            subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
            category: "Performance"
        ),
        logger: Logger = Logger(
            subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
            category: "Performance"
        ),
        now: @escaping () -> ContinuousClock.Instant = { ContinuousClock().now }
    ) {
        self.signposter = signposter
        self.logger = logger
        self.now = now
    }

    internal func beginIfNeeded() {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard startedAt == nil else {
            return
        }

        startedAt = now()
        intervalState = signposter.beginInterval("Cold Start To First Dispatch")
    }

    internal func markPhaseIfNeeded(_ phase: String) {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard hasCompleted == false,
              let startedAt,
              recordedPhases.contains(phase) == false else {
            return
        }

        recordedPhases.insert(phase)
        let elapsed = startedAt.duration(to: now())
        logger.info(
            """
            Cold start phase: \
            phase=\(phase, privacy: .public), \
            durationMs=\(String(format: "%.2f", Self.milliseconds(from: elapsed)), privacy: .public)
            """
        )
    }

    @discardableResult
    internal func completeIfNeeded(
        openedBrowserId: String,
        usedFallback: Bool
    ) -> Duration? {
        stateLock.lock()
        defer { stateLock.unlock() }

        guard hasCompleted == false,
              let startedAt else {
            return nil
        }

        hasCompleted = true
        let elapsed = startedAt.duration(to: now())

        if let intervalState {
            signposter.endInterval("Cold Start To First Dispatch", intervalState)
        }

        logger.notice(
            """
            Cold start first dispatch completed: \
            openedBrowserId=\(openedBrowserId, privacy: .public), \
            usedFallback=\(usedFallback, privacy: .public), \
            durationMs=\(String(format: "%.2f", Self.milliseconds(from: elapsed)), privacy: .public)
            """
        )

        return elapsed
    }

    private static func milliseconds(from duration: Duration) -> Double {
        Double(duration.components.seconds) * 1_000
            + Double(duration.components.attoseconds) / 1_000_000_000_000_000
    }
}
