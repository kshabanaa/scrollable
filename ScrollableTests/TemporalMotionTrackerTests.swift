import XCTest
@testable import Scrollable

final class TemporalMotionTrackerXCTests: XCTestCase {
    func testMovementWindowAndBoundedCache() {
        var tracker = TemporalMotionTracker<String>(
            validityWindow: 5,
            maximumEntries: 3
        )
        XCTAssertFalse(tracker.record(key: "a", signature: 1, timestamp: 0))
        XCTAssertTrue(tracker.record(key: "a", signature: 2, timestamp: 2))
        XCTAssertTrue(tracker.record(key: "a", signature: 3, timestamp: 9))
        for index in 0..<10 {
            _ = tracker.record(
                key: "bucket-\(index)",
                signature: index,
                timestamp: 40 + Double(index)
            )
        }
        XCTAssertLessThanOrEqual(tracker.entryCount, 3)
    }

    func testStableContainerKeyDetectsChangingItemsUnderPointer() {
        var tracker = TemporalMotionTracker<String>()

        XCTAssertFalse(tracker.record(
            key: "web-area-at-pointer",
            signature: 101,
            timestamp: 1
        ))
        XCTAssertTrue(tracker.record(
            key: "web-area-at-pointer",
            signature: 202,
            timestamp: 1.03
        ))
    }

    func testRecentMotionGateAllowsOnlyBriefSameDirectionContinuity() {
        var gate = RecentMotionGate<String>(continuityWindow: 0.12)

        XCTAssertFalse(gate.allows(
            key: "web-area",
            direction: 1,
            timestamp: 1
        ))
        gate.recordMovement(for: "web-area", direction: 1, timestamp: 1)
        XCTAssertTrue(gate.allows(
            key: "web-area",
            direction: 1,
            timestamp: 1.1
        ))
        XCTAssertFalse(gate.allows(
            key: "web-area",
            direction: -1,
            timestamp: 1.1
        ))
        XCTAssertFalse(gate.allows(
            key: "web-area",
            direction: 1,
            timestamp: 1.13
        ))
    }
}
