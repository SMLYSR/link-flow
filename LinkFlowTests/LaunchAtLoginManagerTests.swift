import XCTest
@testable import LinkFlow

final class LaunchAtLoginManagerTests: XCTestCase {
    func testCheckStatusReflectsCurrentServiceState() {
        let service = StubLaunchAtLoginService(status: .requiresApproval)
        let manager = LaunchAtLoginManager(service: service)

        let resolution = manager.checkStatus()

        XCTAssertEqual(resolution.status, .requiresApproval)
        XCTAssertFalse(resolution.isEnabled)
        XCTAssertTrue(resolution.requiresSystemSettingsApproval)
    }

    func testSetEnabledRegistersServiceWhenCurrentlyDisabled() throws {
        let service = StubLaunchAtLoginService(status: .notRegistered)
        let manager = LaunchAtLoginManager(service: service)

        let resolution = try manager.setEnabled(true)

        XCTAssertEqual(service.registerCallCount, 1)
        XCTAssertEqual(service.unregisterCallCount, 0)
        XCTAssertEqual(resolution.status, .enabled)
        XCTAssertTrue(resolution.isEnabled)
    }

    func testSetEnabledUnregistersServiceWhenCurrentlyEnabled() throws {
        let service = StubLaunchAtLoginService(status: .enabled)
        let manager = LaunchAtLoginManager(service: service)

        let resolution = try manager.setEnabled(false)

        XCTAssertEqual(service.registerCallCount, 0)
        XCTAssertEqual(service.unregisterCallCount, 1)
        XCTAssertEqual(resolution.status, .notRegistered)
        XCTAssertFalse(resolution.isEnabled)
    }

    func testSetEnabledSkipsRegistrationWhenAlreadyEnabled() throws {
        let service = StubLaunchAtLoginService(status: .enabled)
        let manager = LaunchAtLoginManager(service: service)

        let resolution = try manager.setEnabled(true)

        XCTAssertEqual(service.registerCallCount, 0)
        XCTAssertEqual(service.unregisterCallCount, 0)
        XCTAssertEqual(resolution.status, .enabled)
    }

    func testSetEnabledSkipsRegistrationWhenSystemApprovalIsStillRequired() throws {
        let service = StubLaunchAtLoginService(status: .requiresApproval)
        let manager = LaunchAtLoginManager(service: service)

        let resolution = try manager.setEnabled(true)

        XCTAssertEqual(service.registerCallCount, 0)
        XCTAssertEqual(service.unregisterCallCount, 0)
        XCTAssertEqual(resolution.status, .requiresApproval)
        XCTAssertTrue(resolution.requiresSystemSettingsApproval)
    }

    func testSetEnabledRegistersServiceWhenStatusIsNotFound() throws {
        let service = StubLaunchAtLoginService(status: .notFound)
        let manager = LaunchAtLoginManager(service: service)

        let resolution = try manager.setEnabled(true)

        XCTAssertEqual(service.registerCallCount, 1)
        XCTAssertEqual(service.unregisterCallCount, 0)
        XCTAssertEqual(resolution.status, .enabled)
        XCTAssertTrue(resolution.isEnabled)
    }

    func testSetEnabledCanDisableApprovalPendingService() throws {
        let service = StubLaunchAtLoginService(status: .requiresApproval)
        let manager = LaunchAtLoginManager(service: service)

        let resolution = try manager.setEnabled(false)

        XCTAssertEqual(service.registerCallCount, 0)
        XCTAssertEqual(service.unregisterCallCount, 1)
        XCTAssertEqual(resolution.status, .notRegistered)
    }

    func testSetEnabledPropagatesRegistrationErrors() {
        let service = StubLaunchAtLoginService(
            status: .notRegistered,
            registerError: StubLaunchAtLoginError.registrationFailed
        )
        let manager = LaunchAtLoginManager(service: service)

        XCTAssertThrowsError(try manager.setEnabled(true)) { error in
            XCTAssertEqual(error as? StubLaunchAtLoginError, .registrationFailed)
        }
        XCTAssertEqual(service.registerCallCount, 1)
    }

    func testOpenSystemSettingsLoginItemsUsesProvidedOpener() {
        var openCallCount = 0
        let manager = LaunchAtLoginManager(
            service: StubLaunchAtLoginService(status: .requiresApproval),
            systemSettingsOpener: {
                openCallCount += 1
            }
        )

        manager.openSystemSettingsLoginItems()

        XCTAssertEqual(openCallCount, 1)
    }
}

private enum StubLaunchAtLoginError: Error, Equatable {
    case registrationFailed
}

private final class StubLaunchAtLoginService: LaunchAtLoginServiceProviding {
    private(set) var registerCallCount = 0
    private(set) var unregisterCallCount = 0
    private let registerError: Error?

    var launchAtLoginStatus: LaunchAtLoginManager.Status

    init(
        status: LaunchAtLoginManager.Status,
        registerError: Error? = nil
    ) {
        launchAtLoginStatus = status
        self.registerError = registerError
    }

    func register() throws {
        registerCallCount += 1

        if let registerError {
            throw registerError
        }

        launchAtLoginStatus = .enabled
    }

    func unregister() throws {
        unregisterCallCount += 1
        launchAtLoginStatus = .notRegistered
    }
}
