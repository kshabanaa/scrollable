import Foundation

@main
struct ScrollTargetDecisionTests {
    static func main() {
        typealias Detector = ScrollTargetDetector

        precondition(Detector.scrollBarDecision(
            value: 0.5, reportedMinimum: 0, reportedMaximum: 1,
            enabled: true, verticalDelta: 1
        ) == .allowed)
        precondition(Detector.scrollBarDecision(
            value: 0, reportedMinimum: 0, reportedMaximum: 1,
            enabled: true, verticalDelta: 1
        ) == .blocked)
        precondition(Detector.scrollBarDecision(
            value: 1, reportedMinimum: 0, reportedMaximum: 1,
            enabled: true, verticalDelta: -1
        ) == .blocked)
        precondition(Detector.scrollBarDecision(
            value: 0.5, reportedMinimum: 0, reportedMaximum: 1,
            enabled: true, verticalDelta: -1
        ) == .allowed)

        // Safari sometimes reports a useful normalized value with 0...0
        // limits. The fallback must still enforce both boundaries.
        precondition(Detector.scrollBarDecision(
            value: 0, reportedMinimum: 0, reportedMaximum: 0,
            enabled: true, verticalDelta: 1
        ) == .blocked)
        precondition(Detector.scrollBarDecision(
            value: 0.4, reportedMinimum: 0, reportedMaximum: 0,
            enabled: true, verticalDelta: 1
        ) == .allowed)
        precondition(Detector.scrollBarDecision(
            value: 1, reportedMinimum: 0, reportedMaximum: 0,
            enabled: true, verticalDelta: -1
        ) == .blocked)

        precondition(Detector.scrollBarDecision(
            value: 0.5, reportedMinimum: 0, reportedMaximum: 1,
            enabled: false, verticalDelta: -1
        ) == .blocked)
        precondition(Detector.scrollBarDecision(
            value: nil, reportedMinimum: nil, reportedMaximum: nil,
            enabled: true, verticalDelta: -1
        ) == .unknown)
        precondition(Detector.scrollBarDecision(
            value: 4, reportedMinimum: nil, reportedMaximum: nil,
            enabled: true, verticalDelta: -1
        ) == .unknown)

        print("ScrollTargetDecisionTests: passed")
    }
}
