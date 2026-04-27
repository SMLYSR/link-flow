import AppKit
import Foundation

internal protocol BrowserFileChecking {
    func fileExists(atPath path: String) -> Bool
}

extension FileManager: BrowserFileChecking {}

internal protocol WorkspaceURLOpening {
    func open(_ url: URL, withApplicationAt applicationURL: URL) throws
}

internal struct DefaultWorkspaceURLOpener: WorkspaceURLOpening {
    internal func open(_ url: URL, withApplicationAt applicationURL: URL) throws {
        let configuration = NSWorkspace.OpenConfiguration()
        NSWorkspace.shared.open(
            [url],
            withApplicationAt: applicationURL,
            configuration: configuration,
            completionHandler: nil
        )
    }
}

internal protocol BrowserProcessLaunching {
    func launchOpen(arguments: [String]) throws
}

internal struct OpenProcessLauncher: BrowserProcessLaunching {
    internal func launchOpen(arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
        process.arguments = arguments
        try process.run()
    }
}
