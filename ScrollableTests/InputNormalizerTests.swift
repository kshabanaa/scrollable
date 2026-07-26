import XCTest
@testable import Scrollable

final class InputNormalizerXCTests: XCTestCase {
    func testTrackpadAndMouseUseSeparateUnits() {
        var normalizer = InputNormalizer()
        let trackpad = normalizer.normalize(raw(
            y: 4, point: 4, continuous: true, time: 1
        ))
        XCTAssertEqual(trackpad?.signedDistance, 4)
        XCTAssertEqual(trackpad?.device, .trackpad)

        normalizer.reset()
        let mouse = normalizer.normalize(raw(
            y: -1, line: -1, continuous: false, time: 1
        ))
        XCTAssertEqual(mouse?.signedDistance, -10)
        XCTAssertEqual(mouse?.device, .mouse)
    }

    func testHorizontalDominantGestureIsIgnored() {
        var normalizer = InputNormalizer()
        XCTAssertNil(normalizer.normalize(raw(
            x: 10, y: 2, point: 2, continuous: true, time: 1
        )))
    }

    func testMomentumAndEndMetadataSurviveNormalization() {
        var normalizer = InputNormalizer()
        let momentum = normalizer.normalize(raw(
            y: 3,
            point: 3,
            continuous: true,
            momentum: .changed,
            time: 1
        ))
        XCTAssertEqual(momentum?.isMomentum, true)

        let ended = normalizer.normalize(raw(
            y: 0,
            continuous: true,
            phase: .ended,
            time: 1.1
        ))
        XCTAssertEqual(ended?.endsGesture, true)
    }

    private func raw(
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
}
