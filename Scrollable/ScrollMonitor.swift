import CoreGraphics
import Foundation

/// Owns one passive source and the pure normalization/scheduling path. Source
/// callbacks do bounded in-memory work. Accessibility validation runs on a
/// dedicated serial queue and never blocks the event tap.
final class ScrollMonitor: @unchecked Sendable {
    private struct ValidationRequest: Sendable {
        let feedback: [FeedbackEmission]
        let location: CGPoint
        let signedDelta: Double
    }

    var onFeedback: ((FeedbackEmission) -> Void)?
    var onFiltered: (() -> Void)?
    var onRunningChanged: ((Bool) -> Void)?
    var density = 0.6
    var audioEnabled = true
    var hapticsEnabled = true
    private(set) var isRunning = false
    private(set) var sourceKind: ScrollEventSourceKind

    private var source: ScrollEventSource
    private var normalizer = InputNormalizer()
    private var scheduler = DetentScheduler()
    private var configuration = DetentScheduler.Configuration()
    private let validationQueue = DispatchQueue(
        label: "com.shabana.Scrollable.target-validation",
        qos: .userInteractive
    )
    private let targetDetector = ScrollTargetDetector()
    private var validationPending = false
    private var deferredValidation: ValidationRequest?
    private var generation: UInt = 0

    init(sourceKind: ScrollEventSourceKind = .coreGraphics) {
        self.sourceKind = sourceKind
        source = Self.makeSource(sourceKind)
        connectSource()
    }

    deinit {
        stop()
    }

    @discardableResult
    func start() -> Bool {
        guard !isRunning else { return true }
        generation &+= 1
        configuration.density = density
        let started = source.start()
        setRunning(started)
        return started
    }

    func stop() {
        generation &+= 1
        validationPending = false
        deferredValidation = nil
        source.stop()
        normalizer.reset()
        scheduler.reset()
        setRunning(false)
    }

    func selectSource(_ kind: ScrollEventSourceKind) {
        guard sourceKind != kind else { return }
        let wasRunning = isRunning
        stop()
        sourceKind = kind
        source = Self.makeSource(kind)
        connectSource()
        if wasRunning {
            _ = start()
        }
    }

    private func connectSource() {
        source.onEvent = { [weak self] event in
            self?.consume(event)
        }
        source.onRunningChanged = { [weak self] running in
            self?.setRunning(running)
        }
    }

    private func consume(_ rawEvent: RawScrollEvent) {
        guard Thread.isMainThread else {
            DispatchQueue.main.async { [weak self] in
                self?.consume(rawEvent)
            }
            return
        }
        guard let event = normalizer.normalize(rawEvent) else { return }
        if event.endsGesture {
            deferredValidation = nil
            scheduler.resetGesture()
            return
        }

        configuration.density = density
        let feedback = scheduler.schedule(
            event,
            configuration: configuration,
            audioEnabled: audioEnabled,
            hapticsEnabled: hapticsEnabled
        )
        guard !feedback.isEmpty else { return }

        let request = ValidationRequest(
            feedback: feedback,
            location: rawEvent.location,
            signedDelta: event.signedDistance
        )
        if validationPending {
            // Keep only the newest rate-limited candidate. This prevents fast
            // scrolling from going silent while preserving a strictly bounded
            // Accessibility workload and validating every delivered click.
            deferredValidation = request
            return
        }
        validate(request)
    }

    private func validate(_ request: ValidationRequest) {
        validationPending = true
        let requestGeneration = generation
        let detector = targetDetector
        validationQueue.async { [weak self] in
            let immediateResult = detector.canScroll(
                at: request.location,
                verticalDelta: request.signedDelta
            )

            // The listen-only callback can run before Chromium/Electron paints
            // its new scroll position. A short second sample detects actual
            // movement without delaying or modifying the source event.
            if !immediateResult {
                Thread.sleep(forTimeInterval: 0.025)
            }
            let allowed = immediateResult || detector.canScroll(
                at: request.location,
                verticalDelta: request.signedDelta
            )

            DispatchQueue.main.async { [weak self] in
                guard let self,
                      self.generation == requestGeneration,
                      self.isRunning else { return }
                self.validationPending = false
                guard allowed else {
                    self.deferredValidation = nil
                    self.scheduler.reset()
                    self.onFiltered?()
                    return
                }
                for emission in request.feedback {
                    self.onFeedback?(emission)
                }
                if let deferred = self.deferredValidation {
                    self.deferredValidation = nil
                    self.validate(deferred)
                }
            }
        }
    }

    private func setRunning(_ value: Bool) {
        guard isRunning != value else { return }
        isRunning = value
        onRunningChanged?(value)
    }

    private static func makeSource(
        _ kind: ScrollEventSourceKind
    ) -> ScrollEventSource {
        switch kind {
        case .coreGraphics: CGEventTapSource()
        case .appKit: NSEventSource()
        }
    }
}
