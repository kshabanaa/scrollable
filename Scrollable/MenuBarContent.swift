import AppKit
import SwiftUI

struct MenuBarContent: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            if !model.permissionGranted {
                permissionCallout
            }

            VStack(alignment: .leading, spacing: 11) {
                sectionLabel("Feedback")

                Picker("Mode", selection: $model.feedbackMode) {
                    ForEach(FeedbackMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                .accessibilityLabel("Feedback mode")

                if model.feedbackMode.usesAudio {
                    HStack(spacing: 8) {
                        Picker("Sound", selection: $model.selectedSound) {
                            ForEach(SoundProfile.allCases) { profile in
                                Label(profile.title, systemImage: profile.symbolName)
                                    .tag(profile)
                            }
                        }
                        Button {
                            model.previewFeedback()
                        } label: {
                            Image(systemName: "play.fill")
                        }
                        .buttonStyle(.bordered)
                        .help("Preview \(model.selectedSound.title)")
                        .accessibilityLabel("Preview feedback")
                        .accessibilityHint("Plays the selected feedback once")
                    }

                    sliderRow(
                        title: "Volume",
                        value: $model.volume,
                        valueText: volumeText,
                        accessibilityLabel: "Feedback volume"
                    )

                    Toggle(
                        "Keep clicks level",
                        isOn: $model.keepsFeedbackVolumeConsistent
                    )
                    .accessibilityHint(
                        "Keeps Scrollable feedback steady while speaker volume " +
                        "changes. Muting the Mac still mutes all sound."
                    )
                }

                sliderRow(
                    title: "Density",
                    value: $model.density,
                    valueText: densityText,
                    accessibilityLabel: "Detent density"
                )

                if model.feedbackMode.usesHaptics {
                    Label(
                        model.hapticsCompatibilityDescription,
                        systemImage: "hand.tap"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            HStack(spacing: 8) {
                pauseMenu
                Spacer()
                Toggle(
                    "Launch at Login",
                    isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.setLaunchAtLogin($0) }
                    )
                )
                .toggleStyle(.checkbox)
                .accessibilityHint(
                    model.launchAtLoginRequiresApproval
                        ? "Approval is required in System Settings"
                        : ""
                )
            }

            Divider()

            HStack {
                Button {
                    model.showMainWindow()
                } label: {
                    Label("Settings…", systemImage: "gearshape")
                }
                .keyboardShortcut(",", modifiers: [.command])
                Spacer()
                Button("Quit Scrollable") {
                    NSApplication.shared.terminate(nil)
                }
                .keyboardShortcut("q", modifiers: [.command])
            }
        }
        .padding(16)
        .frame(width: 344)
        .preferredColorScheme(AppAppearance.commandLineOverride)
        .onAppear { model.reconcileRuntime() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 34, height: 34)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text("Scrollable")
                    .font(.headline)
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                    Text(model.runtimeStatus.title)
                        .font(.caption.weight(.medium))
                }
                Text(model.statusDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            Toggle("Enabled", isOn: $model.isEnabled)
                .labelsHidden()
                .toggleStyle(.switch)
                .accessibilityLabel("Enable Scrollable")
        }
    }

    private var permissionCallout: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Permissions needed", systemImage: "lock.shield")
                .font(.subheadline.weight(.semibold))
            Text(
                "Allow Input Monitoring and Accessibility so feedback runs only " +
                "when the area under the pointer actually scrolls."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Enable") { model.requestPermission() }
                    .buttonStyle(.borderedProminent)
                Button("Open Privacy Settings") {
                    model.openPermissionSettings()
                }
            }
        }
        .padding(.vertical, 4)
        .background(
            Color.orange.opacity(0.08),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
    }

    @ViewBuilder
    private var pauseMenu: some View {
        if model.isPaused {
            Button {
                model.resumeNow()
            } label: {
                Label("Resume Now", systemImage: "play")
            }
        } else {
            Menu {
                Button("15 Minutes") { model.pause(for: 15 * 60) }
                Button("1 Hour") { model.pause(for: 60 * 60) }
                Button("Until Tomorrow") { model.pauseUntilTomorrow() }
            } label: {
                Label("Pause", systemImage: "pause")
            }
            .accessibilityLabel("Temporarily pause feedback")
        }
    }

    private func sectionLabel(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.caption2.weight(.semibold))
            .foregroundStyle(.secondary)
            .tracking(0.6)
    }

    private func sliderRow(
        title: String,
        value: Binding<Double>,
        valueText: String,
        accessibilityLabel: String
    ) -> some View {
        VStack(spacing: 5) {
            HStack {
                Text(title)
                Spacer()
                Text(valueText)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Slider(value: value, in: 0...1)
                .accessibilityLabel(accessibilityLabel)
                .accessibilityValue(valueText)
        }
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
