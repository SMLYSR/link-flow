import AppKit
import OSLog
import SwiftUI

internal final class SettingsWindowPresenter: NSObject, NSWindowDelegate {
    typealias WindowControllerFactory = () -> NSWindowController
    typealias WindowSizingProvider = () -> WindowSizing

    private let windowControllerFactory: WindowControllerFactory
    private let windowSizingProvider: WindowSizingProvider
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
            windowSizingProvider: {
                Self.windowSizing(appDelegate: appDelegate)
            },
            appActivator: {
                NSApp.activate(ignoringOtherApps: true)
            }
        )
    }

    internal init(
        windowControllerFactory: @escaping WindowControllerFactory,
        windowSizingProvider: @escaping WindowSizingProvider,
        appActivator: @escaping () -> Void
    ) {
        self.windowControllerFactory = windowControllerFactory
        self.windowSizingProvider = windowSizingProvider
        self.appActivator = appActivator
        super.init()
    }

    internal func show() {
        let windowController = makeWindowControllerIfNeeded()
        if let window = windowController.window {
            applyWindowSizing(window)
        }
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
        let windowSizing = windowSizing(appDelegate: appDelegate)
        window.title = "设置"
        window.setContentSize(windowSizing.contentSize)
        window.minSize = windowSizing.minSize
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.center()
        window.isReleasedWhenClosed = false
        return NSWindowController(window: window)
    }

    private func applyWindowSizing(_ window: NSWindow) {
        let sizing = windowSizingProvider()
        let targetSize = NSSize(
            width: max(window.frame.width, sizing.contentSize.width, sizing.minSize.width),
            height: max(window.frame.height, sizing.contentSize.height, sizing.minSize.height)
        )

        window.minSize = sizing.minSize

        guard targetSize.width > window.frame.width || targetSize.height > window.frame.height else {
            return
        }

        window.setContentSize(targetSize)
    }

    private static func windowSizing(appDelegate: AppDelegate) -> WindowSizing {
        let preferredWidth = SettingsWindow.preferredInitialWindowWidth(
            configuration: appDelegate.currentConfiguration,
            selection: .allRules,
            availableBrowsers: appDelegate.availableBrowsers
        )
        let minimumWidth = SettingsWindow.minimumResizableWindowWidth(
            configuration: appDelegate.currentConfiguration,
            selection: .allRules,
            availableBrowsers: appDelegate.availableBrowsers
        )
        let visibleScreenWidth = NSScreen.main?.visibleFrame.width ?? 1440
        let clampedContentWidth = min(preferredWidth, max(visibleScreenWidth - 80, minimumWidth))
        let clampedMinimumWidth = max(620, min(minimumWidth, visibleScreenWidth - 80))

        return WindowSizing(
            contentSize: NSSize(
                width: clampedContentWidth,
                height: 640
            ),
            minSize: NSSize(
                width: clampedMinimumWidth,
                height: 560
            )
        )
    }
}

extension SettingsWindowPresenter {
    struct WindowSizing {
        let contentSize: NSSize
        let minSize: NSSize
    }
}
