import AVFoundation
import CoreAudio
import Foundation

enum FeedbackVolumeCompensator {
    static let maximumGain: Float = 3.5

    static func adjustedPlayerVolume(
        baseVolume: Float,
        systemOutputVolume: Float?,
        referenceSystemVolume: Float?
    ) -> Float {
        let boundedBase = min(max(baseVolume, 0), 1)
        guard let systemOutputVolume,
              let referenceSystemVolume,
              systemOutputVolume > 0.01,
              referenceSystemVolume > 0.01 else {
            return boundedBase
        }

        let gain = min(
            max(referenceSystemVolume / systemOutputVolume, 1 / maximumGain),
            maximumGain
        )
        return min(max(boundedBase * gain, 0), 1)
    }
}

/// Prepared, bounded AVAudioPlayer pools. All files are decoded and prepared
/// before monitoring starts; play never touches disk.
@MainActor
final class AudioFeedbackEngine {
    private let playersPerVariation = 2
    private var pools: [SoundProfile: [[AVAudioPlayer]]] = [:]
    private var variationIndices: [SoundProfile: Int] = [:]
    private var playerIndices: [String: Int] = [:]
    private(set) var lastError: String?
    private var defaultOutputDeviceListener: AudioObjectPropertyListenerBlock?
    private var outputVolumeListener: AudioObjectPropertyListenerBlock?
    private var observedOutputDevice = kAudioObjectUnknown
    private var observedOutputVolumeAddress: AudioObjectPropertyAddress?
    private var systemOutputVolume: Float?
    private var compensationReferenceOutputVolume: Float?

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
        intensity: Float,
        keepsVolumeConsistent: Bool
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
        let baseVolume = min(max(volume * (0.82 + intensity * 0.18), 0), 1)
        if keepsVolumeConsistent,
           compensationReferenceOutputVolume == nil {
            refreshSystemOutputVolume()
            compensationReferenceOutputVolume = systemOutputVolume
        }
        player.volume = FeedbackVolumeCompensator.adjustedPlayerVolume(
            baseVolume: baseVolume,
            systemOutputVolume: systemOutputVolume,
            referenceSystemVolume: keepsVolumeConsistent
                ? compensationReferenceOutputVolume
                : nil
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

    func setVolumeConsistencyEnabled(_ enabled: Bool) {
        guard enabled else {
            compensationReferenceOutputVolume = nil
            return
        }
        refreshSystemOutputVolume()
        compensationReferenceOutputVolume = systemOutputVolume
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
                self?.refreshOutputVolumeObservation()
            }
        }
        let status = AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            listener
        )
        if status == noErr {
            defaultOutputDeviceListener = listener
        }
        refreshOutputVolumeObservation()
    }

    private func refreshOutputVolumeObservation() {
        let outputDevice = defaultOutputDevice()
        guard outputDevice != observedOutputDevice else {
            refreshSystemOutputVolume()
            return
        }

        removeOutputVolumeListener()
        observedOutputDevice = outputDevice
        guard outputDevice != kAudioObjectUnknown,
              let address = volumeAddress(for: outputDevice) else {
            systemOutputVolume = nil
            compensationReferenceOutputVolume = nil
            return
        }

        var observedAddress = address
        let listener: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor [weak self] in
                self?.refreshSystemOutputVolume()
            }
        }
        let status = AudioObjectAddPropertyListenerBlock(
            outputDevice,
            &observedAddress,
            DispatchQueue.main,
            listener
        )
        observedOutputVolumeAddress = address
        if status == noErr {
            outputVolumeListener = listener
        }
        refreshSystemOutputVolume()
        if compensationReferenceOutputVolume != nil {
            compensationReferenceOutputVolume = systemOutputVolume
        }
    }

    private func removeOutputVolumeListener() {
        defer {
            outputVolumeListener = nil
            observedOutputVolumeAddress = nil
        }
        guard observedOutputDevice != kAudioObjectUnknown,
              var address = observedOutputVolumeAddress,
              let outputVolumeListener else { return }
        AudioObjectRemovePropertyListenerBlock(
            observedOutputDevice,
            &address,
            DispatchQueue.main,
            outputVolumeListener
        )
    }

    private func refreshSystemOutputVolume() {
        guard observedOutputDevice != kAudioObjectUnknown,
              let address = observedOutputVolumeAddress else {
            systemOutputVolume = nil
            return
        }
        var mutableAddress = address
        var outputVolume: Float32 = 0
        var dataSize = UInt32(MemoryLayout<Float32>.size)
        let status = AudioObjectGetPropertyData(
            observedOutputDevice,
            &mutableAddress,
            0,
            nil,
            &dataSize,
            &outputVolume
        )
        systemOutputVolume = status == noErr
            ? min(max(Float(outputVolume), 0), 1)
            : nil
    }

    private func defaultOutputDevice() -> AudioDeviceID {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var outputDevice = kAudioObjectUnknown
        var dataSize = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &outputDevice
        )
        return status == noErr ? outputDevice : kAudioObjectUnknown
    }

    private func volumeAddress(
        for outputDevice: AudioDeviceID
    ) -> AudioObjectPropertyAddress? {
        var virtualMasterAddress = AudioObjectPropertyAddress(
            mSelector: kAudioHardwareServiceDeviceProperty_VirtualMainVolume,
            mScope: kAudioDevicePropertyScopeOutput,
            mElement: kAudioObjectPropertyElementMain
        )
        guard AudioObjectHasProperty(outputDevice, &virtualMasterAddress) else {
            return nil
        }
        return virtualMasterAddress
    }
}
