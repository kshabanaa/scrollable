import ApplicationServices
import CoreGraphics
import Foundation

/// Accessibility queries run exclusively on ScrollMonitor's serial validation
/// queue. The unchecked conformance documents that external serialization.
final class ScrollTargetDetector: @unchecked Sendable {
    enum ScrollBarDecision: Equatable {
        case allowed
        case blocked
        case unknown
    }

    private enum SnapshotScope: Hashable {
        case element(CFHashCode)
        case elementAtPointer(
            container: CFHashCode,
            x: Int,
            y: Int
        )
        case pointerBucket(x: Int, y: Int)
    }

    private struct SnapshotKey: Hashable {
        let processID: pid_t
        let scope: SnapshotScope
    }

    private let systemWideElement = AXUIElementCreateSystemWide()
    private let maximumAncestorDepth = 64
    private let boundaryTolerance = 0.002
    private var motionTracker = TemporalMotionTracker<SnapshotKey>()
    private var recentMotionGate = RecentMotionGate<SnapshotKey>()

    func canScroll(at point: CGPoint, verticalDelta: Double) -> Bool {
        guard AXIsProcessTrusted(), verticalDelta != 0 else { return false }

        var hitElement: AXUIElement?
        let error = AXUIElementCopyElementAtPosition(
            systemWideElement,
            Float(point.x),
            Float(point.y),
            &hitElement
        )
        guard error == .success, var current = hitElement else { return false }
        let originalHitElement = current

        var webArea: AXUIElement?
        var domScrollContainer: AXUIElement?
        var rangeLessScrollArea: AXUIElement?
        var sawGroupOnlyHierarchy = false
        for _ in 0..<maximumAncestorDepth {
            let scrollBar = elementAttribute(kAXVerticalScrollBarAttribute, from: current)
            if let scrollBar {
                switch scrollBarDecision(scrollBar, verticalDelta: verticalDelta) {
                case .allowed:
                    return true
                case .blocked:
                    // The inner container is at its boundary. Continue upward
                    // to support legitimate nested-scroll chaining, but do not
                    // let generic heuristics override this boundary.
                    guard let parent = elementAttribute(kAXParentAttribute, from: current) else {
                        return false
                    }
                    current = parent
                    continue
                case .unknown:
                    break
                }
            }

            let role = stringAttribute(kAXRoleAttribute, from: current)
            if role == "AXWebArea" {
                webArea = current
            } else if role == kAXGroupRole as String {
                sawGroupOnlyHierarchy = true
                if domScrollContainer == nil, isDOMScrollContainer(current) {
                    domScrollContainer = current
                }
            } else if role == kAXScrollAreaRole as String,
                      scrollBar == nil,
                      contentIsLargerThanViewport(current),
                      rangeLessScrollArea == nil {
                // Content size proves that this area can scroll, but not that
                // it moved in the requested direction. Validate its layout
                // after the event so boundaries remain quiet.
                // Keep the innermost matching area: it is the one that would
                // receive the scroll before any parent scroll chaining.
                rangeLessScrollArea = current
            }

            if role == kAXApplicationRole as String { break }
            guard let parent = elementAttribute(kAXParentAttribute, from: current) else { break }
            current = parent
        }

        if let domScrollContainer {
            return domScrollContainerMovedSinceLastSample(
                domScrollContainer,
                verticalDelta: verticalDelta
            )
        }

        if let rangeLessScrollArea {
            return rangeLessScrollAreaMovedSinceLastSample(
                rangeLessScrollArea,
                verticalDelta: verticalDelta
            )
        }

        // Chrome sometimes omits scrollbar/range attributes. For web areas,
        // compare a compact descendant-layout signature across successive
        // post-event samples. Static pages never change; real scrolling does.
        if let webArea {
            return webHierarchyMovedSinceLastSample(
                from: originalHitElement,
                in: webArea,
                at: point,
                verticalDelta: verticalDelta
            )
        }

        // Electron views such as Codex can expose their entire hierarchy as
        // nested AXGroup elements, with no AXWebArea or AXScrollArea at all.
        // In that case, compare only the role/frame chain beneath the fixed
        // pointer position. Real scrolling changes the element or its geometry;
        // static areas and scroll boundaries remain unchanged.
        guard sawGroupOnlyHierarchy else { return false }
        return groupHierarchyMovedSinceLastSample(
            originalHitElement,
            at: point,
            verticalDelta: verticalDelta
        )
    }

