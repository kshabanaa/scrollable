import Foundation

struct NormalizedScrollEvent: Equatable, Sendable {
    let signedDistance: Double
    let velocity: Double
    let device: ScrollDeviceKind
    let isMomentum: Bool
    let gesturePhase: ScrollGesturePhase
    let momentumPhase: ScrollGesturePhase
    let timestamp: TimeInterval

    var distance: Double { abs(signedDistance) }
    var direction: Int { signedDistance > 0 ? 1 : signedDistance < 0 ? -1 : 0 }
    var endsGesture: Bool {
        gesturePhase == .ended || gesturePhase == .cancelled ||
            momentumPhase == .ended || momentumPhase == .cancelled
    }
}

/// Converts precise point deltas and discrete line deltas to bounded common
/// units. It stores only the immediately previous timing/direction values.
struct InputNormalizer {
    private var lastTimestamp: TimeInterval?
    private var lastDirection = 0
    private var smoothedVelocity = 0.0

    mutating func reset() {
        lastTimestamp = nil
        lastDirection = 0
        smoothedVelocity = 0
    }

    mutating func normalize(_ event: RawScrollEvent) -> NormalizedScrollEvent? {
        let device: ScrollDeviceKind = event.isContinuous ? .trackpad : .mouse
        let rawY: Double
        let scale: Double
        if event.isContinuous {
            rawY = event.pointVerticalDelta != 0
                ? event.pointVerticalDelta : event.verticalDelta
            scale = 1
        } else {
            rawY = event.lineVerticalDelta != 0
                ? event.lineVerticalDelta : event.verticalDelta
            scale = 10
        }

        let signedDistance = min(max(rawY * scale, -160), 160)
        if signedDistance == 0 {
            if event.gesturePhase == .ended ||
                event.gesturePhase == .cancelled ||
                event.momentumPhase == .ended ||
                event.momentumPhase == .cancelled {
                return NormalizedScrollEvent(
                    signedDistance: 0,
                    velocity: 0,
                    device: device,
                    isMomentum: event.momentumPhase != .none,
                    gesturePhase: event.gesturePhase,
                    momentumPhase: event.momentumPhase,
                    timestamp: event.timestamp
                )
            }
            return nil
        }

        // The MVP is vertical-only. Ignore gestures whose horizontal movement
        // clearly dominates, while allowing small diagonal finger drift.
        if abs(event.horizontalDelta) > abs(event.verticalDelta) * 1.35 {
            return nil
        }

        let direction = signedDistance > 0 ? 1 : -1
        let elapsed: TimeInterval
        if let lastTimestamp, event.timestamp >= lastTimestamp {
            elapsed = event.timestamp - lastTimestamp
        } else {
            elapsed = 0
        }

        if elapsed > 0.25 || direction != lastDirection {
            smoothedVelocity = 0
        }
        let instantaneous = elapsed > 0
            ? min(abs(signedDistance) / max(elapsed, 0.001), 8_000)
            : 0
        smoothedVelocity = smoothedVelocity == 0
            ? instantaneous
            : (smoothedVelocity * 0.65) + (instantaneous * 0.35)

        lastTimestamp = event.timestamp
        lastDirection = direction
        return NormalizedScrollEvent(
            signedDistance: signedDistance,
            velocity: smoothedVelocity,
            device: device,
            isMomentum: event.momentumPhase != .none,
            gesturePhase: event.gesturePhase,
            momentumPhase: event.momentumPhase,
            timestamp: event.timestamp
        )
    }
}
