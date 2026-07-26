import Foundation

@main
struct DetentSchedulerTests {
    static func main() {
        testSeparateDeviceThresholds()
        testDirectionReversalDropsStaleDistance()
        testIndependentRateCaps()
        testMomentumAndBurstBounds()
        testHapticOnlyMode()
        testEndResetsGesture()
        print("DetentSchedulerTests: passed")
    }

    private static func event(
        distance: Double,
        time: TimeInterval,
        device: ScrollDeviceKind = .trackpad,
        velocity: Double = 0,
        momentum: Bool = false,
        phase: ScrollGesturePhase = .changed
    ) -> NormalizedScrollEvent {
        NormalizedScrollEvent(
            signedDistance: distance,
            velocity: velocity,
            device: device,
            isMomentum: momentum,
            gesturePhase: phase,
            momentumPhase: momentum ? .changed : .none,
            timestamp: time
        )
    }

    private static func testSeparateDeviceThresholds() {
        var scheduler = DetentScheduler()
        let config = DetentScheduler.Configuration(density: 0.6)
        precondition(scheduler.schedule(
            event(distance: 10, time: 1, device: .trackpad),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: false
        ).isEmpty)
        scheduler.reset()
        precondition(scheduler.schedule(
            event(distance: 11, time: 1, device: .mouse),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: false
        ).count == 1)
    }

    private static func testDirectionReversalDropsStaleDistance() {
        var scheduler = DetentScheduler()
        let config = DetentScheduler.Configuration(density: 0.6)
        _ = scheduler.schedule(
            event(distance: 20, time: 1),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        )
        let reversed = scheduler.schedule(
            event(distance: -5, time: 1.1),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        )
        precondition(reversed.isEmpty)
        precondition(scheduler.accumulatedDistance == 5)
    }

    private static func testIndependentRateCaps() {
        var scheduler = DetentScheduler()
        var config = DetentScheduler.Configuration(density: 1)
        config.trackpadBurstBudget = 1
        let first = scheduler.schedule(
            event(distance: 20, time: 1),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        )
        precondition(first == [FeedbackEmission(
            intensity: 0.35,
            playsAudio: true,
            performsHaptic: true
        )])
        let second = scheduler.schedule(
            event(distance: 20, time: 1.05),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        )
        precondition(second.count == 1)
        precondition(second[0].playsAudio)
        precondition(!second[0].performsHaptic)
    }

    private static func testMomentumAndBurstBounds() {
        var scheduler = DetentScheduler()
        var config = DetentScheduler.Configuration(density: 1)
        config.trackpadBurstBudget = 3
        config.momentumBurstBudget = 1
        let output = scheduler.schedule(
            event(distance: 160, time: 1, velocity: 500, momentum: true),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        )
        precondition(output.count <= 1)
        precondition(scheduler.accumulatedDistance <=
            scheduler.threshold(
                for: event(distance: 1, time: 1, velocity: 500, momentum: true),
                density: 1
            ))
    }

    private static func testHapticOnlyMode() {
        var scheduler = DetentScheduler()
        let output = scheduler.schedule(
            event(distance: 50, time: 1),
            configuration: .init(density: 1),
            audioEnabled: false,
            hapticsEnabled: true
        )
        precondition(output.allSatisfy {
            !$0.playsAudio && $0.performsHaptic
        })
    }

    private static func testEndResetsGesture() {
        var scheduler = DetentScheduler()
        _ = scheduler.schedule(
            event(distance: 10, time: 1),
            configuration: .init(),
            audioEnabled: true,
            hapticsEnabled: true
        )
        _ = scheduler.schedule(
            event(distance: 0, time: 1.1, phase: .ended),
            configuration: .init(),
            audioEnabled: true,
            hapticsEnabled: true
        )
        precondition(scheduler.accumulatedDistance == 0)
    }
}
