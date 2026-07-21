import SwiftUI

@main
struct ScrollableApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent()
                .environmentObject(model)
        } label: {
            Image(systemName: menuBarSymbol)
                .accessibilityLabel("Scrollable: \(model.runtimeStatus.title)")
        }
        .menuBarExtraStyle(.window)
    }

    private var menuBarSymbol: String {
        switch model.runtimeStatus {
        case .ready: "waveform.path"
        case .permissionNeeded: "exclamationmark.triangle"
        case .paused: "pause.circle"
        case .disabled, .listenerFailed: "waveform.path.badge.minus"
        }
    }
}
