import AppKit
import OSLog

internal final class AppDelegate: NSObject, NSApplicationDelegate {
    internal private(set) var lastReceivedURL: String?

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

        logger.info("Queued URL Apple Event: \(urlString, privacy: .public)")
        urlEventQueue.async { [weak self] in
            self?.processQueuedURL(urlString)
        }
    }

    private func processQueuedURL(_ rawURLString: String) {
        DispatchQueue.main.async { [weak self] in
            self?.lastReceivedURL = rawURLString
        }

        guard let parsedURL = URLParser.parse(rawURLString) else {
            routeToFallback(rawURLString, reason: "URL parsing failed")
            return
        }

        logger.info(
            """
            Parsed URL Apple Event: scheme=\(parsedURL.scheme, privacy: .public), \
            host=\(parsedURL.host, privacy: .public), \
            path=\(parsedURL.path, privacy: .public)
            """
        )
    }

    private func routeToFallback(_ rawURLString: String, reason: String) {
        // Fallback 分发器将在后续阶段接入，此处保留明确出口。
        logger.warning(
            "Fallback URL handling: reason=\(reason, privacy: .public), url=\(rawURLString, privacy: .public)"
        )
    }
}
