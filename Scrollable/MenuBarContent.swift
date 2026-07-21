import SwiftUI

struct MenuBarContent: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Scrollable")
                        .font(.headline)
                    Text(model.statusMessage)
                        .font(.caption)
                        .foregroundStyle(model.permissionGranted ? Color.secondary : Color.orange)
                }
                Spacer()
                Toggle("Enabled", isOn: $model.isEnabled)
                    .labelsHidden()
                    .toggleStyle(.switch)
            }

            Divider()

            Picker("Sound", selection: $model.selectedSound) {
                ForEach(AppModel.SoundProfile.allCases) { profile in
                    Text(profile.title).tag(profile)
                }
            }

            HStack {
                Image(systemName: "speaker.fill")
                Slider(value: $model.volume, in: 0...1)
                Image(systemName: "speaker.wave.3.fill")
            }
            .foregroundStyle(.secondary)

            Toggle("Trackpad haptics", isOn: $model.hapticsEnabled)

            HStack {
                Button("Preview") { model.previewSound() }
                Spacer()
                if !model.permissionGranted {
                    Button("Grant Permission") { model.requestPermission() }
                        .buttonStyle(.borderedProminent)
                }
            }

            Divider()

            HStack {
                Button("Settings…") {
                    model.showMainWindow()
                }
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }
        }
        .padding(16)
        .frame(width: 310)
        .onAppear { model.reconcileRuntime() }
    }
}
