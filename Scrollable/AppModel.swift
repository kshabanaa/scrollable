import AppKit
import Combine
import CoreGraphics
import ServiceManagement
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    enum SoundProfile: String, CaseIterable, Identifiable {
        case customClick
        case softTick
        case mechanical
        case glass
        case wooden
        case bubble
        case digital

        var id: String { rawValue }

        var title: String {
            switch self {
            case .customClick: "Custom Click"
            case .softTick: "Soft Tick"
            case .mechanical: "Mechanical"
            case .glass: "Glass"
            case .wooden: "Wooden"
            case .bubble: "Bubble"
            case .digital: "Digital"
            }
        }
    }

    @Published var isEnabled: Bool {
        didSet {
            defaults.set(isEnabled, forKey: Keys.enabled)
            reconcileRuntime()
        }
    }
    @Published var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.haptics) }
    }
    @Published var volume: Double {
        didSet { defaults.set(volume, forKey: Keys.volume) }
    }
    @Published var density: Double {
        didSet {
            defaults.set(density, forKey: Keys.density)
            monitor.density = density
        }
    }
    @Published var selectedSound: SoundProfile {
        didSet { defaults.set(selectedSound.rawValue, forKey: Keys.sound) }
    }
    @Published var smartFilteringEnabled: Bool {
        didSet {
            defaults.set(smartFilteringEnabled, forKey: Keys.smartFiltering)
            monitor.requiresTargetValidation = smartFilteringEnabled
            reconcileRuntime()
        }
    }
    @Published private(set) var permissionGranted = false
    @Published private(set) var inputMonitoringGranted = false
    @Published private(set) var accessibilityGranted = false
    @Published private(set) var launchAtLogin = false
    @Published private(set) var launchAtLoginRequiresApproval = false
    @Published private(set) var statusMessage = "Ready"
    @Published private(set) var listenerRunning = false
    @Published private(set) var feedbackCount = 0
    @Published private(set) var filteredCount = 0
    @Published private(set) var lastFeedback = "None yet"

    var audioReady: Bool { soundEngine.isReady(profile: selectedSound) }

    private enum Keys {
        static let enabled = "enabled"
        static let haptics = "haptics"
        static let volume = "volume"
        static let density = "density"
        static let sound = "sound"
        static let smartFiltering = "smartFiltering"
        static let lastAudioAccepted = "diagnostic.lastAudioAccepted"
        static let lastAudioDate = "diagnostic.lastAudioDate"
        static let lastHapticDate = "diagnostic.lastHapticDate"
    }

    private let defaults = UserDefaults.standard
    private let monitor = ScrollMonitor()
    private let soundEngine = TickSoundEngine()
    private var mainWindow: NSWindow?

    init() {
        defaults.register(defaults: [
            Keys.enabled: true,
            Keys.haptics: true,
            Keys.volume: 0.32,
            Keys.density: 0.60,
            Keys.sound: SoundProfile.customClick.rawValue,
            Keys.smartFiltering: true
        ])

        isEnabled = defaults.bool(forKey: Keys.enabled)
        hapticsEnabled = defaults.bool(forKey: Keys.haptics)
        volume = defaults.double(forKey: Keys.volume)
        density = defaults.double(forKey: Keys.density)
        selectedSound = SoundProfile(rawValue: defaults.string(forKey: Keys.sound) ?? "") ?? .softTick
        smartFilteringEnabled = defaults.bool(forKey: Keys.smartFiltering)
        refreshLaunchAtLoginStatus()
        monitor.density = density
        monitor.requiresTargetValidation = smartFilteringEnabled

        monitor.onTick = { [weak self] intensity in
            Task { @MainActor [weak self] in
                self?.handleTick(intensity: intensity)
            }
        }
        monitor.onFiltered = { [weak self] in
            Task { @MainActor [weak self] in
                self?.filteredCount += 1
            }
        }
        monitor.onRunningChanged = { [weak self] running in
            Task { @MainActor [weak self] in
                self?.listenerRunning = running
            }
        }
    }

    func showMainWindow() {
        if mainWindow == nil {
            let rootView = SettingsView()
                .environmentObject(self)
                .frame(minWidth: 500, minHeight: 440)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 500, height: 440),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered,
                defer: false
            )
            window.title = "Scrollable"
            window.contentView = NSHostingView(rootView: rootView)
            window.center()
            window.hidesOnDeactivate = false
            window.collectionBehavior = [.moveToActiveSpace, .participatesInCycle]
            window.isReleasedWhenClosed = false
            mainWindow = window
        }
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            NSApplication.shared.unhide(nil)
            self?.mainWindow?.orderFrontRegardless()
            self?.mainWindow?.makeKey()
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
    }

    func requestPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        _ = CGPreflightListenEventAccess() || CGRequestListenEventAccess()
        reconcileRuntime()
    }

    func refreshPermission() {
        reconcileRuntime()
    }

    func previewSound() {
        playTestFeedback(updateStatus: true)
    }

    private func playTestFeedback(updateStatus: Bool) {
        let played = soundEngine.play(
            profile: selectedSound,
            volume: Float(volume),
            intensity: 0.8
        )
        if !played {
            defaults.set(false, forKey: Keys.lastAudioAccepted)
            statusMessage = "Audio error: \(soundEngine.lastError ?? "unknown error")"
        } else {
            defaults.set(true, forKey: Keys.lastAudioAccepted)
            defaults.set(Date.now, forKey: Keys.lastAudioDate)
            feedbackCount += 1
            lastFeedback = "Audio accepted at \(Date.now.formatted(date: .omitted, time: .standard))"
            if updateStatus { statusMessage = "Test sound played" }
        }
        performHapticIfNeeded()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refreshLaunchAtLoginStatus()
            if launchAtLoginRequiresApproval {
                statusMessage = "Approve Scrollable in System Settings → Login Items"
            }
        } catch {
            refreshLaunchAtLoginStatus()
            statusMessage = "Could not update login setting: \(error.localizedDescription)"
        }
    }

    func reconcileRuntime() {
        inputMonitoringGranted = CGPreflightListenEventAccess()
        accessibilityGranted = AXIsProcessTrusted()
        permissionGranted = inputMonitoringGranted && (!smartFilteringEnabled || accessibilityGranted)
        refreshLaunchAtLoginStatus()
        monitor.density = density
        monitor.requiresTargetValidation = smartFilteringEnabled

        guard isEnabled else {
            monitor.stop()
            listenerRunning = false
            statusMessage = "Feedback is paused"
            return
        }

        if permissionGranted {
            _ = monitor.start()
            listenerRunning = monitor.isRunning
            statusMessage = listenerRunning ? activeStatusMessage : "Could not start scroll listener"
        } else {
            monitor.stop()
            listenerRunning = false
            statusMessage = smartFilteringEnabled
                ? "Input Monitoring and Accessibility are required"
                : "Input Monitoring permission is required"
        }
    }

    private func handleTick(intensity: Double) {
        guard isEnabled else { return }
        monitor.density = density
        let played = soundEngine.play(
            profile: selectedSound,
            volume: Float(volume),
            intensity: Float(intensity)
        )
        if played {
            feedbackCount += 1
            lastFeedback = "Scroll feedback at \(Date.now.formatted(date: .omitted, time: .standard))"
        } else {
            statusMessage = "Audio error: \(soundEngine.lastError ?? "unknown error")"
        }
        performHapticIfNeeded()
    }

    private func performHapticIfNeeded() {
        guard hapticsEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
        defaults.set(Date.now, forKey: Keys.lastHapticDate)
    }

    private var activeStatusMessage: String {
        return "Scroll feedback is active"
    }

    private func refreshLaunchAtLoginStatus() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled || status == .requiresApproval
        launchAtLoginRequiresApproval = status == .requiresApproval
    }
}
