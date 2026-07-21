import AppKit
import Foundation

@MainActor
final class HapticFeedbackEngine {
    /// AppKit exposes a public performer but no reliable public hardware query.
    /// Calling it is safe; unsupported Macs simply produce no pulse.
    func perform() {
        NSHapticFeedbackManager.defaultPerformer.perform(
            .generic,
            performanceTime: .now
        )
    }
}
