import CoreGraphics
import Foundation

enum ScrollDeviceKind: String, Codable, Sendable {
    case trackpad
    case mouse
}

enum ScrollGesturePhase: String, Codable, Sendable {
    case none
    case mayBegin
    case began
    case changed
    case stationary
    case ended
    case cancelled

    init(eventPhaseRawValue rawValue: UInt) {
        switch rawValue {
        case 1: self = .began
        case 2: self = .stationary
        case 4: self = .changed
        case 8: self = .ended
        case 16: self = .cancelled
        case 32: self = .mayBegin
        default: self = .none
        }
    }
}

struct RawScrollEvent: Sendable {
    let horizontalDelta: Double
    let verticalDelta: Double
    let pointVerticalDelta: Double
    let lineVerticalDelta: Double
    let location: CGPoint
    let isContinuous: Bool
    let gesturePhase: ScrollGesturePhase
    let momentumPhase: ScrollGesturePhase
    let timestamp: TimeInterval
}

enum ScrollEventSourceKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case coreGraphics
    case appKit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .coreGraphics: "Input Monitoring"
        case .appKit: "AppKit diagnostic"
        }
    }
}

/// A listen-only stream. Implementations observe scroll metadata and must
/// return the original event unchanged or use a passive global monitor.
protocol ScrollEventSource: AnyObject {
    var kind: ScrollEventSourceKind { get }
    var isRunning: Bool { get }
    var onEvent: ((RawScrollEvent) -> Void)? { get set }
    var onRunningChanged: ((Bool) -> Void)? { get set }

    @discardableResult
    func start() -> Bool
    func stop()
}