    private func scrollBarDecision(
        _ scrollBar: AXUIElement,
        verticalDelta: Double
    ) -> ScrollBarDecision {
        Self.scrollBarDecision(
            value: numberAttribute(kAXValueAttribute, from: scrollBar),
            reportedMinimum: numberAttribute(kAXMinValueAttribute, from: scrollBar),
            reportedMaximum: numberAttribute(kAXMaxValueAttribute, from: scrollBar),
            enabled: boolAttribute(kAXEnabledAttribute, from: scrollBar),
            verticalDelta: verticalDelta,
            boundaryTolerance: boundaryTolerance
        )
    }

    static func scrollBarDecision(
        value: Double?,
        reportedMinimum: Double?,
        reportedMaximum: Double?,
        enabled: Bool?,
        verticalDelta: Double,
        boundaryTolerance: Double = 0.002
    ) -> ScrollBarDecision {
        if enabled == false {
            return .blocked
        }
        guard let value else {
            return .unknown
        }

        let minimum: Double
        let maximum: Double
        if let reportedMinimum, let reportedMaximum,
           reportedMaximum - reportedMinimum > boundaryTolerance {
            minimum = reportedMinimum
            maximum = reportedMaximum
        } else if (-boundaryTolerance...(1 + boundaryTolerance)).contains(value) {
            // Overlay scrollbars in Safari/AppKit sometimes expose a normalized
            // value while reporting a degenerate 0...0 range.
            minimum = 0
            maximum = 1
        } else {
            return .unknown
        }

        if verticalDelta > 0 {
            return value > minimum + boundaryTolerance ? .allowed : .blocked
        }
        return value < maximum - boundaryTolerance ? .allowed : .blocked
    }

    private func webHierarchyMovedSinceLastSample(
        from hitElement: AXUIElement,
        in webArea: AXUIElement,
        at point: CGPoint,
        verticalDelta: Double
    ) -> Bool {
        let bucket = pointerBucket(for: point)
        let key = snapshotKey(
            for: webArea,
            scope: .elementAtPointer(
                container: CFHash(webArea),
                x: bucket.x,
                y: bucket.y
            )
        )
        return movedSinceLastSample(
            key: key,
            signature: webAreaLayoutSignature(
                from: hitElement,
                in: webArea
            ),
            verticalDelta: verticalDelta
        )
    }

    private func domScrollContainerMovedSinceLastSample(
        _ container: AXUIElement,
        verticalDelta: Double
    ) -> Bool {
        let key = snapshotKey(
            for: container,
            scope: .element(CFHash(container))
        )
        return movedSinceLastSample(
            key: key,
            signature: descendantLayoutSignature(for: container),
            verticalDelta: verticalDelta
        )
    }

    private func rangeLessScrollAreaMovedSinceLastSample(
        _ scrollArea: AXUIElement,
        verticalDelta: Double
    ) -> Bool {
        let key = snapshotKey(
            for: scrollArea,
            scope: .element(CFHash(scrollArea))
        )
        return movedSinceLastSample(
            key: key,
            signature: descendantLayoutSignature(for: scrollArea),
            verticalDelta: verticalDelta
        )
    }

    private func groupHierarchyMovedSinceLastSample(
        _ hitElement: AXUIElement,
        at point: CGPoint,
        verticalDelta: Double
    ) -> Bool {
        let bucket = pointerBucket(for: point)
        let key = snapshotKey(
            for: hitElement,
            scope: .pointerBucket(
                x: bucket.x,
                y: bucket.y
            )
        )
        return movedSinceLastSample(
            key: key,
            signature: ancestorLayoutSignature(from: hitElement),
            verticalDelta: verticalDelta
        )
    }

