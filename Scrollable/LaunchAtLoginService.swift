import ServiceManagement

@MainActor
final class LaunchAtLoginService {
    struct Status: Equatable {
        let isEnabled: Bool
        let requiresApproval: Bool
    }

    var status: Status {
        let value = SMAppService.mainApp.status
        return Status(
            isEnabled: value == .enabled || value == .requiresApproval,
            requiresApproval: value == .requiresApproval
        )
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
