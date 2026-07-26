import AppKit
import CoreGraphics
import Foundation

/// Diagnostic alternative using passive AppKit monitors. The local callback
/// always returns its input event unchanged.
final class NSEventSource: ScrollEventSource, @unchecked Sendable {
    let kind = ScrollEventSourceKind.appKit
    var onEvent: ((RawScrollEvent) -> Void)?
    var onRunningChanged: ((Bool) -> Void)?
    private(set) var isRunning = false

    private var globalMonitor: Any?
    private var localMonitor: Any?

    deinit {
        stop()
    }

    @discardableResult
    func start() -> Bool {
        guard !isRunning else { return true }

        globalMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: .scrollWheel
        ) { [weak self] event in
            self?.consume(event)
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(
            matching: .scrollWheel
        ) { [weak self] event in
            self?.consume(event)
            return event
        }

        setRunning(globalMonitor != nil && localMonitor != nil)
        if !isRunning {
            stop()
        }
        return isRunning
    }

    func stop() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
        }
        globalMonitor = nil
        localMonitor = nil
        setRunning(false)
    }

    private func consume(_ event: NSEvent) {
        onEvent?(RawScrollEvent(
            horizontalDelta: Double(event.scrollingDeltaX),
            verticalDelta: Double(event.scrollingDeltaY),
            pointVerticalDelta: event.hasPreciseScrollingDeltas
                ? Double(event.scrollingDeltaY) : 0,
            lineVerticalDelta: event.hasPreciseScrollingDeltas
                ? 0 : Double(event.scrollingDeltaY),
            location: CGEvent(source: nil)?.location ?? .zero,
            isContinuous: event.hasPreciseScrollingDeltas,
            gesturePhase: ScrollGesturePhase(
                eventPhaseRawValue: event.phase.rawValue
            ),
            momentumPhase: ScrollGesturePhase(
                eventPhaseRawValue: event.momentumPhase.rawValue
            ),
            timestamp: ProcessInfo.processInfo.systemUptime
        ))
    }

    private func setRunning(_ value: Bool) {
        guard isRunning != value else { return }
        isRunning = value
        onRunningChanged?(value)
    }
}
