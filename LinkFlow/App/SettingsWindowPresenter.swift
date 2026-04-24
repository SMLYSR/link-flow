import AppKit
import OSLog
import SwiftUI

internal final class SettingsWindowPresenter: NSObject, NSWindowDelegate {
    typealias WindowControllerFactory = () -> NSWindowController

    private let windowControllerFactory: WindowControllerFactory
    private let appActivator: () -> Void
    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
        category: "SettingsWindowPresenter"
    )

    private var windowController: NSWindowController?

    internal var isWindowLoaded: Bool {
        windowController != nil
    }

    internal convenience init(appDelegate: AppDelegate) {
        self.init(
            windowControllerFactory: {
                SettingsWindowPresenter.makeWindowController(appDelegate: appDelegate)
            },
            appActivator: {
                NSApp.activate(ignoringOtherApps: true)
            }
        )
    }

    internal init(
        windowControllerFactory: @escaping WindowControllerFactory,
        appActivator: @escaping () -> Void
    ) {
        self.windowControllerFactory = windowControllerFactory
        self.appActivator = appActivator
        super.init()
    }

    internal func show() {
        let windowController = makeWindowControllerIfNeeded()
        appActivator()
        windowController.showWindow(nil)
        windowController.window?.makeKeyAndOrderFront(nil)
    }

    internal func windowWillClose(_ notification: Notification) {
        guard let closingWindow = notification.object as? NSWindow,
              closingWindow === windowController?.window else {
            return
        }

        closingWindow.delegate = nil
        closingWindow.contentViewController = nil
        windowController = nil
        logger.info("Released settings window resources after close")
    }

    private func makeWindowControllerIfNeeded() -> NSWindowController {
        if let windowController {
            return windowController
        }

        let windowController = windowControllerFactory()
        windowController.window?.delegate = self
        self.windowController = windowController
        logger.info("Instantiated settings window on demand")
        return windowController
    }

    private static func makeWindowController(appDelegate: AppDelegate) -> NSWindowController {
        let hostingController = NSHostingController(
            rootView: SettingsWindowRootView(appDelegate: appDelegate)
        )
        let window = NSWindow(contentViewController: hostingController)
        window.title = "设置"
        window.setContentSize(NSSize(width: 980, height: 640))
        window.minSize = NSSize(width: 860, height: 560)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.center()
        window.isReleasedWhenClosed = false
        return NSWindowController(window: window)
    }
}
