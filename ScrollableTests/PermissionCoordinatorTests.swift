import XCTest
@testable import Scrollable

final class PermissionCoordinatorTests: XCTestCase {
    func testGrantDenyRefreshAndRevocationTransitions() {
        typealias Coordinator = PermissionCoordinator
        XCTAssertEqual(
            Coordinator.reduce(.denied, event: .requestCompleted(isGranted: true)),
            .granted
        )
        XCTAssertEqual(
            Coordinator.reduce(.granted, event: .refreshed(isGranted: false)),
            .denied
        )
        XCTAssertEqual(
            Coordinator.reduce(.granted, event: .revoked),
            .denied
        )
        XCTAssertEqual(
            Coordinator.reduce(.denied, event: .refreshed(isGranted: true)),
            .granted
        )
    }
}
