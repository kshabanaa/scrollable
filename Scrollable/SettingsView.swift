import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("Feedback") {
                Picker("Sound profile", selection: $model.selectedSound) {
                    ForEach(AppModel.SoundProfile.allCases) { profile in
                        Text(profile.title).tag(profile)
                    }
                }

                LabeledContent("Volume") {
                    Slider(value: $model.volume, in: 0...1)
                        .frame(width: 220)
                }

                LabeledContent("Feedback density") {
                    VStack(alignment: .trailing, spacing: 2) {
                        Slider(value: $model.density, in: 0...1)
                            .frame(width: 220)
                        HStack {
                            Text("Sparse")
                            Spacer()
                            Text("Dense")
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(width: 220)
                    }
                }

                Toggle("Use trackpad haptics", isOn: $model.hapticsEnabled)
                Toggle("Only respond to scrollable areas", isOn: $model.smartFilteringEnabled)
                Text("Checks the element beneath the pointer and suppresses feedback over static areas or at scroll boundaries.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Test sound and haptic") { model.previewSound() }
                    .buttonStyle(.borderedProminent)
                    .help("Play the selected sound and haptic once")
            }

            Section("App") {
                Toggle(
                    "Launch Scrollable at login",
                    isOn: Binding(
                        get: { model.launchAtLogin },
                        set: { model.setLaunchAtLogin($0) }
                    )
                )
                if model.launchAtLoginRequiresApproval {
                    Text("Approval is required in System Settings → General → Login Items.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }

                HStack {
                    VStack(alignment: .leading) {
                        Text("System access")
                        Text(permissionSummary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !model.inputMonitoringGranted ||
                        (model.smartFilteringEnabled && !model.accessibilityGranted) {
                        Button("Grant Access") { model.requestPermission() }
                    }
                }
            }

            Section("Live diagnostics") {
                LabeledContent("Audio") {
                    Text(model.audioReady ? "Ready" : "Unavailable")
                        .foregroundStyle(model.audioReady ? Color.green : Color.red)
                }
                LabeledContent("Scroll listener") {
                    Text(model.listenerRunning ? "Running" : "Stopped")
                        .foregroundStyle(model.listenerRunning ? Color.green : Color.orange)
                }
                LabeledContent("Feedback played") {
                    Text("\(model.feedbackCount)")
                        .monospacedDigit()
                }
                LabeledContent("Static-area events ignored") {
                    Text("\(model.filteredCount)")
                        .monospacedDigit()
                }
                LabeledContent("Last feedback") {
                    Text(model.lastFeedback)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Text("Scrollable observes scroll events only. No keystrokes, screen content, or personal data are collected.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding(.vertical, 8)
        .onAppear { model.reconcileRuntime() }
    }

    private var permissionSummary: String {
        let input = model.inputMonitoringGranted ? "Input Monitoring ✓" : "Input Monitoring needed"
        let accessibility = model.accessibilityGranted ? "Accessibility ✓" : "Accessibility needed"
        return model.smartFilteringEnabled ? "\(input) · \(accessibility)" : input
    }
}
