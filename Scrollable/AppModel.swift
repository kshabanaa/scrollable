import AppKit
import Combine
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    private final class SettingsWindowDelegate: NSObject, NSWindowDelegate {
        func windowWillClose(_ notification: Notification) {
            NSApplication.shared.setActivationPolicy(.accessory)
        }
    }

    enum RuntimeStatus: Equatable {
        case ready
        case disabled
        case paused(Date)
        case permissionNeeded
        case listenerFailed

        var title: String {
            switch self {
            case .ready: "Ready"
            case .disabled: "Disabled"
            case .paused: "Paused"
            case .permissionNeeded: "Permission Needed"
            case .listenerFailed: "Listener Unavailable"
            }
        }
    }

    @Published var isEnabled: Bool { didSet { settingsDidChange() } }
    @Published var feedbackMode: FeedbackMode { didSet { settingsDidChange() } }
    @Published var volume: Double { didSet { settingsDidChange() } }
    @Published var keepsFeedbackVolumeConsistent: Bool {
        didSet {
            soundEngine.setVolumeConsistencyEnabled(
                keepsFeedbackVolumeConsistent
            )
            settingsDidChange()
        }
    }
    @Published var density: Double { didSet { settingsDidChange() } }
    @Published var selectedSound: SoundProfile { didSet { settingsDidChange() } }
    @Published private(set) var pauseUntil: Date?
    @Published private(set) var hasCompletedOnboarding: Bool
    @Published private(set) var excludedBundleIdentifiers: Set<String>
    @Published private(set) var permissionGranted = false
    @Published private(set) var inputMonitoringGranted = false
    @Published private(set) var accessibilityGranted = false
    @Published private(set) var launchAtLogin = false
    @Published private(set) var launchAtLoginRequiresApproval = false
    @Published private(set) var runtimeStatus: RuntimeStatus = .disabled
    @Published private(set) var listenerRunning = false
    @Published private(set) var feedbackCount = 0
    @Published private(set) var filteredCount = 0
    @Published private(set) var lastFeedback = "None yet"
    @Published private(set) var statusDetail = "Scrollable is off"
    @Published private(set) var lastExternalApplicationName: String?
    @Published private(set) var lastExternalBundleIdentifier: String?

    var audioReady: Bool { soundEngine.isReady(profile: selectedSound) }
    var isPaused: Bool { pauseUntil.map { $0 > Date() } ?? false }
    var hapticsCompatibilityDescription: String {
        feedbackMode == .hapticsOnly
            ? "Requires a Force Touch trackpad. Choose Sound Only on unsupported Macs."
            : "Requires a Force Touch trackpad. Sound continues on unsupported Macs."
    }

    private let settingsStore: any SettingsStoring
    private let permissionCoordinator = PermissionCoordinator()
    private let launchService: any LaunchAtLoginServicing
    private let monitor: ScrollMonitor
    private let soundEngine = AudioFeedbackEngine()
    private let hapticEngine = HapticFeedbackEngine()
    private let settingsWindowDelegate = SettingsWindowDelegate()
    private var mainWindow: NSWindow?
    private var resumeTask: Task<Void, Never>?
    private var isLoadingSettings = true

    init(
        settingsStore: (any SettingsStoring)? = nil,
        launchService: any LaunchAtLoginServicing = LaunchAtLoginService()
    ) {
        let resolvedSettingsStore = settingsStore ??
            Self.makeDefaultSettingsStore()
        self.settingsStore = resolvedSettingsStore
        self.launchService = launchService
        let settings = resolvedSettingsStore.load()
        isEnabled = settings.isEnabled
        feedbackMode = settings.feedbackMode
        volume = settings.volume
        keepsFeedbackVolumeConsistent = settings.keepsFeedbackVolumeConsistent
        density = settings.density
        selectedSound = settings.selectedSound
        pauseUntil = settings.pauseUntil
        hasCompletedOnboarding = settings.hasCompletedOnboarding
        excludedBundleIdentifiers = settings.excludedBundleIdentifiers
        let requestedSource = Self.commandLineSourceOverride() ??
            settings.eventSource
        monitor = ScrollMonitor(sourceKind: requestedSource)

        monitor.onFeedback = { [weak self] emission in
            DispatchQueue.main.async { [weak self] in
                self?.handleFeedback(emission)
            }
        }
        monitor.onRunningChanged = { [weak self] running in
            DispatchQueue.main.async { [weak self] in
                self?.handleListenerRunningChanged(running)
            }
        }
        monitor.onFiltered = { [weak self] in
            DispatchQueue.main.async { [weak self] in
                self?.filteredCount += 1
            }
        }
        isLoadingSettings = false
        soundEngine.setVolumeConsistencyEnabled(keepsFeedbackVolumeConsistent)
        refreshLaunchAtLoginStatus()
        scheduleResume()
    }

    func applicationDidFinishLaunching() {
        captureFrontmostApplication()
        reconcileRuntime()
        if !hasCompletedOnboarding || (isEnabled && !permissionGranted) {
            // MenuBarExtra finishes attaching after the delegate launch
            // callback on some macOS releases. Defer one run-loop turn so the
            // first-run or permission-recovery window is consistently created
            // and focused.
            DispatchQueue.main.async { [weak self] in
                self?.showMainWindow()
            }
        }
    }

    func showMainWindow() {
        captureFrontmostApplication()
        if mainWindow == nil {
            let rootView = RootWindowView()
                .environmentObject(self)
                .frame(minWidth: 640, minHeight: 600)
            let window = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 700, height: 720),
                styleMask: [
                    .titled,
                    .closable,
                    .miniaturizable,
                    .fullSizeContentView
                ],
                backing: .buffered,
                defer: false
            )
            let settingsSize = NSSize(width: 700, height: 720)
            window.minSize = settingsSize
            window.maxSize = settingsSize
            window.title = "Scrollable"
            window.isOpaque = false
            window.backgroundColor = .clear
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.hasShadow = true
            window.setAccessibilityElement(true)
            window.setAccessibilityRole(.window)
            window.setAccessibilityTitle("Scrollable Settings")
            let hostingView = NSHostingView(rootView: rootView)
            window.contentView = hostingView
            if let frameView = hostingView.superview {
                frameView.wantsLayer = true
                frameView.layer?.cornerRadius = 22
                frameView.layer?.cornerCurve = .continuous
                frameView.layer?.masksToBounds = true
            }
            window.center()
            window.isReleasedWhenClosed = false
            // Scrollable is a compact menu-bar utility. Its settings window is
            // intentionally sized for quick adjustments, not a full-screen
            // workspace with artificial filler content.
            window.collectionBehavior = [
                .moveToActiveSpace,
                .participatesInCycle,
                .fullScreenNone
            ]
            window.delegate = settingsWindowDelegate
            mainWindow = window
        }
        // Temporarily behave as a regular app while Settings is visible so a
        // first-run window can become key even for an LSUIElement app. Closing
        // the window returns Scrollable to accessory/menu-bar-only mode.
        NSApplication.shared.setActivationPolicy(.regular)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            NSApplication.shared.unhide(nil)
            self?.mainWindow?.orderFrontRegardless()
            self?.mainWindow?.makeKey()
            NSApplication.shared.activate(ignoringOtherApps: true)
        }
    }

    func requestPermission() {
        inputMonitoringGranted = permissionCoordinator.requestInputMonitoring()
        accessibilityGranted = permissionCoordinator.requestAccessibility()
        if !inputMonitoringGranted {
            permissionCoordinator.openInputMonitoringSettings()
            statusDetail = "Allow Scrollable in Input Monitoring, then return here"
        } else if !accessibilityGranted {
            permissionCoordinator.openAccessibilitySettings()
            statusDetail = "Allow Scrollable in Accessibility, then return here"
        }
        reconcileRuntime()
    }

    func openPermissionSettings() {
        if !inputMonitoringGranted {
            permissionCoordinator.openInputMonitoringSettings()
        } else {
            permissionCoordinator.openAccessibilitySettings()
        }
    }

    func completeOnboardingAndEnable() {
        hasCompletedOnboarding = true
        isEnabled = true
        persist()
        requestPermission()
    }

    func completeOnboardingWithoutEnabling() {
        hasCompletedOnboarding = true
        persist()
        reconcileRuntime()
    }

    func previewFeedback() {
        let usesAudio = feedbackMode.usesAudio
        let usesHaptics = feedbackMode.usesHaptics
        var accepted = false
        if usesAudio {
            accepted = soundEngine.play(
                profile: selectedSound,
                volume: Float(volume),
                intensity: 0.72,
                keepsVolumeConsistent: keepsFeedbackVolumeConsistent
            )
        }
        if usesHaptics {
            hapticEngine.perform()
            accepted = true
        }
        statusDetail = accepted
            ? "Preview played"
            : "The selected sound could not be loaded"
    }

    func pause(for interval: TimeInterval) {
        pauseUntil = Date().addingTimeInterval(interval)
        persist()
        scheduleResume()
        reconcileRuntime()
    }

    func pauseUntilTomorrow() {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        pauseUntil = calendar.date(byAdding: .day, value: 1, to: start)
        persist()
        scheduleResume()
        reconcileRuntime()
    }

    func resumeNow() {
        pauseUntil = nil
        resumeTask?.cancel()
        persist()
        reconcileRuntime()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try launchService.setEnabled(enabled)
            refreshLaunchAtLoginStatus()
            statusDetail = launchAtLoginRequiresApproval
                ? "Approve Scrollable in System Settings → Login Items"
                : "Launch at Login updated"
        } catch {
            refreshLaunchAtLoginStatus()
            statusDetail = "Could not update Login Items: \(error.localizedDescription)"
        }
    }

    func addLastExternalApplicationToExclusions() {
        guard let bundleIdentifier = lastExternalBundleIdentifier else { return }
        excludedBundleIdentifiers.insert(bundleIdentifier)
        persist()
    }

    func removeExclusion(_ bundleIdentifier: String) {
        excludedBundleIdentifiers.remove(bundleIdentifier)
        persist()
    }

    func resetSettings() {
        monitor.stop()
        let settings = settingsStore.reset()
        isLoadingSettings = true
        isEnabled = settings.isEnabled
        feedbackMode = settings.feedbackMode
        volume = settings.volume
        keepsFeedbackVolumeConsistent = settings.keepsFeedbackVolumeConsistent
        density = settings.density
        selectedSound = settings.selectedSound
        pauseUntil = settings.pauseUntil
        hasCompletedOnboarding = settings.hasCompletedOnboarding
        excludedBundleIdentifiers = settings.excludedBundleIdentifiers
        isLoadingSettings = false
        monitor.selectSource(settings.eventSource)
        feedbackCount = 0
        filteredCount = 0
        lastFeedback = "None yet"
        scheduleResume()
        reconcileRuntime()
    }

    func reconcileRuntime() {
        inputMonitoringGranted = permissionCoordinator.state == .granted
        accessibilityGranted =
            permissionCoordinator.accessibilityState == .granted
        permissionGranted = inputMonitoringGranted && accessibilityGranted
        refreshLaunchAtLoginStatus()
        monitor.density = density
        monitor.audioEnabled = feedbackMode.usesAudio
        monitor.hapticsEnabled = feedbackMode.usesHaptics

        guard isEnabled else {
            monitor.stop()
            runtimeStatus = .disabled
            statusDetail = "Scrollable is off"
            return
        }
        if let pauseUntil, pauseUntil > Date() {
            monitor.stop()
            runtimeStatus = .paused(pauseUntil)
            statusDetail = "Feedback resumes \(pauseUntil.formatted(date: .abbreviated, time: .shortened))"
            return
        }
        if pauseUntil != nil {
            self.pauseUntil = nil
            persist()
        }
        guard permissionGranted else {
            monitor.stop()
            runtimeStatus = .permissionNeeded
            statusDetail = missingPermissionDescription
            return
        }

        let started = monitor.start()
        listenerRunning = started
        runtimeStatus = started ? .ready : .listenerFailed
        statusDetail = started
            ? monitor.sourceKind == .appKit
                ? "AppKit diagnostic scroll monitor is active"
                : "Scroll feedback is active"
            : "Could not start the listen-only scroll monitor"
    }

    private var missingPermissionDescription: String {
        switch (inputMonitoringGranted, accessibilityGranted) {
        case (false, false):
            "Input Monitoring and Accessibility are required"
        case (false, true):
            "Input Monitoring is required for system-wide scrolling"
        case (true, false):
            "Accessibility is required to detect scrollable areas and boundaries"
        case (true, true):
            "Permissions are ready"
        }
    }

    func handleSystemWake() {
        soundEngine.rebuildPools()
        reconcileRuntime()
    }

    private func settingsDidChange() {
        guard !isLoadingSettings else { return }
        persist()
        reconcileRuntime()
    }

    private func persist() {
        guard !isLoadingSettings else { return }
        settingsStore.save(SettingsSnapshot(
            isEnabled: isEnabled,
            feedbackMode: feedbackMode,
            volume: volume,
            keepsFeedbackVolumeConsistent: keepsFeedbackVolumeConsistent,
            density: density,
            selectedSound: selectedSound,
            pauseUntil: pauseUntil,
            hasCompletedOnboarding: hasCompletedOnboarding,
            eventSource: monitor.sourceKind,
            excludedBundleIdentifiers: excludedBundleIdentifiers
        ))
    }

    private func handleFeedback(_ emission: FeedbackEmission) {
        guard isEnabled, !isPaused else { return }
        if let bundleIdentifier = NSWorkspace.shared.frontmostApplication?
            .bundleIdentifier,
           excludedBundleIdentifiers.contains(bundleIdentifier) {
            return
        }

        var accepted = false
        if emission.playsAudio {
            accepted = soundEngine.play(
                profile: selectedSound,
                volume: Float(volume),
                intensity: Float(emission.intensity),
                keepsVolumeConsistent: keepsFeedbackVolumeConsistent
            ) || accepted
        }
        if emission.performsHaptic {
            hapticEngine.perform()
            accepted = true
        }
        if accepted {
            feedbackCount += 1
            lastFeedback = "Feedback delivered"
        }
    }

    private func handleListenerRunningChanged(_ running: Bool) {
        listenerRunning = running
        guard isEnabled, !isPaused, permissionGranted else { return }
        runtimeStatus = running ? .ready : .listenerFailed
        statusDetail = running
            ? monitor.sourceKind == .appKit
                ? "AppKit diagnostic scroll monitor is active"
                : "Scroll feedback is active"
            : "Could not start the listen-only scroll monitor"
    }

    private func refreshLaunchAtLoginStatus() {
        let status = launchService.status
        launchAtLogin = status.isEnabled
        launchAtLoginRequiresApproval = status.requiresApproval
    }

    private func scheduleResume() {
        resumeTask?.cancel()
        guard let pauseUntil, pauseUntil > Date() else { return }
        let delay = pauseUntil.timeIntervalSinceNow
        resumeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            self?.resumeNow()
        }
    }

    private func captureFrontmostApplication() {
        guard let application = NSWorkspace.shared.frontmostApplication,
              application.bundleIdentifier != Bundle.main.bundleIdentifier else {
            return
        }
        lastExternalApplicationName = application.localizedName
        lastExternalBundleIdentifier = application.bundleIdentifier
    }

    private static func commandLineSourceOverride() -> ScrollEventSourceKind? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let flagIndex = arguments.firstIndex(of: "--event-source"),
              arguments.indices.contains(flagIndex + 1) else { return nil }
        switch arguments[flagIndex + 1].lowercased() {
        case "appkit": return .appKit
        case "coregraphics": return .coreGraphics
        default: return nil
        }
    }

    private static func makeDefaultSettingsStore() -> any SettingsStoring {
        if ProcessInfo.processInfo.arguments.contains("--transient-settings") {
            return InMemorySettingsStore()
        }
        return SettingsStore()
    }
}
