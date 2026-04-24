import XCTest
@testable import LinkFlow

final class ColdStartPerformanceTrackerTests: XCTestCase {
    func testCompleteIfNeededReturnsElapsedDurationOnlyOnce() {
        let clock = TestClock()
        let tracker = ColdStartPerformanceTracker(now: { clock.now })

        tracker.beginIfNeeded()
        clock.advance(milliseconds: 18)

        let firstDuration = tracker.completeIfNeeded(
            openedBrowserId: "com.apple.Safari",
            usedFallback: false
        )
        let secondDuration = tracker.completeIfNeeded(
            openedBrowserId: "com.apple.Safari",
            usedFallback: false
        )

        XCTAssertNotNil(firstDuration)
        XCTAssertNil(secondDuration)
        XCTAssertEqual(measuredMilliseconds(firstDuration), 18, accuracy: 0.001)
    }

    func testBeginIfNeededKeepsOriginalStartTime() {
        let clock = TestClock()
        let tracker = ColdStartPerformanceTracker(now: { clock.now })

        tracker.beginIfNeeded()
        clock.advance(milliseconds: 7)
        tracker.beginIfNeeded()
        clock.advance(milliseconds: 5)

        let duration = tracker.completeIfNeeded(
            openedBrowserId: "com.apple.Safari",
            usedFallback: true
        )

        XCTAssertEqual(measuredMilliseconds(duration), 12, accuracy: 0.001)
    }

    func testMarkPhaseIfNeededDoesNotResetCompletionTiming() {
        let clock = TestClock()
        let tracker = ColdStartPerformanceTracker(now: { clock.now })

        tracker.beginIfNeeded()
        clock.advance(milliseconds: 9)
        tracker.markPhaseIfNeeded("urlQueued")
        tracker.markPhaseIfNeeded("urlQueued")
        clock.advance(milliseconds: 4)

        let duration = tracker.completeIfNeeded(
            openedBrowserId: "com.apple.Safari",
            usedFallback: true
        )

        XCTAssertEqual(measuredMilliseconds(duration), 13, accuracy: 0.001)
    }

    private func measuredMilliseconds(_ duration: Duration?) -> Double {
        guard let duration else {
            return .zero
        }

        return Double(duration.components.seconds) * 1_000
            + Double(duration.components.attoseconds) / 1_000_000_000_000_000
    }
}

private final class TestClock {
    private var current = ContinuousClock().now

    var now: ContinuousClock.Instant {
        current
    }

    func advance(milliseconds: Int) {
        current = current.advanced(by: .milliseconds(milliseconds))
    }
}
