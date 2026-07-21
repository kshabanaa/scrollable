import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppModel.shared.reconcileRuntime()
        // SwiftUI's menu-bar scene is not fully attached at the first delegate
        // callback on every macOS release. Present on the next run-loop turn so
        // a normal Finder/Xcode launch always opens a visible settings window.
        DispatchQueue.main.async {
            AppModel.shared.showMainWindow()
        }
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        AppModel.shared.reconcileRuntime()
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        AppModel.shared.showMainWindow()
        return true
    }
}
