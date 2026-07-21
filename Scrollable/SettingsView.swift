import SwiftUI

struct RootWindowView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if model.hasCompletedOnboarding {
            SettingsView()
        } else {
            OnboardingView()
        }
    }
}

struct OnboardingView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "waveform.path")
                .font(.system(size: 52, weight: .medium))
                .accessibilityHidden(true)
            VStack(spacing: 8) {
                Text("Make scrolling feel tactile")
                    .font(.largeTitle.bold())
                Text(
                    "Scrollable adds a short original sound and optional " +
                    "Force Touch pulse as you scroll."
                )
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            }

            VStack(alignment: .leading, spacing: 12) {
                privacyRow(
                    "Observed",
                    "Vertical scroll distance, direction, timing, device type, and momentum."
                )
                privacyRow(
                    "Never collected",
                    "Keystrokes, screen contents, text, URLs, documents, or scroll history."
                )
                privacyRow(
                    "Always local",
                    "No account, analytics, advertising, network requests, or cloud storage."
                )
            }
            .padding()
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 12))

            Text(
                "macOS Input Monitoring is requested only when you choose " +
                "Enable Scrollable. The event listener is passive and cannot " +
                "change or block scrolling."
            )
            .font(.callout)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)

            HStack {
                Button("Not Now") {
                    model.completeOnboardingWithoutEnabling()
                }
                Spacer()
                Button("Enable Scrollable") {
                    model.completeOnboardingAndEnable()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(34)
        .frame(maxWidth: 620)
    }

    private func privacyRow(_ title: String, _ detail: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.headline)
            Text(detail).foregroundStyle(.secondary)
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var confirmsReset = false

    var body: some View {
        Form {
            Section("Feedback") {
                Toggle("Enable Scrollable", isOn: $model.isEnabled)
                Picker("Feedback mode", selection: $model.feedbackMode) {
                    ForEach(FeedbackMode.allCases) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                Picker("Sound preset", selection: $model.selectedSound) {
                    ForEach(SoundProfile.allCases) { profile in
                        Text(profile.title).tag(profile)
                    }
                }
                .disabled(!model.feedbackMode.usesAudio)

                LabeledContent("Volume") {
                    Slider(value: $model.volume, in: 0...1)
                        .frame(width: 240)
                        .accessibilityLabel("Feedback volume")
                }
                .disabled(!model.feedbackMode.usesAudio)

                LabeledContent("Detent density") {
                    VStack(alignment: .trailing, spacing: 2) {
                        Slider(value: $model.density, in: 0...1)
                            .frame(width: 240)
                            .accessibilityLabel("Detent density")
                        HStack {
                            Text("Sparse")
                            Spacer()
                            Text("Balanced")
                            Spacer()
                            Text("Dense")
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(width: 240)
                    }
                }
                Button("Preview Feedback") { model.previewFeedback() }
                    .buttonStyle(.borderedProminent)
            }

            Section("System") {
                LabeledContent("Status") {
                    Text(model.runtimeStatus.title)
                }
                LabeledContent("Input Monitoring") {
                    Text(model.permissionGranted ? "Allowed" : "Required")
                }
                if !model.permissionGranted {
                    HStack {
                        Button("Request Permission") { model.requestPermission() }
                        Button("Open Privacy Settings") {
                            model.openPermissionSettings()
                        }
                    }
                }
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
                }
                Text(model.hapticsCompatibilityDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Excluded Applications") {
                Text(
                    "Feedback is skipped while an excluded application is frontmost. " +
                    "Only bundle identifiers are stored locally."
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                if let name = model.lastExternalApplicationName,
                   let identifier = model.lastExternalBundleIdentifier,
                   !model.excludedBundleIdentifiers.contains(identifier) {
                    Button("Exclude \(name)") {
                        model.addLastExternalApplicationToExclusions()
                    }
                    .help(identifier)
                }

                ForEach(
                    model.excludedBundleIdentifiers.sorted(),
                    id: \.self
                ) { identifier in
                    HStack {
                        Text(identifier).textSelection(.enabled)
                        Spacer()
                        Button("Remove") {
                            model.removeExclusion(identifier)
                        }
                        .accessibilityLabel("Remove \(identifier) from exclusions")
                    }
                }
                if model.excludedBundleIdentifiers.isEmpty {
                    Text("No applications excluded")
                        .foregroundStyle(.secondary)
                }
            }

            Section("Diagnostics") {
                LabeledContent("Audio assets") {
                    Text(model.audioReady ? "Ready" : "Unavailable")
                }
                LabeledContent("Scroll listener") {
                    Text(model.listenerRunning ? "Running" : "Stopped")
                }
                LabeledContent("Feedback count") {
                    Text("\(model.feedbackCount)").monospacedDigit()
                }
                LabeledContent("Last result") {
                    Text(model.lastFeedback)
                }
            }

            Section("Privacy and Reset") {
                Text(
                    "Scrollable processes scroll metadata in memory. It never " +
                    "stores scroll activity and contains no networking or analytics."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
                Button("Reset All Settings…", role: .destructive) {
                    confirmsReset = true
                }
            }
        }
        .formStyle(.grouped)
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
}
