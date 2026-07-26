import AppKit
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
            Image(nsImage: Self.menuBarIcon)
                .renderingMode(.template)
                .interpolation(.high)
                .frame(width: 18, height: 18)
                .accessibilityLabel("Scrollable: \(model.runtimeStatus.title)")
        }
        .menuBarExtraStyle(.window)
    }

    private static let menuBarIcon: NSImage = {
        let image: NSImage
        if let url = Bundle.main.url(
            forResource: "MenuBarIcon",
            withExtension: "png"
        ), let bundledImage = NSImage(contentsOf: url) {
            image = bundledImage
        } else {
            image = NSImage(
                systemSymbolName: "scribble.variable",
                accessibilityDescription: "Scrollable"
            ) ?? NSImage(size: NSSize(width: 18, height: 18))
        }
        image.size = NSSize(width: 18, height: 18)
        image.isTemplate = true
        return image
    }()
}
