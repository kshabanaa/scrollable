import ServiceManagement
import XCTest
@testable import Scrollable

@MainActor
final class LaunchAtLoginTests: XCTestCase {
    private final class MockService: LaunchAtLoginServicing {
        enum MockError: LocalizedError {
            case registrationFailed

            var errorDescription: String? {
                "Registration was refused"
            }
        }

        var statusValue: LaunchAtLoginStatus = .disabled
        var statusAfterSet: LaunchAtLoginStatus?
        var failure: MockError?
        private(set) var requestedValues: [Bool] = []

        var status: LaunchAtLoginStatus { statusValue }

        func setEnabled(_ enabled: Bool) throws {
            requestedValues.append(enabled)
            if let failure {
                throw failure
            }
            statusValue = statusAfterSet ?? LaunchAtLoginStatus(
                isEnabled: enabled,
                requiresApproval: false
            )
        }
    }

    func testSystemStatusesMapWithoutChangingLoginItems() {
        XCTAssertEqual(
            LaunchAtLoginService.map(.notRegistered),
            .disabled
        )
        XCTAssertEqual(
            LaunchAtLoginService.map(.notFound),
            .disabled
        )
        XCTAssertEqual(
            LaunchAtLoginService.map(.enabled),
            LaunchAtLoginStatus(isEnabled: true, requiresApproval: false)
        )
        XCTAssertEqual(
            LaunchAtLoginService.map(.requiresApproval),
            LaunchAtLoginStatus(isEnabled: true, requiresApproval: true)
        )
    }

    func testRequiresApprovalStatusAndMessage() {
        let service = MockService()
        service.statusValue = LaunchAtLoginStatus(
            isEnabled: true,
            requiresApproval: true
        )
        service.statusAfterSet = LaunchAtLoginStatus(
            isEnabled: true,
            requiresApproval: true
        )
        withModel(service: service) { model in
            XCTAssertTrue(model.launchAtLogin)
            XCTAssertTrue(model.launchAtLoginRequiresApproval)
            model.setLaunchAtLogin(true)
            XCTAssertEqual(service.requestedValues, [true])
            XCTAssertEqual(
                model.statusDetail,
                "Approve Scrollable in System Settings → Login Items"
            )
        }
    }

    func testFailureRefreshesStatusAndSurfacesExplanation() {
        let service = MockService()
        service.failure = .registrationFailed
        withModel(service: service) { model in
            model.setLaunchAtLogin(true)
            XCTAssertFalse(model.launchAtLogin)
            XCTAssertFalse(model.launchAtLoginRequiresApproval)
            XCTAssertEqual(
                model.statusDetail,
                "Could not update Login Items: Registration was refused"
            )
        }
    }

    private func withModel(
        service: MockService,
        assertions: (AppModel) -> Void
    ) {
        let model = AppModel(
            settingsStore: InMemorySettingsStore(),
            launchService: service
        )
        assertions(model)
    }
}
