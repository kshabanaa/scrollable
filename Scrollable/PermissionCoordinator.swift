import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

@MainActor
final class PermissionCoordinator {
    enum State: String, Equatable, Sendable {
        case granted
        case denied
    }

    enum Event: Equatable, Sendable {
        case refreshed(isGranted: Bool)
        case requestCompleted(isGranted: Bool)
        case revoked
    }

    nonisolated static func reduce(_ state: State, event: Event) -> State {
        switch event {
        case let .refreshed(isGranted), let .requestCompleted(isGranted):
            isGranted ? .granted : .denied
        case .revoked:
            .denied
        }
    }

    var state: State {
        CGPreflightListenEventAccess() ? .granted : .denied
    }

    var accessibilityState: State {
        AXIsProcessTrusted() ? .granted : .denied
    }

    @discardableResult
    func requestInputMonitoring() -> Bool {
        CGPreflightListenEventAccess() || CGRequestListenEventAccess()
    }

    @discardableResult
    func requestAccessibility() -> Bool {
        guard !AXIsProcessTrusted() else { return true }
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    func openInputMonitoringSettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"
        ) else { return }
        NSWorkspace.shared.open(url)
    }

    func openAccessibilitySettings() {
        guard let url = URL(
            string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        ) else { return }
        NSWorkspace.shared.open(url)
    }
}
