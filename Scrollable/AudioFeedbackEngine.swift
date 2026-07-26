import AVFoundation
import CoreAudio
import Foundation

/// Prepared, bounded AVAudioPlayer pools. All files are decoded and prepared
/// before monitoring starts; play never touches disk.
@MainActor
final class AudioFeedbackEngine {
    private let playersPerVariation = 2
    private var pools: [SoundProfile: [[AVAudioPlayer]]] = [:]
    private var variationIndices: [SoundProfile: Int] = [:]
    private var playerIndices: [String: Int] = [:]
    private(set) var lastError: String?
    private var outputDeviceListener: AudioObjectPropertyListenerBlock?

    init() {
        rebuildPools()
        installOutputDeviceListener()
    }

    func isReady(profile: SoundProfile) -> Bool {
        guard let variations = pools[profile] else { return false }
        return variations.count == 3 && variations.allSatisfy { !$0.isEmpty }
    }

    @discardableResult
    func play(
        profile: SoundProfile,
        volume: Float,
        intensity: Float
    ) -> Bool {
        guard let variations = pools[profile], !variations.isEmpty else {
            lastError = "The selected sound is unavailable."
            return false
        }

        let variationIndex = variationIndices[profile, default: 0] %
            variations.count
        variationIndices[profile] = (variationIndex + 1) % variations.count
        let players = variations[variationIndex]
        guard !players.isEmpty else {
            lastError = "The selected sound variation is unavailable."
            rebuildPools()
            return false
        }
        let key = "\(profile.rawValue)-\(variationIndex)"
        let playerIndex = playerIndices[key, default: 0] % players.count
        playerIndices[key] = (playerIndex + 1) % players.count
        let player = players[playerIndex]

        player.stop()
        player.currentTime = 0
        player.volume = min(
            max(volume * (0.82 + intensity * 0.18), 0),
            1
        )
        if player.play() {
            lastError = nil
            return true
        }

        // A route or sample-rate change can invalidate prepared players.
        rebuildPools()
        lastError = "Audio output changed; sounds were reloaded."
        return false
    }

    func rebuildPools() {
        var rebuilt: [SoundProfile: [[AVAudioPlayer]]] = [:]
        for profile in SoundProfile.allCases {
            rebuilt[profile] = (1...3).map { variation in
                guard let url = Bundle.main.url(
                    forResource: "\(profile.rawValue)-\(variation)",
                    withExtension: "wav",
                    subdirectory: "Sounds"
                ) else { return [] }
                return (0..<playersPerVariation).compactMap { _ in
                    guard let player = try? AVAudioPlayer(contentsOf: url)
                    else { return nil }
                    player.numberOfLoops = 0
                    player.prepareToPlay()
                    return player
                }
            }
        }
        pools = rebuilt
        variationIndices.removeAll(keepingCapacity: true)
        playerIndices.removeAll(keepingCapacity: true)
        lastError = SoundProfile.allCases.allSatisfy {
            !isReady(profile: $0)
        } ? "No bundled sound assets could be loaded." : nil
    }

    private func installOutputDeviceListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let listener: AudioObjectPropertyListenerBlock = {
            [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.rebuildPools()
            }
        }
        let status = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            listener
        )
        if status == noErr {
            outputDeviceListener = listener
        }
    }
}
