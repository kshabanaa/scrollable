import Foundation

struct FeedbackEmission: Equatable, Sendable {
    let intensity: Double
    let playsAudio: Bool
    let performsHaptic: Bool
}

/// Pure, deterministic cadence and independent rate-cap model.
struct DetentScheduler {
    struct Configuration: Equatable, Sendable {
        var density: Double = 0.6
        var audioMinimumInterval: TimeInterval = 0.035
        var hapticMinimumInterval: TimeInterval = 0.075
        var trackpadBurstBudget = 2
        var mouseBurstBudget = 1
        var momentumBurstBudget = 1
    }

    private(set) var accumulatedDistance = 0.0
    private var direction = 0
    private var lastAudioTime = -Double.infinity
    private var lastHapticTime = -Double.infinity

    mutating func reset() {
        accumulatedDistance = 0
        direction = 0
        lastAudioTime = -Double.infinity
        lastHapticTime = -Double.infinity
    }

    mutating func resetGesture() {
        accumulatedDistance = 0
        direction = 0
    }

    mutating func schedule(
        _ event: NormalizedScrollEvent,
        configuration: Configuration,
        audioEnabled: Bool,
        hapticsEnabled: Bool
    ) -> [FeedbackEmission] {
        if event.endsGesture {
            resetGesture()
            return []
        }
        guard event.distance > 0, event.direction != 0 else { return [] }

        if direction != 0, direction != event.direction {
            accumulatedDistance = 0
        }
        direction = event.direction
        accumulatedDistance += event.distance

        let threshold = threshold(for: event, density: configuration.density)
        let deviceBudget = event.device == .trackpad
            ? configuration.trackpadBurstBudget
            : configuration.mouseBurstBudget
        let budget = max(
            min(
                deviceBudget,
                event.isMomentum
                    ? configuration.momentumBurstBudget
                    : deviceBudget
            ),
            0
        )

        var emissions: [FeedbackEmission] = []
        var candidates = 0
        while accumulatedDistance >= threshold && candidates < budget {
            let audioAllowed = audioEnabled &&
                event.timestamp - lastAudioTime >= configuration.audioMinimumInterval
            let hapticAllowed = hapticsEnabled &&
                event.timestamp - lastHapticTime >= configuration.hapticMinimumInterval
            // Keep one detent pending while both outputs are rate-limited.
            // Consuming it here can starve a fast gesture when subsequent
            // high-speed deltas are small or begin decaying into momentum.
            guard audioAllowed || hapticAllowed else { break }

            accumulatedDistance -= threshold
            candidates += 1

            if audioAllowed { lastAudioTime = event.timestamp }
            if hapticAllowed { lastHapticTime = event.timestamp }
            let ratio = min(max(event.velocity / 1_400, 0), 1)
            emissions.append(FeedbackEmission(
                intensity: 0.35 + (ratio * 0.65),
                playsAudio: audioAllowed,
                performsHaptic: hapticAllowed
            ))
        }

        // Drop excess work instead of queuing a future burst, but retain one
        // ready detent so sustained fast scrolling resumes exactly when the
        // independent output rate caps allow it.
        if accumulatedDistance >= threshold {
            accumulatedDistance = threshold
        }
        return emissions
    }

    func threshold(
        for event: NormalizedScrollEvent,
        density: Double
    ) -> Double {
        let clampedDensity = min(max(density, 0), 1)
        let base: Double
        switch event.device {
        case .trackpad:
            base = 42 - (clampedDensity * 26)
        case .mouse:
            base = 12 - (clampedDensity * 6)
        }

        let velocityFactor = min(max(event.velocity / 2_000, 0), 1)
        let fastScrollSpacing = 1 + (velocityFactor * 0.55)
        let momentumSpacing = event.isMomentum ? 1.25 : 1
        return base * fastScrollSpacing * momentumSpacing
    }
}
