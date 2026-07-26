import XCTest
@testable import Scrollable

final class DetentSchedulerXCTests: XCTestCase {
    func testDirectionReversalDropsStaleDistance() {
        var scheduler = DetentScheduler()
        let config = DetentScheduler.Configuration(density: 0.6)
        _ = scheduler.schedule(
            event(distance: 20, time: 1),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        )
        XCTAssertTrue(scheduler.schedule(
            event(distance: -5, time: 1.1),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        ).isEmpty)
        XCTAssertEqual(scheduler.accumulatedDistance, 5)
    }

    func testIndependentAudioAndHapticRateCaps() {
        var scheduler = DetentScheduler()
        var config = DetentScheduler.Configuration(density: 1)
        config.trackpadBurstBudget = 1
        let first = scheduler.schedule(
            event(distance: 20, time: 1),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        )
        XCTAssertEqual(first.first?.playsAudio, true)
        XCTAssertEqual(first.first?.performsHaptic, true)

        let second = scheduler.schedule(
            event(distance: 20, time: 1.05),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        )
        XCTAssertEqual(second.first?.playsAudio, true)
        XCTAssertEqual(second.first?.performsHaptic, false)
    }

    func testRateLimitedFastDetentRemainsPending() {
        var scheduler = DetentScheduler()
        var config = DetentScheduler.Configuration(density: 1)
        config.trackpadBurstBudget = 1

        let first = scheduler.schedule(
            event(distance: 20, time: 1),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: false
        )
        XCTAssertEqual(first.first?.playsAudio, true)

        let rateLimited = scheduler.schedule(
            event(distance: 30, time: 1.01, velocity: 8_000),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: false
        )
        XCTAssertTrue(rateLimited.isEmpty)
        XCTAssertGreaterThanOrEqual(
            scheduler.accumulatedDistance,
            scheduler.threshold(
                for: event(distance: 1, time: 1.01, velocity: 8_000),
                density: 1
            )
        )

        let resumed = scheduler.schedule(
            event(distance: 1, time: 1.04, velocity: 8_000),
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: false
        )
        XCTAssertEqual(resumed.first?.playsAudio, true)
    }

    func testMomentumIsBoundedAndRetainsAtMostOnePendingDetent() {
        var scheduler = DetentScheduler()
        var config = DetentScheduler.Configuration(density: 1)
        config.trackpadBurstBudget = 3
        config.momentumBurstBudget = 1
        let event = event(
            distance: 160,
            time: 1,
            velocity: 500,
            momentum: true
        )
        XCTAssertLessThanOrEqual(scheduler.schedule(
            event,
            configuration: config,
            audioEnabled: true,
            hapticsEnabled: true
        ).count, 1)
        XCTAssertLessThanOrEqual(
            scheduler.accumulatedDistance,
            scheduler.threshold(for: event, density: 1)
        )
    }

    func testHapticOnlyAndGestureEnd() {
        var scheduler = DetentScheduler()
        let output = scheduler.schedule(
            event(distance: 50, time: 1),
            configuration: .init(density: 1),
            audioEnabled: false,
            hapticsEnabled: true
        )
        XCTAssertTrue(output.allSatisfy {
            !$0.playsAudio && $0.performsHaptic
        })
        _ = scheduler.schedule(
            event(distance: 0, time: 1.1, phase: .ended),
            configuration: .init(),
            audioEnabled: true,
            hapticsEnabled: true
        )
        XCTAssertEqual(scheduler.accumulatedDistance, 0)
    }

    private func event(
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
}
