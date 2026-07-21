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
        XCTAssertFalse(tracker.record(key: "a", signature: 3, timestamp: 9))
        for index in 0..<10 {
            _ = tracker.record(
                key: "bucket-\(index)",
                signature: index,
                timestamp: 40 + Double(index)
            )
        }
        XCTAssertLessThanOrEqual(tracker.entryCount, 3)
    }
}