    private func snapshotKey(
        for element: AXUIElement,
        scope: SnapshotScope
    ) -> SnapshotKey {
        SnapshotKey(processID: processID(of: element), scope: scope)
    }

    private func processID(of element: AXUIElement) -> pid_t {
        var processID: pid_t = 0
        AXUIElementGetPid(element, &processID)
        return processID
    }

    private func pointerBucket(for point: CGPoint) -> (x: Int, y: Int) {
        let bucketSize = 64.0
        return (
            x: Int((point.x / bucketSize).rounded(.down)),
            y: Int((point.y / bucketSize).rounded(.down))
        )
    }

    private func movedSinceLastSample(
        key: SnapshotKey,
        signature: Int,
        verticalDelta: Double
    ) -> Bool {
        let timestamp = CFAbsoluteTimeGetCurrent()
        let moved = motionTracker.record(
            key: key,
            signature: signature,
            timestamp: timestamp
        )
        let direction = verticalDelta > 0 ? 1 : verticalDelta < 0 ? -1 : 0
        if moved {
            recentMotionGate.recordMovement(
                for: key,
                direction: direction,
                timestamp: timestamp
            )
            return true
        }
        return recentMotionGate.allows(
            key: key,
            direction: direction,
            timestamp: timestamp
        )
    }

    private func descendantLayoutSignature(for root: AXUIElement) -> Int {
        var hasher = Hasher()
        var visited = 0

        func visit(_ element: AXUIElement, depth: Int) {
            guard depth <= 4, visited < 48 else { return }
            visited += 1
            hasher.combine(stringAttribute(kAXRoleAttribute, from: element))
            hasher.combine(stringAttribute("ChromeAXNodeId", from: element))
            hashVisibleCharacterRange(of: element, into: &hasher)
            if let frame = rectAttribute("AXFrame", from: element) {
                hasher.combine(Int(frame.origin.x.rounded()))
                hasher.combine(Int(frame.origin.y.rounded()))
                hasher.combine(Int(frame.size.width.rounded()))
                hasher.combine(Int(frame.size.height.rounded()))
            }
            for child in elementArrayAttribute(kAXChildrenAttribute, from: element) {
                visit(child, depth: depth + 1)
                if visited >= 48 { break }
            }
        }

        visit(root, depth: 0)
        return hasher.finalize()
    }

    /// Electron apps can keep the hit element and its complete ancestor chain
    /// fixed while virtualizing the contents of an `AXWebArea`. Include a
    /// compact role/node/frame signature of that visible subtree so a real
    /// scroll in ChatGPT Desktop is observable without reading page content.
    private func webAreaLayoutSignature(
        from hitElement: AXUIElement,
        in webArea: AXUIElement
    ) -> Int {
        var hasher = Hasher()
        hasher.combine(ancestorLayoutSignature(from: hitElement))
        hasher.combine(descendantLayoutSignature(for: webArea))
        return hasher.finalize()
    }

    private func ancestorLayoutSignature(from hitElement: AXUIElement) -> Int {
        var hasher = Hasher()
        var current: AXUIElement? = hitElement

        for _ in 0..<maximumAncestorDepth {
            guard let element = current else { break }
            hasher.combine(stringAttribute(kAXRoleAttribute, from: element))
            // Chromium exposes this opaque node identifier even when it omits
            // useful scroll ranges. It contains no text or browsing content.
            hasher.combine(stringAttribute("ChromeAXNodeId", from: element))
            hashVisibleCharacterRange(of: element, into: &hasher)
            if let frame = rectAttribute("AXFrame", from: element) {
                hasher.combine(Int(frame.origin.x.rounded()))
                hasher.combine(Int(frame.origin.y.rounded()))
                hasher.combine(Int(frame.size.width.rounded()))
                hasher.combine(Int(frame.size.height.rounded()))
            }
            current = elementAttribute(kAXParentAttribute, from: element)
        }

        return hasher.finalize()
    }

