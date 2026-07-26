import CoreGraphics
import Foundation

/// Passive Core Graphics source. The tap is listen-only and always returns
/// the original event without modification.
final class CGEventTapSource: ScrollEventSource, @unchecked Sendable {
    let kind = ScrollEventSourceKind.coreGraphics
    var onEvent: ((RawScrollEvent) -> Void)?
    var onRunningChanged: ((Bool) -> Void)?
    private(set) var isRunning = false

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?

    deinit {
        stop()
    }

    @discardableResult
    func start() -> Bool {
        guard !isRunning else { return true }

        let mask = CGEventMask(1 << CGEventType.scrollWheel.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let source = Unmanaged<CGEventTapSource>
                .fromOpaque(userInfo)
                .takeUnretainedValue()

            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                source.recoverEventTap()
                return Unmanaged.passUnretained(event)
            }
            if type == .scrollWheel {
                source.consume(event)
            }
            return Unmanaged.passUnretained(event)
        }

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: callback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            setRunning(false)
            return false
        }

        eventTap = tap
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        runLoopSource = source
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        setRunning(CFMachPortIsValid(tap) && CGEvent.tapIsEnabled(tap: tap))
        return isRunning
    }

    func stop() {
        if let eventTap {
            CGEvent.tapEnable(tap: eventTap, enable: false)
        }
        if let runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
        }
        runLoopSource = nil
        eventTap = nil
        setRunning(false)
    }

    private func recoverEventTap() {
        guard let eventTap, CFMachPortIsValid(eventTap) else {
            stop()
            _ = start()
            return
        }
        CGEvent.tapEnable(tap: eventTap, enable: true)
        setRunning(CGEvent.tapIsEnabled(tap: eventTap))
    }

    private func consume(_ event: CGEvent) {
        let continuous = event.getIntegerValueField(
            .scrollWheelEventIsContinuous
        ) != 0
        let pointY = event.getDoubleValueField(
            .scrollWheelEventPointDeltaAxis1
        )
        let lineY = event.getDoubleValueField(.scrollWheelEventDeltaAxis1)
        let pointX = event.getDoubleValueField(
            .scrollWheelEventPointDeltaAxis2
        )
        let lineX = event.getDoubleValueField(.scrollWheelEventDeltaAxis2)

        onEvent?(RawScrollEvent(
            horizontalDelta: continuous && pointX != 0 ? pointX : lineX,
            verticalDelta: continuous && pointY != 0 ? pointY : lineY,
            pointVerticalDelta: pointY,
            lineVerticalDelta: lineY,
            location: event.location,
            isContinuous: continuous,
            gesturePhase: ScrollGesturePhase(eventPhaseRawValue: UInt(max(
                event.getIntegerValueField(.scrollWheelEventScrollPhase),
                0
            ))),
            momentumPhase: ScrollGesturePhase(eventPhaseRawValue: UInt(max(
                event.getIntegerValueField(.scrollWheelEventMomentumPhase),
                0
            ))),
            timestamp: ProcessInfo.processInfo.systemUptime
        ))
    }

    private func setRunning(_ value: Bool) {
        guard isRunning != value else { return }
        isRunning = value
        onRunningChanged?(value)
    }
}
