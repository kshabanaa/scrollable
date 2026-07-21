import Foundation

/// Pure scroll-distance/rate model, separated from the event tap so its edge
/// cases can be tested without macOS privacy permissions.
struct ScrollCadence {
    private(set) var accumulatedDelta = 0.0
    private var direction = 0
    private var lastCandidateTime = -Double.infinity

    mutating func reset() {
        accumulatedDelta = 0
        direction = 0
        lastCandidateTime = -Double.infinity
    }

    mutating func candidate(
        magnitude: Double,
        signedDelta: Double,
        timestamp: Double,
        density: Double
    ) -> Double? {
        guard magnitude > 0, signedDelta != 0 else { return nil }

        let newDirection = signedDelta > 0 ? 1 : -1
        if direction != 0, direction != newDirection {
            accumulatedDelta = 0
        }
        direction = newDirection
        accumulatedDelta += magnitude

        let clampedDensity = min(max(density, 0), 1)
        let threshold = 55.0 - (clampedDensity * 35.0)
        let minimumInterval = 0.050 + ((1.0 - clampedDensity) * 0.075)

        guard accumulatedDelta >= threshold,
              timestamp - lastCandidateTime >= minimumInterval else { return nil }

        let intensity = min(max(accumulatedDelta / (threshold * 2.5), 0.25), 1)
        accumulatedDelta.formTruncatingRemainder(dividingBy: threshold)
        lastCandidateTime = timestamp
        return intensity
    }
}

