import AppKit
import Foundation

internal struct RunningAppInstance {
    let processIdentifier: Int32
    let activate: () -> Bool
}

internal protocol RunningApplicationQuerying {
    func runningApplications(withBundleIdentifier bundleIdentifier: String) -> [RunningAppInstance]
}

internal struct WorkspaceRunningApplicationQuery: RunningApplicationQuerying {
    func runningApplications(withBundleIdentifier bundleIdentifier: String) -> [RunningAppInstance] {
        NSRunningApplication
            .runningApplications(withBundleIdentifier: bundleIdentifier)
            .map { application in
                RunningAppInstance(
                    processIdentifier: application.processIdentifier,
                    activate: {
                        application.activate(options: [.activateIgnoringOtherApps])
                    }
                )
            }
    }
}

internal extension AppDelegate {
    static func presentDuplicateLaunchAlert() {
        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.messageText = "LinkFlow 正在运行"
        alert.informativeText =
            "LinkFlow 已经启动运行，你可以在菜单栏中查看。"
        alert.alertStyle = .informational
        alert.icon = EmbeddedAppIconRenderer.makeImage(size: CGSize(width: 96, height: 96))
        alert.addButton(withTitle: "好")
        alert.runModal()
    }

    @discardableResult
    func handleDuplicateLaunchIfNeeded() -> Bool {
        guard shouldTerminateForDuplicateLaunch == false,
              let bundleIdentifier = Bundle.main.bundleIdentifier else {
            return false
        }

        let currentProcessIdentifier = ProcessInfo.processInfo.processIdentifier
        guard let existingInstance = runningApplicationQuery
            .runningApplications(withBundleIdentifier: bundleIdentifier)
            .first(where: { $0.processIdentifier != currentProcessIdentifier }) else {
            return false
        }

        shouldTerminateForDuplicateLaunch = true
        logger.notice(
            """
            Duplicate launch detected: \
            existingPid=\(existingInstance.processIdentifier, privacy: .public), \
            currentPid=\(currentProcessIdentifier, privacy: .public)
            """
        )
        duplicateLaunchPrompter()
        _ = existingInstance.activate()
        applicationTerminator()
        return true
    }
}
