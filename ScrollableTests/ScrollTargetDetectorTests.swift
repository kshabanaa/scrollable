import XCTest
@testable import Scrollable

final class ScrollTargetDetectorTests: XCTestCase {
    func testKnownScrollRangeAllowsOnlyDirectionsWithRemainingTravel() {
        typealias Detector = ScrollTargetDetector

        XCTAssertEqual(Detector.scrollBarDecision(
            value: 0.5,
            reportedMinimum: 0,
            reportedMaximum: 1,
            enabled: true,
            verticalDelta: 1
        ), .allowed)
        XCTAssertEqual(Detector.scrollBarDecision(
            value: 0,
            reportedMinimum: 0,
            reportedMaximum: 1,
            enabled: true,
            verticalDelta: 1
        ), .blocked)
        XCTAssertEqual(Detector.scrollBarDecision(
            value: 1,
            reportedMinimum: 0,
            reportedMaximum: 1,
            enabled: true,
            verticalDelta: -1
        ), .blocked)
        XCTAssertEqual(Detector.scrollBarDecision(
            value: 0.5,
            reportedMinimum: 0,
            reportedMaximum: 1,
            enabled: true,
            verticalDelta: -1
        ), .allowed)
    }

    func testNormalizedFallbackStillBlocksBothBoundaries() {
        typealias Detector = ScrollTargetDetector

        XCTAssertEqual(Detector.scrollBarDecision(
            value: 0,
            reportedMinimum: 0,
            reportedMaximum: 0,
            enabled: true,
            verticalDelta: 1
        ), .blocked)
        XCTAssertEqual(Detector.scrollBarDecision(
            value: 0.4,
            reportedMinimum: 0,
            reportedMaximum: 0,
            enabled: true,
            verticalDelta: 1
        ), .allowed)
        XCTAssertEqual(Detector.scrollBarDecision(
            value: 1,
            reportedMinimum: 0,
            reportedMaximum: 0,
            enabled: true,
            verticalDelta: -1
        ), .blocked)
    }

    func testDisabledAndUnusableRangesDoNotProduceFalsePositives() {
        typealias Detector = ScrollTargetDetector

        XCTAssertEqual(Detector.scrollBarDecision(
            value: 0.5,
            reportedMinimum: 0,
            reportedMaximum: 1,
            enabled: false,
            verticalDelta: -1
        ), .blocked)
        XCTAssertEqual(Detector.scrollBarDecision(
            value: nil,
            reportedMinimum: nil,
            reportedMaximum: nil,
            enabled: true,
            verticalDelta: -1
        ), .unknown)
        XCTAssertEqual(Detector.scrollBarDecision(
            value: 4,
            reportedMinimum: nil,
            reportedMaximum: nil,
            enabled: true,
            verticalDelta: -1
        ), .unknown)
    }
}
