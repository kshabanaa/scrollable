import SwiftUI

@main
struct ScrollableApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel.shared

    init() {
        // A MenuBarExtra-only scene does not consistently ask AppKit to create
        // a window on first launch. Schedule the app's single settings window
        // explicitly; showMainWindow is idempotent if the delegate also asks.
        DispatchQueue.main.async {
            AppModel.shared.showMainWindow()
        }
    }

    var body: some Scene {
        MenuBarExtra {
            MenuBarContent()
                .environmentObject(model)
        } label: {
            Image(systemName: model.isEnabled ? "waveform.path" : "waveform.path.badge.minus")
        }
        .menuBarExtraStyle(.window)
    }
}
