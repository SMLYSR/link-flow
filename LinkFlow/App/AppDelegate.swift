import AppKit
import OSLog

internal final class AppDelegate: NSObject, NSApplicationDelegate {
    internal private(set) var lastReceivedURL: URL?

    private let urlEventQueue = DispatchQueue(
        label: "com.linkflow.app.url-events",
        qos: .userInitiated
    )

    private let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "com.linkflow.app",
        category: "AppDelegate"
    )

    internal func applicationDidFinishLaunching(_ notification: Notification) {
        NSAppleEventManager.shared().setEventHandler(
            self,
            andSelector: #selector(handleGetURL(event:replyEvent:)),
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )

        logger.info("Registered URL Apple Event handler")
    }

    internal func applicationWillTerminate(_ notification: Notification) {
        NSAppleEventManager.shared().removeEventHandler(
            forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL)
        )
    }

    @objc internal func handleGetURL(
        event: NSAppleEventDescriptor,
        replyEvent: NSAppleEventDescriptor
    ) {
        guard let urlString = event
            .paramDescriptor(forKeyword: keyDirectObject)?
            .stringValue else {
            logger.error("Received URL Apple Event without a direct object")
            return
        }

        guard let url = URL(string: urlString) else {
            logger.error("Received invalid URL Apple Event: \(urlString, privacy: .public)")
            return
        }

        logger.info("Queued URL Apple Event: \(url.absoluteString, privacy: .public)")
        urlEventQueue.async { [weak self] in
            self?.processQueuedURL(url)
        }
    }

    private func processQueuedURL(_ url: URL) {
        DispatchQueue.main.async { [weak self] in
            self?.lastReceivedURL = url
        }

        logger.info("Received URL Apple Event: \(url.absoluteString, privacy: .public)")
    }
}
