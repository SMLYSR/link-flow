import AppKit
import XCTest
@testable import LinkFlow

final class SettingsWindowPresenterTests: XCTestCase {
    func testPresenterDoesNotCreateWindowUntilShow() {
        var factoryCallCount = 0
        let presenter = SettingsWindowPresenter(
            windowControllerFactory: {
                factoryCallCount += 1
                return NSWindowController(window: NSWindow())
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
}
