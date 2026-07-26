import Foundation

@main
struct TemporalMotionTrackerTests {
    static func main() {
        var tracker = TemporalMotionTracker<String>(
            validityWindow: 5,
            maximumEntries: 3
        )

        precondition(!tracker.record(key: "a", signature: 1, timestamp: 0))
        precondition(!tracker.record(key: "a", signature: 1, timestamp: 1))
        precondition(tracker.record(key: "a", signature: 2, timestamp: 2))
        precondition(!tracker.record(key: "a", signature: 2, timestamp: 3))
        precondition(tracker.record(key: "a", signature: 3, timestamp: 9))
        precondition(!tracker.record(key: "b", signature: 9, timestamp: 10))

        precondition(!tracker.record(
            key: "web-area-at-pointer",
            signature: 101,
            timestamp: 11
        ))
        precondition(tracker.record(
            key: "web-area-at-pointer",
            signature: 202,
            timestamp: 11.03
        ))

        var gate = RecentMotionGate<String>(continuityWindow: 0.12)
        precondition(!gate.allows(key: "web-area", direction: 1, timestamp: 12))
        gate.recordMovement(for: "web-area", direction: 1, timestamp: 12)
        precondition(gate.allows(key: "web-area", direction: 1, timestamp: 12.1))
        precondition(!gate.allows(key: "web-area", direction: -1, timestamp: 12.1))
        precondition(!gate.allows(key: "web-area", direction: 1, timestamp: 12.13))

        for index in 0..<10 {
            _ = tracker.record(
                key: "bucket-\(index)",
                signature: index,
                timestamp: 40 + Double(index)
            )
        }
        precondition(tracker.entryCount <= 3)
        print("TemporalMotionTrackerTests: passed")
    }
}
