import SwiftUI

struct MenuBarContent: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Scrollable")
                        .font(.headline)
                    Text(model.runtimeStatus.title)
                        .font(.subheadline.weight(.medium))
                    Text(model.statusDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Toggle("Enabled", isOn: $model.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .accessibilityLabel("Enable Scrollable")
            }

            Divider()

            Picker("Feedback", selection: $model.feedbackMode) {
                ForEach(FeedbackMode.allCases) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .accessibilityLabel("Feedback mode")

            Picker("Sound", selection: $model.selectedSound) {
                ForEach(SoundProfile.allCases) { profile in
                    Text(profile.title).tag(profile)
                }
            }
            .disabled(!model.feedbackMode.usesAudio)
            .accessibilityLabel("Sound preset")

            LabeledContent("Volume") {
                Slider(value: $model.volume, in: 0...1)
                    .frame(width: 150)
                    .accessibilityLabel("Feedback volume")
            }
            .disabled(!model.feedbackMode.usesAudio)

            LabeledContent("Density") {
                Slider(value: $model.density, in: 0...1)
                    .frame(width: 150)
                    .accessibilityLabel("Detent density")
            }

            if model.feedbackMode.usesHaptics {
                Label(
                    model.hapticsCompatibilityDescription,
                    systemImage: "hand.tap"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button("Preview") { model.previewFeedback() }
                    .keyboardShortcut("p", modifiers: [.command])
                    .accessibilityHint("Plays the selected feedback once")
                Spacer()
                pauseMenu
            }

            if !model.permissionGranted {
                HStack {
                    Button("Enable Input Monitoring") {
                        model.requestPermission()
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Open Settings") {
                        model.openPermissionSettings()
                    }
                }
            }

            Divider()

            Toggle(
                "Launch at Login",
                isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }
                )
            )
            .accessibilityHint(
                model.launchAtLoginRequiresApproval
                    ? "Approval is required in System Settings"
                    : ""
            )

            HStack {
                Button("Settings…") { model.showMainWindow() }
                    .keyboardShortcut(",", modifiers: [.command])
                Spacer()
                Button("Quit Scrollable") {
                    NSApplication.shared.terminate(nil)
                }
                    .keyboardShortcut("q", modifiers: [.command])
            }
        }
        .padding(16)
        .frame(width: 340)
        .onAppear { model.reconcileRuntime() }
    }

    @ViewBuilder
    private var pauseMenu: some View {
        if model.isPaused {
            Button("Resume Now") { model.resumeNow() }
        } else {
            Menu("Pause") {
                Button("15 Minutes") { model.pause(for: 15 * 60) }
                Button("1 Hour") { model.pause(for: 60 * 60) }
                Button("Until Tomorrow") { model.pauseUntilTomorrow() }
            }
            .accessibilityLabel("Temporarily pause feedback")
        }
    }
}
