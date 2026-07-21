import Foundation

/// Owns one passive source and the pure normalization/scheduling path. Source
/// callbacks do bounded in-memory work and never perform I/O or accessibility
/// queries.
final class ScrollMonitor: @unchecked Sendable {
    var onFeedback: ((FeedbackEmission) -> Void)?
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
        configuration.density = density
        let started = source.start()
        setRunning(started)
        return started
    }

    func stop() {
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
        guard let event = normalizer.normalize(rawEvent) else { return }
        configuration.density = density
        let feedback = scheduler.schedule(
            event,
            configuration: configuration,
            audioEnabled: audioEnabled,
            hapticsEnabled: hapticsEnabled
        )
        for emission in feedback {
            onFeedback?(emission)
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
