import Foundation
import ServiceManagement

/// 包装 SMAppService.mainApp，向 UI 层暴露可测试的开机自启状态和切换 API。
internal final class LaunchAtLoginManager {
    internal enum Status: String, Hashable {
        case enabled
        case notRegistered
        case requiresApproval
        case notFound
    }

    internal struct Resolution: Hashable {
        internal let status: Status

        internal var isEnabled: Bool {
            status == .enabled
        }

        internal var requiresSystemSettingsApproval: Bool {
            status == .requiresApproval
        }
    }

    private let service: LaunchAtLoginServiceProviding
    private let systemSettingsOpener: () -> Void

    internal init(
        service: LaunchAtLoginServiceProviding = SMAppService.mainApp,
        systemSettingsOpener: @escaping () -> Void = { SMAppService.openSystemSettingsLoginItems() }
    ) {
        self.service = service
        self.systemSettingsOpener = systemSettingsOpener
    }

    internal func checkStatus() -> Resolution {
        Resolution(status: service.launchAtLoginStatus)
    }

    @discardableResult
    internal func setEnabled(_ isEnabled: Bool) throws -> Resolution {
        let currentResolution = checkStatus()

        if isEnabled {
            guard currentResolution.status == .notRegistered
                || currentResolution.status == .notFound else {
                return currentResolution
            }

            try service.register()
        } else {
            guard currentResolution.status == .enabled
                || currentResolution.status == .requiresApproval else {
                return currentResolution
            }

            try service.unregister()
        }

        return checkStatus()
    }

    internal func openSystemSettingsLoginItems() {
        systemSettingsOpener()
    }
}

internal protocol LaunchAtLoginServiceProviding {
    var launchAtLoginStatus: LaunchAtLoginManager.Status { get }

    func register() throws
    func unregister() throws
}

extension SMAppService: LaunchAtLoginServiceProviding {
    internal var launchAtLoginStatus: LaunchAtLoginManager.Status {
        switch status {
        case .enabled:
            .enabled
        case .notRegistered:
            .notRegistered
        case .requiresApproval:
            .requiresApproval
        case .notFound:
            .notFound
        @unknown default:
            .notFound
        }
    }
}
