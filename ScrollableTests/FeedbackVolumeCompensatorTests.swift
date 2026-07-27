import XCTest
@testable import Scrollable

final class FeedbackVolumeCompensatorTests: XCTestCase {
    func testMatchingSystemAndReferenceVolumeKeepsBaseVolume() {
        XCTAssertEqual(
            FeedbackVolumeCompensator.adjustedPlayerVolume(
                baseVolume: 0.28,
                systemOutputVolume: 0.6,
                referenceSystemVolume: 0.6
            ),
            0.28,
            accuracy: 0.0001
        )
    }

    func testLowerSystemVolumeRaisesOnlyScrollablePlayerVolume() {
        XCTAssertEqual(
            FeedbackVolumeCompensator.adjustedPlayerVolume(
                baseVolume: 0.28,
                systemOutputVolume: 0.3,
                referenceSystemVolume: 0.6
            ),
            0.56,
            accuracy: 0.0001
        )
    }

    func testCompensationIsBoundedToAvoidUnsafeBoosting() {
        XCTAssertEqual(
            FeedbackVolumeCompensator.adjustedPlayerVolume(
                baseVolume: 0.5,
                systemOutputVolume: 0.05,
                referenceSystemVolume: 0.8
            ),
            1,
            accuracy: 0.0001
        )
    }

    func testUnknownOrMutedOutputKeepsTheNormalPlayerLevel() {
        XCTAssertEqual(
            FeedbackVolumeCompensator.adjustedPlayerVolume(
                baseVolume: 0.28,
                systemOutputVolume: nil,
                referenceSystemVolume: 0.6
            ),
            0.28,
            accuracy: 0.0001
        )
        XCTAssertEqual(
            FeedbackVolumeCompensator.adjustedPlayerVolume(
                baseVolume: 0.28,
                systemOutputVolume: 0,
                referenceSystemVolume: 0.6
            ),
            0.28,
            accuracy: 0.0001
        )
    }
}
