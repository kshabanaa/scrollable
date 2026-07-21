import CoreGraphics
import Foundation

/// All mutable event-tap state is accessed on the main run loop. Validation is
/// serialized on validationQueue; @unchecked Sendable documents this split.
final class ScrollMonitor: @unchecked Sendable {
    var onTick: ((Double) -> Void)?
    var onFiltered: (() -> Void)?
    var onRunningChanged: ((Bool) -> Void)?
    var requiresTargetValidation = true
    var density = 0.60
    private(set) var isRunning = false

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var cadence = ScrollCadence()
    private let validationQueue = DispatchQueue(
        label: "app.scrollable.Scrollable.target-validation",
        qos: .userInteractive
    )
    private let targetDetector = ScrollTargetDetector()
    private var validationPending = false
    private var generation: UInt = 0

    deinit {
        stop()
    }

    @discardableResult
    func start() -> Bool {
        guard !isRunning else { return true }
        generation &+= 1

        let mask = CGEventMask(1 << CGEventType.scrollWheel.rawValue)
        let callback: CGEventTapCallBack = { _, type, event, userInfo in
            guard let userInfo else { return Unmanaged.passUnretained(event) }
            let monitor = Unmanaged<ScrollMonitor>.fromOpaque(userInfo).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                monitor.recoverEventTap()
                return Unmanaged.passUnretained(event)
            }
            guard type == .scrollWheel else { return Unmanaged.passUnretained(event) }
            monitor.consume(event)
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
        setRunning(CFMachPortIsValid(tap))
        return isRunning
    }

    func stop() {
        generation &+= 1
        validationPending = false
        cadence.reset()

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
        // Do not grow/coalesce an unbounded backlog while an AX query is active.
        guard !validationPending else { return }

        let continuous = event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0
        let pointDelta = event.getDoubleValueField(.scrollWheelEventPointDeltaAxis1)
        let lineDelta = event.getDoubleValueField(.scrollWheelEventDeltaAxis1)
        let signedDelta = continuous && pointDelta != 0 ? pointDelta : lineDelta
        let magnitude = continuous
            ? max(abs(pointDelta), abs(lineDelta) * 3)
            : max(abs(lineDelta) * 8, 1)

        guard let intensity = cadence.candidate(
            magnitude: magnitude,
            signedDelta: signedDelta,
            timestamp: CFAbsoluteTimeGetCurrent(),
            density: density
        ) else { return }

        guard requiresTargetValidation else {
            onTick?(intensity)
            return
        }

        validationPending = true
        let requestGeneration = generation
        let location = event.location
        let detector = targetDetector
        validationQueue.async { [weak self] in
            let immediateResult = detector.canScroll(at: location, verticalDelta: signedDelta)
            // The event tap runs before Chromium/Electron has painted its new
            // scroll position. A short second sample catches the first gesture
            // while remaining below the cadence interval.
            if !immediateResult {
                Thread.sleep(forTimeInterval: 0.025)
            }
            let allowed = immediateResult || detector.canScroll(
                at: location,
                verticalDelta: signedDelta
            )
            DispatchQueue.main.async { [weak self] in
                guard let self,
                      self.generation == requestGeneration,
                      self.isRunning else { return }
                self.validationPending = false
                allowed ? self.onTick?(intensity) : self.onFiltered?()
            }
        }
    }

    private func setRunning(_ value: Bool) {
        guard isRunning != value else { return }
        isRunning = value
        onRunningChanged?(value)
    }
}
