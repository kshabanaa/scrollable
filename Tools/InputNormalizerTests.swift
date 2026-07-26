import Foundation

@main
struct InputNormalizerTests {
    static func main() {
        testTrackpadAndMouseScaling()
        testHorizontalIgnored()
        testVelocityAndDirectionReset()
        testGestureEndPassesThrough()
        print("InputNormalizerTests: passed")
    }

    private static func raw(
        x: Double = 0,
        y: Double,
        point: Double = 0,
        line: Double = 0,
        continuous: Bool,
        phase: ScrollGesturePhase = .changed,
        momentum: ScrollGesturePhase = .none,
        time: TimeInterval
    ) -> RawScrollEvent {
        RawScrollEvent(
            horizontalDelta: x,
            verticalDelta: y,
            pointVerticalDelta: point,
            lineVerticalDelta: line,
            location: .zero,
            isContinuous: continuous,
            gesturePhase: phase,
            momentumPhase: momentum,
            timestamp: time
        )
    }

    private static func testTrackpadAndMouseScaling() {
        var normalizer = InputNormalizer()
        let trackpad = normalizer.normalize(raw(
            y: 4, point: 4, continuous: true, time: 1
        ))
        precondition(trackpad?.signedDistance == 4)
        precondition(trackpad?.device == .trackpad)

        normalizer.reset()
        let mouse = normalizer.normalize(raw(
            y: -1, line: -1, continuous: false, time: 1
        ))
        precondition(mouse?.signedDistance == -10)
        precondition(mouse?.device == .mouse)
    }

    private static func testHorizontalIgnored() {
        var normalizer = InputNormalizer()
        precondition(normalizer.normalize(raw(
            x: 10, y: 2, point: 2, continuous: true, time: 1
        )) == nil)
    }

    private static func testVelocityAndDirectionReset() {
        var normalizer = InputNormalizer()
        _ = normalizer.normalize(raw(
            y: 5, point: 5, continuous: true, time: 1
        ))
        let fast = normalizer.normalize(raw(
            y: 5, point: 5, continuous: true, time: 1.01
        ))
        precondition((fast?.velocity ?? 0) > 0)
        let reversed = normalizer.normalize(raw(
            y: -5, point: -5, continuous: true, time: 1.02
        ))
        precondition(abs((reversed?.velocity ?? 0) - 500) < 0.001)
    }

    private static func testGestureEndPassesThrough() {
        var normalizer = InputNormalizer()
        let ended = normalizer.normalize(raw(
            y: 0,
            continuous: true,
            phase: .ended,
            time: 1
        ))
        precondition(ended?.endsGesture == true)
    }
}
