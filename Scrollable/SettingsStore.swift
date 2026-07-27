import Foundation

enum SoundProfile: String, CaseIterable, Codable, Identifiable, Sendable {
    case linen
    case timber
    case glass
    case relay
    case pebble
    case paper
    case orbit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .linen: "Linen"
        case .timber: "Timber"
        case .glass: "Glasswork"
        case .relay: "Relay"
        case .pebble: "Pebble"
        case .paper: "Paperfold"
        case .orbit: "Orbit"
        }
    }

    var subtitle: String {
        switch self {
        case .linen: "Soft and understated"
        case .timber: "Warm wooden ticks"
        case .glass: "Light crystalline taps"
        case .relay: "Precise mechanical clicks"
        case .pebble: "Rounded natural knocks"
        case .paper: "Dry folded-paper flicks"
        case .orbit: "Minimal digital pulses"
        }
    }

    var symbolName: String {
        switch self {
        case .linen: "circle.dotted"
        case .timber: "tree"
        case .glass: "diamond"
        case .relay: "switch.2"
        case .pebble: "circle.hexagongrid"
        case .paper: "doc"
        case .orbit: "circle.hexagonpath"
        }
    }
}

enum FeedbackMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case soundAndHaptics
    case soundOnly
    case hapticsOnly

    var id: String { rawValue }

    var title: String {
        switch self {
        case .soundAndHaptics: "Sound + Haptics"
        case .soundOnly: "Sound Only"
        case .hapticsOnly: "Haptics Only"
        }
    }

    var usesAudio: Bool { self != .hapticsOnly }
    var usesHaptics: Bool { self != .soundOnly }
}

struct SettingsSnapshot: Equatable, Sendable {
    var isEnabled: Bool
    var feedbackMode: FeedbackMode
    var volume: Double
    var keepsFeedbackVolumeConsistent: Bool
    var density: Double
    var selectedSound: SoundProfile
    var pauseUntil: Date?
    var hasCompletedOnboarding: Bool
    var eventSource: ScrollEventSourceKind
    var excludedBundleIdentifiers: Set<String>

    static let defaults = SettingsSnapshot(
        isEnabled: false,
        feedbackMode: .soundAndHaptics,
        volume: 0.28,
        keepsFeedbackVolumeConsistent: false,
        density: 0.58,
        selectedSound: .linen,
        pauseUntil: nil,
        hasCompletedOnboarding: false,
        eventSource: .coreGraphics,
        excludedBundleIdentifiers: []
    )
}

protocol SettingsStoring: AnyObject {
    func load() -> SettingsSnapshot
    func save(_ snapshot: SettingsSnapshot)
    func reset() -> SettingsSnapshot
}

/// Typed, local-only UserDefaults persistence with idempotent legacy migration.
final class SettingsStore: SettingsStoring {
    static let currentSchemaVersion = 3

    private enum Key {
        static let schemaVersion = "settings.schemaVersion"
        static let enabled = "settings.enabled"
        static let feedbackMode = "settings.feedbackMode"
        static let volume = "settings.volume"
        static let keepsFeedbackVolumeConsistent =
            "settings.keepsFeedbackVolumeConsistent"
        static let density = "settings.density"
        static let sound = "settings.sound"
        static let pauseUntil = "settings.pauseUntil"
        static let onboarding = "settings.onboardingComplete"
        static let eventSource = "settings.eventSource"
        static let exclusions = "settings.excludedBundleIdentifiers"

        static let legacyEnabled = "enabled"
        static let legacyHaptics = "haptics"
        static let legacyVolume = "volume"
        static let legacyDensity = "density"
        static let legacySound = "sound"
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func load() -> SettingsSnapshot {
        migrateIfNeeded()
        let fallback = SettingsSnapshot.defaults
        let pauseDate = defaults.object(forKey: Key.pauseUntil) as? Date
        let validPause = pauseDate.flatMap { $0 > Date() ? $0 : nil }
        return SettingsSnapshot(
            isEnabled: value(
                forKey: Key.enabled,
                fallback: fallback.isEnabled
            ),
            feedbackMode: FeedbackMode(
                rawValue: defaults.string(forKey: Key.feedbackMode) ?? ""
            ) ?? fallback.feedbackMode,
            volume: clamp(
                value(forKey: Key.volume, fallback: fallback.volume)
            ),
            keepsFeedbackVolumeConsistent: value(
                forKey: Key.keepsFeedbackVolumeConsistent,
                fallback: fallback.keepsFeedbackVolumeConsistent
            ),
            density: clamp(
                value(forKey: Key.density, fallback: fallback.density)
            ),
            selectedSound: SoundProfile(
                rawValue: defaults.string(forKey: Key.sound) ?? ""
            ) ?? fallback.selectedSound,
            pauseUntil: validPause,
            hasCompletedOnboarding: value(
                forKey: Key.onboarding,
                fallback: fallback.hasCompletedOnboarding
            ),
            eventSource: ScrollEventSourceKind(
                rawValue: defaults.string(forKey: Key.eventSource) ?? ""
            ) ?? fallback.eventSource,
            excludedBundleIdentifiers: Set(
                defaults.stringArray(forKey: Key.exclusions) ?? []
            )
        )
    }

