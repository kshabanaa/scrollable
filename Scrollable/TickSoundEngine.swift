import AVFoundation
import Foundation

/// A small prepared player pool per profile. Long macOS alert files are capped
/// so they behave as short scroll transients; the bundled click is already a
/// single, mostly silent 0.5-second asset and is allowed to finish naturally.
@MainActor
final class TickSoundEngine {
    private let poolSize = 6
    private var pools: [AppModel.SoundProfile: [AVAudioPlayer]] = [:]
    private var indices: [AppModel.SoundProfile: Int] = [:]
    private var playbackTokens: [ObjectIdentifier: UInt] = [:]
    private(set) var lastError: String?

    init() {
        for profile in AppModel.SoundProfile.allCases {
            guard let url = soundURL(for: profile) else {
                pools[profile] = []
                continue
            }
            let players = (0..<poolSize).compactMap { _ -> AVAudioPlayer? in
                guard let player = try? AVAudioPlayer(contentsOf: url) else { return nil }
                player.numberOfLoops = 0
                player.prepareToPlay()
                return player
            }
            pools[profile] = players
            indices[profile] = 0
        }
        if AppModel.SoundProfile.allCases.allSatisfy({ !isReady(profile: $0) }) {
            lastError = "No sound profiles could be loaded."
        }
    }

    func isReady(profile: AppModel.SoundProfile) -> Bool {
        pools[profile]?.isEmpty == false
    }

    @discardableResult
    func play(profile: AppModel.SoundProfile, volume: Float, intensity: Float) -> Bool {
        guard let pool = pools[profile], !pool.isEmpty else {
            lastError = "The selected sound is unavailable."
            return false
        }

        let index = indices[profile, default: 0] % pool.count
        indices[profile] = (index + 1) % pool.count
        let player = pool[index]
        player.stop()
        player.currentTime = 0
        player.volume = min(max(volume * (0.82 + intensity * 0.18), 0), 1)

        let identifier = ObjectIdentifier(player)
        let token = playbackTokens[identifier, default: 0] &+ 1
        playbackTokens[identifier] = token
        let started = player.play()
        lastError = started ? nil : "macOS rejected audio playback."

        if started {
            let playbackDuration = maximumPlaybackDuration(for: profile)
            DispatchQueue.main.asyncAfter(deadline: .now() + playbackDuration) { [weak self, weak player] in
                guard let self, let player,
                      self.playbackTokens[identifier] == token else { return }
                player.stop()
                player.currentTime = 0
            }
        }
        return started
    }

    private func maximumPlaybackDuration(for profile: AppModel.SoundProfile) -> TimeInterval {
        profile == .customClick ? 0.5 : 0.12
    }

    private func soundURL(for profile: AppModel.SoundProfile) -> URL? {
        if profile == .customClick {
            return Bundle.main.url(forResource: "scroll-click-0.5s", withExtension: "wav")
        }
        return URL(fileURLWithPath: "/System/Library/Sounds/\(fileName(for: profile)).aiff")
    }

    private func fileName(for profile: AppModel.SoundProfile) -> String {
        switch profile {
        case .customClick: "Tink"
        case .softTick: "Tink"
        case .mechanical: "Pop"
        case .glass: "Glass"
        case .wooden: "Bottle"
        case .bubble: "Purr"
        case .digital: "Ping"
        }
    }
}
