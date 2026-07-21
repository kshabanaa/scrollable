import Foundation

@main
struct ScrollCadenceTests {
    static func main() {
        testThresholdAndRateLimit()
        testDirectionReversalResetsDistance()
        testResetClearsState()
        testDensityOrdering()
        print("ScrollCadenceTests: passed")
    }

    private static func testThresholdAndRateLimit() {
        var cadence = ScrollCadence()
        precondition(cadence.candidate(magnitude: 20, signedDelta: -1, timestamp: 1, density: 0.6) == nil)
        precondition(cadence.candidate(magnitude: 20, signedDelta: -1, timestamp: 1.1, density: 0.6) != nil)
        precondition(cadence.candidate(magnitude: 40, signedDelta: -1, timestamp: 1.12, density: 0.6) == nil)
        precondition(cadence.candidate(magnitude: 1, signedDelta: -1, timestamp: 1.2, density: 0.6) != nil)
    }

    private static func testDirectionReversalResetsDistance() {
        var cadence = ScrollCadence()
        precondition(cadence.candidate(magnitude: 25, signedDelta: -1, timestamp: 1, density: 0.6) == nil)
        precondition(cadence.candidate(magnitude: 10, signedDelta: 1, timestamp: 1.1, density: 0.6) == nil)
        precondition(cadence.candidate(magnitude: 25, signedDelta: 1, timestamp: 1.2, density: 0.6) != nil)
    }

    private static func testResetClearsState() {
        var cadence = ScrollCadence()
        _ = cadence.candidate(magnitude: 30, signedDelta: -1, timestamp: 1, density: 0.6)
        cadence.reset()
        precondition(cadence.accumulatedDelta == 0)
        precondition(cadence.candidate(magnitude: 20, signedDelta: -1, timestamp: 1.01, density: 0.6) == nil)
    }

    private static func testDensityOrdering() {
        var sparse = ScrollCadence()
        var dense = ScrollCadence()
        precondition(sparse.candidate(magnitude: 25, signedDelta: -1, timestamp: 1, density: 0) == nil)
        precondition(dense.candidate(magnitude: 25, signedDelta: -1, timestamp: 1, density: 1) != nil)
    }
}