    /// Some Electron web views report their viewport as a numeric visible
    /// character range even when they omit a scrollbar. The range is used only
    /// as a transient scroll-position fingerprint; no characters or other
    /// document content are requested or retained.
    private func hashVisibleCharacterRange(
        of element: AXUIElement,
        into hasher: inout Hasher
    ) {
        guard let range = rangeAttribute("AXVisibleCharacterRange", from: element) else {
            return
        }
        hasher.combine(range.location)
        hasher.combine(range.length)
    }

    private func rawAttribute(_ name: String, from element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else {
            return nil
        }
        return value
    }

    private func elementAttribute(_ name: String, from element: AXUIElement) -> AXUIElement? {
        guard let value = rawAttribute(name, from: element),
              CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private func elementArrayAttribute(_ name: String, from element: AXUIElement) -> [AXUIElement] {
        guard let values = rawAttribute(name, from: element) as? [Any] else { return [] }
        return values.compactMap { value in
            let reference = value as CFTypeRef
            guard CFGetTypeID(reference) == AXUIElementGetTypeID() else { return nil }
            return unsafeDowncast(reference, to: AXUIElement.self)
        }
    }

    private func numberAttribute(_ name: String, from element: AXUIElement) -> Double? {
        (rawAttribute(name, from: element) as? NSNumber)?.doubleValue
    }

    private func boolAttribute(_ name: String, from element: AXUIElement) -> Bool? {
        (rawAttribute(name, from: element) as? NSNumber)?.boolValue
    }

    private func stringAttribute(_ name: String, from element: AXUIElement) -> String? {
        rawAttribute(name, from: element) as? String
    }

    private func sizeAttribute(_ name: String, from element: AXUIElement) -> CGSize? {
        guard let raw = rawAttribute(name, from: element),
              CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        let value = unsafeDowncast(raw, to: AXValue.self)
        guard AXValueGetType(value) == .cgSize else { return nil }
        var size = CGSize.zero
        return AXValueGetValue(value, .cgSize, &size) ? size : nil
    }

    private func rectAttribute(_ name: String, from element: AXUIElement) -> CGRect? {
        guard let raw = rawAttribute(name, from: element),
              CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        let value = unsafeDowncast(raw, to: AXValue.self)
        guard AXValueGetType(value) == .cgRect else { return nil }
        var rect = CGRect.zero
        return AXValueGetValue(value, .cgRect, &rect) ? rect : nil
    }

    private func rangeAttribute(_ name: String, from element: AXUIElement) -> CFRange? {
        guard let raw = rawAttribute(name, from: element),
              CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        let value = unsafeDowncast(raw, to: AXValue.self)
        guard AXValueGetType(value) == .cfRange else { return nil }
        var range = CFRange(location: 0, length: 0)
        return AXValueGetValue(value, .cfRange, &range) ? range : nil
    }

    private func contentIsLargerThanViewport(_ element: AXUIElement) -> Bool {
        guard let content = sizeAttribute("AXContentSize", from: element),
              let viewport = sizeAttribute(kAXSizeAttribute, from: element) else { return false }
        return content.height > viewport.height + 1
    }

    private func isDOMScrollContainer(_ element: AXUIElement) -> Bool {
        guard let rawClasses = rawAttribute("AXDOMClassList", from: element) else { return false }
        let classNames: [String]
        if let text = rawClasses as? String {
            classNames = text.split(whereSeparator: \.isWhitespace).map(String.init)
        } else if let values = rawClasses as? [String] {
            classNames = values
        } else {
            return false
        }
        let classes = Set(classNames.map { $0.lowercased() })
        if !classes.isDisjoint(with: [
            "overflow-y-auto",
            "overflow-y-scroll",
            "overflow-auto",
            "overflow-scroll"
        ]) {
            return true
        }
        return classes.contains { $0.contains("scroll-container") }
    }
}
