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
        precondition(!tracker.record(key: "a", signature: 3, timestamp: 9))
        precondition(!tracker.record(key: "b", signature: 9, timestamp: 10))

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
