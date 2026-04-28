import AppKit
import XCTest
@testable import LinkFlow

final class SettingsWindowPresenterTests: XCTestCase {
    private final class SpyWindow: NSWindow {
        var setContentSizeCallCount = 0

        override func setContentSize(_ size: NSSize) {
            setContentSizeCallCount += 1
            super.setContentSize(size)
        }
    }

    func testPresenterDoesNotCreateWindowUntilShow() {
        var factoryCallCount = 0
        let presenter = SettingsWindowPresenter(
            windowControllerFactory: {
                factoryCallCount += 1
                return NSWindowController(window: NSWindow())
            },
            windowSizingProvider: {
                SettingsWindowPresenter.WindowSizing(
                    contentSize: NSSize(width: 980, height: 640),
                    minSize: NSSize(width: 860, height: 560)
                )
            },
            appActivator: {}
        )

        XCTAssertFalse(presenter.isWindowLoaded)
        XCTAssertEqual(factoryCallCount, 0)
    }

    func testPresenterReusesExistingWindowControllerWhileOpen() {
        var factoryCallCount = 0
        var appActivatorCallCount = 0
        let presenter = SettingsWindowPresenter(
            windowControllerFactory: {
                factoryCallCount += 1
                return NSWindowController(window: NSWindow())
            },
            windowSizingProvider: {
                SettingsWindowPresenter.WindowSizing(
                    contentSize: NSSize(width: 980, height: 640),
                    minSize: NSSize(width: 860, height: 560)
                )
            },
            appActivator: {
                appActivatorCallCount += 1
            }
        )

        presenter.show()
        presenter.show()

        XCTAssertTrue(presenter.isWindowLoaded)
        XCTAssertEqual(factoryCallCount, 1)
        XCTAssertEqual(appActivatorCallCount, 2)
    }

    func testPresenterReleasesWindowControllerWhenWindowCloses() {
        weak var weakController: NSWindowController?
        let presenter = SettingsWindowPresenter(
            windowControllerFactory: {
                let controller = NSWindowController(window: NSWindow())
                weakController = controller
                return controller
            },
            windowSizingProvider: {
                SettingsWindowPresenter.WindowSizing(
                    contentSize: NSSize(width: 980, height: 640),
                    minSize: NSSize(width: 860, height: 560)
                )
            },
            appActivator: {}
        )

        autoreleasepool {
            presenter.show()
            XCTAssertNotNil(weakController)

            presenter.windowWillClose(
                Notification(
                    name: NSWindow.willCloseNotification,
                    object: weakController?.window
                )
            )
        }

        XCTAssertFalse(presenter.isWindowLoaded)
        XCTAssertNil(weakController)
    }

    func testPresenterRecreatesWindowAfterClose() {
        var factoryCallCount = 0
        weak var weakWindow: NSWindow?
        let presenter = SettingsWindowPresenter(
            windowControllerFactory: {
                factoryCallCount += 1
                let window = NSWindow()
                weakWindow = window
                return NSWindowController(window: window)
            },
            windowSizingProvider: {
                SettingsWindowPresenter.WindowSizing(
                    contentSize: NSSize(width: 980, height: 640),
                    minSize: NSSize(width: 860, height: 560)
                )
            },
            appActivator: {}
        )

        presenter.show()
        presenter.windowWillClose(
            Notification(
                name: NSWindow.willCloseNotification,
                object: weakWindow
            )
        )
        presenter.show()

        XCTAssertTrue(presenter.isWindowLoaded)
        XCTAssertEqual(factoryCallCount, 2)
    }

    func testPresenterExpandsWindowToRequiredMinimumSizeOnShow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 560),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        let presenter = SettingsWindowPresenter(
            windowControllerFactory: {
                NSWindowController(window: window)
            },
            windowSizingProvider: {
                SettingsWindowPresenter.WindowSizing(
                    contentSize: NSSize(width: 1320, height: 640),
                    minSize: NSSize(width: 1240, height: 560)
                )
            },
            appActivator: {}
        )

        presenter.show()

        XCTAssertGreaterThanOrEqual(window.frame.width, 1240)
        XCTAssertEqual(window.minSize.width, 1240)
    }

    func testPresenterDoesNotShrinkExistingLargeWindowOnShow() {
        let window = SpyWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1500, height: 760),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        let presenter = SettingsWindowPresenter(
            windowControllerFactory: {
                NSWindowController(window: window)
            },
            windowSizingProvider: {
                SettingsWindowPresenter.WindowSizing(
                    contentSize: NSSize(width: 1320, height: 640),
                    minSize: NSSize(width: 1240, height: 560)
                )
            },
            appActivator: {}
        )

        presenter.show()

        XCTAssertEqual(window.setContentSizeCallCount, 0)
        XCTAssertEqual(window.minSize.width, 1240, accuracy: 0.5)
        XCTAssertGreaterThanOrEqual(window.contentRect(forFrameRect: window.frame).width, 1240)
        XCTAssertGreaterThanOrEqual(window.contentRect(forFrameRect: window.frame).height, 560)
    }
}
