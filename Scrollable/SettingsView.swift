import AppKit
import SwiftUI

struct WindowMaterialView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {
        view.material = .underWindowBackground
        view.blendingMode = .behindWindow
        view.state = .active
    }
}

enum AppAppearance {
    static var commandLineOverride: ColorScheme? {
        let arguments = ProcessInfo.processInfo.arguments
        guard let index = arguments.firstIndex(of: "--appearance"),
              arguments.indices.contains(index + 1) else { return nil }
        switch arguments[index + 1].lowercased() {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }
}

struct RootWindowView: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.accessibilityReduceTransparency)
    private var reduceTransparency

    var body: some View {
        ZStack {
            if reduceTransparency {
                Color(nsColor: .windowBackgroundColor)
                    .ignoresSafeArea()
            } else {
                WindowMaterialView()
                    .ignoresSafeArea()
            }

            Group {
                if model.hasCompletedOnboarding {
                    SettingsView()
                } else {
                    OnboardingView()
                }
            }
        }
        .preferredColorScheme(AppAppearance.commandLineOverride)
    }
}

struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 16)

            VStack(spacing: 12) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 76, height: 76)
                    .shadow(color: .black.opacity(0.12), radius: 8, y: 4)
                    .accessibilityHidden(true)

                Text("Feel every scroll.")
                    .font(.system(size: 32, weight: .bold, design: .rounded))

                Text(
                    "A subtle layer of sound and optional Force Touch " +
                    "feedback for your Mac."
                )
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("A quick one-time setup")
                        .font(.headline)
                    Text(
                        "Scrollable uses two macOS permissions to know when " +
                        "feedback belongs and when to stay quiet."
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }

                HStack(alignment: .top, spacing: 14) {
                    permissionFeature(
                        symbol: "hand.point.up.left.fill",
                        tint: .blue,
                        title: "Input Monitoring",
                        detail: "Notices vertical scroll motion. It never reads your keystrokes."
                    )
                    permissionFeature(
                        symbol: "rectangle.and.hand.point.up.left",
                        tint: .indigo,
                        title: "Accessibility",
                        detail: "Checks whether the area under your pointer can actually scroll."
                    )
                }
            }
            .padding(20)
            .background(
                Color.primary.opacity(0.045),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.primary.opacity(0.07))
            }
            .padding(.top, 28)

            Label {
                Text(
                    "Private by design — no text, keys, URLs, screen content, " +
                    "history, accounts, analytics, or network requests."
                )
            } icon: {
                Image(systemName: "checkmark.shield.fill")
                    .foregroundStyle(.green)
            }
            .font(.callout)
            .foregroundStyle(.secondary)
            .padding(.top, 18)

            Spacer(minLength: 18)

            HStack {
                Button("Set Up Later") {
                    model.completeOnboardingWithoutEnabling()
                }
                Spacer()
                Button("Continue") {
                    model.completeOnboardingAndEnable()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(36)
        .frame(maxWidth: 620)
    }

    private func permissionFeature(
        symbol: String,
        tint: Color,
        title: String,
        detail: String
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 34, height: 34)
                .background(tint.opacity(0.12), in: RoundedRectangle(
                    cornerRadius: 10,
                    style: .continuous
                ))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirmsReset = false
    @State private var showsDiagnostics = false

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                settingsContent(isWide: proxy.size.width >= 980)
                    .padding(
                        .horizontal,
                        proxy.size.width >= 980 ? 44 : 32
                    )
                    .padding(.vertical, 28)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.08))
        .onAppear { model.reconcileRuntime() }
        .confirmationDialog(
            "Reset Scrollable settings?",
            isPresented: $confirmsReset
        ) {
            Button("Reset All Settings", role: .destructive) {
                model.resetSettings()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                "This clears local preferences and returns to first-run setup. " +
                "macOS permission choices are not changed."
            )
        }
    }

    @ViewBuilder
    private func settingsContent(isWide: Bool) -> some View {
        if isWide {
            VStack(alignment: .leading, spacing: 28) {
                statusHeader

                if !model.permissionGranted {
                    permissionCard
                }

                Divider()

                HStack(alignment: .top, spacing: 44) {
                    feedbackCard
                        .frame(maxWidth: .infinity, alignment: .leading)

                    VStack(alignment: .leading, spacing: 26) {
                        systemCard
                        exclusionsCard
                        privacyAndDiagnosticsCard
                    }
                    .frame(width: 360, alignment: .leading)
                }
            }
            .frame(maxWidth: 1_180, alignment: .leading)
        } else {
            VStack(alignment: .leading, spacing: 26) {
                statusHeader

                if !model.permissionGranted {
                    permissionCard
                }

                feedbackCard
                systemCard
                exclusionsCard
                privacyAndDiagnosticsCard
            }
            .frame(maxWidth: 700)
        }
    }

    private var statusHeader: some View {
        HStack(spacing: 13) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 44, height: 44)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Scrollable")
                    .font(.title2.weight(.semibold))
                HStack(spacing: 6) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 7, height: 7)
                        .accessibilityHidden(true)
                    Text(model.runtimeStatus.title)
                        .font(.callout.weight(.medium))
                }
                Text(model.statusDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            Toggle("Enable Scrollable", isOn: $model.isEnabled)
                .toggleStyle(.switch)
        }
        .padding(.horizontal, 2)
    }

    private var permissionCard: some View {
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: "lock.fill")
                .foregroundStyle(.orange)
                .frame(width: 18)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 8) {
                Text("Permission required")
                    .font(.headline)
                Text(
                    "Allow Input Monitoring and Accessibility so feedback can " +
                    "stay quiet on static areas and scroll boundaries."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Request Permission") {
                        model.requestPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Open Privacy Settings") {
                        model.openPermissionSettings()
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 3)
    }

    private var feedbackCard: some View {
        settingsSection(title: "Feedback") {
            VStack(alignment: .leading, spacing: 18) {
                Picker("Feedback mode", selection: $model.feedbackMode) {
                    ForEach(FeedbackMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                if model.feedbackMode.usesAudio {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Sound preset")
                            .font(.subheadline.weight(.medium))
                        LazyVGrid(
                            columns: [
                                GridItem(.flexible(), spacing: 10),
                                GridItem(.flexible(), spacing: 10)
                            ],
                            spacing: 10
                        ) {
                            ForEach(SoundProfile.allCases) { profile in
                                soundButton(profile)
                            }
                        }
                    }

                    sliderControl(
                        title: "Volume",
                        detail: volumeText,
                        value: $model.volume,
                        accessibilityLabel: "Feedback volume"
                    )

                    Toggle(
                        "Keep feedback volume consistent",
                        isOn: $model.keepsFeedbackVolumeConsistent
                    )
                    .accessibilityHint(
                        "Adjusts only Scrollable sounds when the Mac speaker " +
                        "volume changes. Mute always stays muted."
                    )

                    Text(
                        "Keeps clicks steady across normal speaker-volume " +
                        "changes. Mute and very low levels still take priority."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }

                sliderControl(
                    title: "Detent density",
                    detail: densityText,
                    value: $model.density,
                    accessibilityLabel: "Detent density",
                    footer: "Sparse",
                    trailingFooter: "Dense"
                )

                HStack {
                    Label(
                        model.hapticsCompatibilityDescription,
                        systemImage: "hand.tap"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        model.previewFeedback()
                    } label: {
                        Label("Preview Feedback", systemImage: "play.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut("p", modifiers: [.command])
                    .accessibilityHint("Plays the selected feedback once")
                }
            }
        }
    }

    private var systemCard: some View {
        settingsSection(title: "System") {
            VStack(spacing: 13) {
                settingRow(
                    title: "Input Monitoring",
                    value: model.inputMonitoringGranted ? "Allowed" : "Required",
                    symbol: model.inputMonitoringGranted
                        ? "checkmark.circle.fill"
                        : "exclamationmark.circle.fill",
                    tint: model.inputMonitoringGranted ? .green : .orange
                )
                Divider()
                settingRow(
                    title: "Accessibility",
                    value: model.accessibilityGranted ? "Allowed" : "Required",
                    symbol: model.accessibilityGranted
                        ? "checkmark.circle.fill"
                        : "exclamationmark.circle.fill",
                    tint: model.accessibilityGranted ? .green : .orange
                )
                Divider()
                Toggle(
                    "Launch Scrollable at login",
                    isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.setLaunchAtLogin($0) }
                    )
                )
                if model.launchAtLoginRequiresApproval {
                    Text(
                        "Approve Scrollable in System Settings → General → Login Items."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var exclusionsCard: some View {
        settingsSection(title: "Excluded Applications") {
            VStack(alignment: .leading, spacing: 12) {
                Text(
                    "Feedback stays quiet while an excluded app is frontmost. " +
                    "Only its bundle identifier is stored locally."
                )
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

                if let name = model.lastExternalApplicationName,
                   let identifier = model.lastExternalBundleIdentifier,
                   !model.excludedBundleIdentifiers.contains(identifier) {
                    Button {
                        model.addLastExternalApplicationToExclusions()
                    } label: {
                        Label("Exclude \(name)", systemImage: "plus")
                    }
                    .help(identifier)
                }

                ForEach(
                    model.excludedBundleIdentifiers.sorted(),
                    id: \.self
                ) { identifier in
                    HStack {
                        Image(systemName: "app.dashed")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                        Text(identifier)
                            .font(.callout.monospaced())
                            .textSelection(.enabled)
                        Spacer()
                        Button {
                            model.removeExclusion(identifier)
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(
                            "Remove \(identifier) from exclusions"
                        )
                    }
                }
                if model.excludedBundleIdentifiers.isEmpty {
                    Label(
                        "No applications excluded",
                        systemImage: "checkmark.circle"
                    )
                    .font(.callout)
                    .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var privacyAndDiagnosticsCard: some View {
        settingsSection(title: "Privacy") {
            VStack(alignment: .leading, spacing: 14) {
                Label {
                    Text(
                        "Scroll metadata is processed only in memory. Scrollable " +
                        "stores no activity and contains no networking or analytics."
                    )
                } icon: {
                    Image(systemName: "checkmark.shield.fill")
                        .foregroundStyle(.green)
                }
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)

                Divider()

                DisclosureGroup(
                    "Diagnostics",
                    isExpanded: $showsDiagnostics
                ) {
                    VStack(spacing: 10) {
                        settingRow(
                            title: "Audio assets",
                            value: model.audioReady ? "Ready" : "Unavailable"
                        )
                        settingRow(
                            title: "Scroll listener",
                            value: model.listenerRunning ? "Running" : "Stopped"
                        )
                        settingRow(
                            title: "Feedback count",
                            value: "\(model.feedbackCount)"
                        )
                        settingRow(
                            title: "Static events ignored",
                            value: "\(model.filteredCount)"
                        )
                        settingRow(
                            title: "Last result",
                            value: model.lastFeedback
                        )
                    }
                    .padding(.top, 10)
                }

                Divider()

                HStack {
                    Text(
                        "Reset returns to first-run setup without changing " +
                        "macOS permissions."
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    Spacer()
                    Button("Reset All Settings…", role: .destructive) {
                        confirmsReset = true
                    }
                }
            }
        }
    }

    private func soundButton(_ profile: SoundProfile) -> some View {
        let isSelected = model.selectedSound == profile
        return Button {
            model.selectedSound = profile
        } label: {
            HStack(spacing: 11) {
                Image(systemName: profile.symbolName)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(isSelected ? Color.accentColor : .secondary)
                    .frame(width: 34, height: 34)
                    .background(
                        isSelected
                            ? Color.accentColor.opacity(0.13)
                            : Color.primary.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 9)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.title)
                        .font(.subheadline.weight(.semibold))
                    Text(profile.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected
                    ? Color.accentColor.opacity(0.10)
                    : Color.clear,
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(profile.title), \(profile.subtitle)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityHint("Selects this sound preset")
    }

    private func sliderControl(
        title: String,
        detail: String,
        value: Binding<Double>,
        accessibilityLabel: String,
        footer: String? = nil,
        trailingFooter: String? = nil
    ) -> some View {
        VStack(spacing: 6) {
            HStack {
                Text(title)
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text(detail)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: 0...1)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityValue(detail)
            if let footer, let trailingFooter {
                HStack {
                    Text(footer)
                    Spacer()
                    Text(trailingFooter)
                }
                .font(.caption2)
                .foregroundStyle(.tertiary)
            }
        }
    }

    private func settingsSection<Content: View>(
        title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)
            content()
            Divider()
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func settingRow(
        title: String,
        value: String,
        symbol: String? = nil,
        tint: Color = .secondary
    ) -> some View {
        HStack {
            Text(title)
            Spacer()
            if let symbol {
                Image(systemName: symbol)
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
            }
            Text(value)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .font(.callout)
    }

    private var volumeText: String {
        "\(Int((model.volume * 100).rounded()))%"
    }

    private var densityText: String {
        switch model.density {
        case ..<0.34: "Sparse"
        case ..<0.67: "Balanced"
        default: "Dense"
        }
    }

    private var statusColor: Color {
        switch model.runtimeStatus {
        case .ready: .green
        case .paused: .orange
        case .permissionNeeded, .listenerFailed: .orange
        case .disabled: .secondary
        }
    }

}
