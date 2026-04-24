import XCTest
@testable import LinkFlow

final class MenuBarIconStateTests: XCTestCase {
    func testEnabledDefaultBrowserAndAvailableFallbackUsesActiveIcon() {
        let state = MenuBarIconState.resolve(
            isInterceptionEnabled: true,
            defaultBrowserResolution: makeDefaultBrowserResolution(status: .currentDefault),
            fallbackResolution: makeFallbackResolution(status: .available)
        )

        XCTAssertEqual(state, .active)
        XCTAssertEqual(state.accessibilityLabel, "LinkFlow active")
    }

    func testDisabledInterceptionUsesPausedIcon() {
        let state = MenuBarIconState.resolve(
            isInterceptionEnabled: false,
            defaultBrowserResolution: makeDefaultBrowserResolution(status: .currentDefault),
            fallbackResolution: makeFallbackResolution(status: .available)
        )

        XCTAssertEqual(state, .paused)
        XCTAssertEqual(state.accessibilityLabel, "LinkFlow paused")
    }

    func testNonDefaultBrowserUsesAttentionIcon() {
        let state = MenuBarIconState.resolve(
            isInterceptionEnabled: true,
            defaultBrowserResolution: makeDefaultBrowserResolution(status: .notDefault),
            fallbackResolution: makeFallbackResolution(status: .available)
        )

        XCTAssertEqual(state, .attention)
        XCTAssertEqual(state.accessibilityLabel, "LinkFlow needs attention")
    }

    func testUnavailableFallbackUsesAttentionIcon() {
        let state = MenuBarIconState.resolve(
            isInterceptionEnabled: true,
            defaultBrowserResolution: makeDefaultBrowserResolution(status: .currentDefault),
            fallbackResolution: makeFallbackResolution(status: .configuredBrowserUnavailable)
        )

        XCTAssertEqual(state, .attention)
    }

    func testAttentionStateTakesPrecedenceOverPausedState() {
        let state = MenuBarIconState.resolve(
            isInterceptionEnabled: false,
            defaultBrowserResolution: makeDefaultBrowserResolution(status: .unableToDetermine),
            fallbackResolution: makeFallbackResolution(status: .available)
        )

        XCTAssertEqual(state, .attention)
    }

    private func makeDefaultBrowserResolution(
        status: DefaultBrowserManager.Status
    ) -> DefaultBrowserManager.Resolution {
        DefaultBrowserManager.Resolution(
            status: status,
            currentDefaultBrowserURL: nil,
            guideURL: DefaultBrowserManager.defaultGuideURL
        )
    }

    private func makeFallbackResolution(
        status: FallbackResolver.Status
    ) -> FallbackResolver.Resolution {
        FallbackResolver.Resolution(
            configuredFallback: FallbackConfig(),
            effectiveFallback: FallbackConfig(),
            status: status,
            unavailableBrowserId: nil
        )
    }
}
