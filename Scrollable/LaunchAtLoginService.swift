import ServiceManagement

struct LaunchAtLoginStatus: Equatable, Sendable {
    let isEnabled: Bool
    let requiresApproval: Bool

    static let disabled = LaunchAtLoginStatus(
        isEnabled: false,
        requiresApproval: false
    )
}

@MainActor
protocol LaunchAtLoginServicing: AnyObject {
    var status: LaunchAtLoginStatus { get }
    func setEnabled(_ enabled: Bool) throws
}

@MainActor
final class LaunchAtLoginService: LaunchAtLoginServicing {
    var status: LaunchAtLoginStatus {
        Self.map(SMAppService.mainApp.status)
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }

    nonisolated static func map(
        _ value: SMAppService.Status
    ) -> LaunchAtLoginStatus {
        LaunchAtLoginStatus(
            isEnabled: value == .enabled || value == .requiresApproval,
            requiresApproval: value == .requiresApproval
        )
    }
}