    func save(_ snapshot: SettingsSnapshot) {
        defaults.set(Self.currentSchemaVersion, forKey: Key.schemaVersion)
        defaults.set(snapshot.isEnabled, forKey: Key.enabled)
        defaults.set(snapshot.feedbackMode.rawValue, forKey: Key.feedbackMode)
        defaults.set(clamp(snapshot.volume), forKey: Key.volume)
        defaults.set(
            snapshot.keepsFeedbackVolumeConsistent,
            forKey: Key.keepsFeedbackVolumeConsistent
        )
        defaults.set(clamp(snapshot.density), forKey: Key.density)
        defaults.set(snapshot.selectedSound.rawValue, forKey: Key.sound)
        defaults.set(snapshot.pauseUntil, forKey: Key.pauseUntil)
        defaults.set(
            snapshot.hasCompletedOnboarding,
            forKey: Key.onboarding
        )
        defaults.set(snapshot.eventSource.rawValue, forKey: Key.eventSource)
        defaults.set(
            snapshot.excludedBundleIdentifiers.sorted(),
            forKey: Key.exclusions
        )
    }

    func reset() -> SettingsSnapshot {
        for key in [
            Key.schemaVersion, Key.enabled, Key.feedbackMode, Key.volume,
            Key.keepsFeedbackVolumeConsistent, Key.density, Key.sound,
            Key.pauseUntil, Key.onboarding,
            Key.eventSource, Key.exclusions, Key.legacyEnabled,
            Key.legacyHaptics, Key.legacyVolume, Key.legacyDensity,
            Key.legacySound
        ] {
            defaults.removeObject(forKey: key)
        }
        save(.defaults)
        return .defaults
    }

    private func migrateIfNeeded() {
        let version = defaults.integer(forKey: Key.schemaVersion)
        guard version < Self.currentSchemaVersion else { return }

        if version == 0 {
            if defaults.object(forKey: Key.legacyEnabled) != nil {
                defaults.set(
                    defaults.bool(forKey: Key.legacyEnabled),
                    forKey: Key.enabled
                )
                if defaults.object(forKey: Key.legacyHaptics) != nil {
                    defaults.set(
                        defaults.bool(forKey: Key.legacyHaptics)
                            ? FeedbackMode.soundAndHaptics.rawValue
                            : FeedbackMode.soundOnly.rawValue,
                        forKey: Key.feedbackMode
                    )
                }
                if defaults.object(forKey: Key.legacyVolume) != nil {
                    defaults.set(
                        defaults.double(forKey: Key.legacyVolume),
                        forKey: Key.volume
                    )
                }
                if defaults.object(forKey: Key.legacyDensity) != nil {
                    defaults.set(
                        defaults.double(forKey: Key.legacyDensity),
                        forKey: Key.density
                    )
                }
                defaults.set(true, forKey: Key.onboarding)
            }
            if let legacySound = defaults.string(forKey: Key.legacySound) {
                let mappedSound: SoundProfile
                switch legacySound {
                case "mechanical": mappedSound = .relay
                case "glass": mappedSound = .glass
                case "wooden": mappedSound = .timber
                case "bubble": mappedSound = .pebble
                case "digital": mappedSound = .orbit
                default: mappedSound = .linen
                }
                defaults.set(mappedSound.rawValue, forKey: Key.sound)
            }
        }

        if defaults.object(forKey: Key.eventSource) == nil {
            defaults.set(
                ScrollEventSourceKind.coreGraphics.rawValue,
                forKey: Key.eventSource
            )
        }
        defaults.set(Self.currentSchemaVersion, forKey: Key.schemaVersion)
    }

    private func value<T>(forKey key: String, fallback: T) -> T {
        defaults.object(forKey: key) as? T ?? fallback
    }

    private func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }
}

/// Diagnostic-only store selected by --transient-settings. It allows UI and
/// accessibility audits without reading or writing any preference domain.
final class InMemorySettingsStore: SettingsStoring {
    private var snapshot: SettingsSnapshot

    init(snapshot: SettingsSnapshot = .defaults) {
        self.snapshot = snapshot
    }

    func load() -> SettingsSnapshot {
        snapshot
    }

    func save(_ snapshot: SettingsSnapshot) {
        self.snapshot = snapshot
    }

    func reset() -> SettingsSnapshot {
        snapshot = .defaults
        return snapshot
    }
}
