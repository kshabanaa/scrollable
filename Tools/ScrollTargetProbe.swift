import CoreGraphics
import ApplicationServices
import Foundation

@main
struct ScrollTargetProbe {
    static func main() {
        guard CommandLine.arguments.count == 4,
              let x = Double(CommandLine.arguments[1]),
              let y = Double(CommandLine.arguments[2]),
              let delta = Double(CommandLine.arguments[3]) else {
            print("usage: probe x y verticalDelta")
            exit(2)
        }
        let detector = ScrollTargetDetector()
        print(detector.canScroll(at: CGPoint(x: x, y: y), verticalDelta: delta))

        let system = AXUIElementCreateSystemWide()
        var hit: AXUIElement?
        guard AXUIElementCopyElementAtPosition(system, Float(x), Float(y), &hit) == .success,
              var current = hit else { return }
        for depth in 0..<64 {
            print("[\(depth)]", describe(current))
            let role = text(kAXRoleAttribute, current)
            if role == kAXScrollAreaRole as String || role == "AXWebArea" {
                print("    attributes:", attributeNames(current).joined(separator: ", "))
                print("    actions:", actionNames(current).joined(separator: ", "))
            }
            guard let parent = element(kAXParentAttribute, current) else { break }
            current = parent
        }
    }

    private static func raw(_ name: String, _ element: AXUIElement) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success else { return nil }
        return value
    }

    private static func element(_ name: String, _ source: AXUIElement) -> AXUIElement? {
        guard let value = raw(name, source), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return unsafeBitCast(value, to: AXUIElement.self)
    }

    private static func text(_ name: String, _ source: AXUIElement) -> String {
        raw(name, source) as? String ?? "–"
    }

    private static func number(_ name: String, _ source: AXUIElement) -> String {
        (raw(name, source) as? NSNumber)?.stringValue ?? "–"
    }

    private static func describe(_ source: AXUIElement) -> String {
        let role = text(kAXRoleAttribute, source)
        let title = text(kAXTitleAttribute, source)
        let frame = rect("AXFrame", source).map { NSStringFromRect($0) } ?? "–"
        let visibleRange = range(kAXVisibleCharacterRangeAttribute, source).map { "\($0.location):\($0.length)" } ?? "–"
        let characters = number("AXNumberOfCharacters", source)
        let domClasses = text("AXDOMClassList", source)
        let chromeNode = text("ChromeAXNodeId", source)
        guard let bar = element(kAXVerticalScrollBarAttribute, source) else {
            return "role=\(role) title=\(title) frame=\(frame) visible=\(visibleRange) chars=\(characters) classes=\(domClasses) node=\(chromeNode)"
        }
        return "role=\(role) title=\(title) frame=\(frame) scrollbar value=\(number(kAXValueAttribute, bar)) min=\(number(kAXMinValueAttribute, bar)) max=\(number(kAXMaxValueAttribute, bar))"
    }

    private static func range(_ name: String, _ element: AXUIElement) -> CFRange? {
        guard let raw = raw(name, element), CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        let value = unsafeBitCast(raw, to: AXValue.self)
        guard AXValueGetType(value) == .cfRange else { return nil }
        var range = CFRange()
        return AXValueGetValue(value, .cfRange, &range) ? range : nil
    }

    private static func rect(_ name: String, _ element: AXUIElement) -> CGRect? {
        guard let raw = raw(name, element), CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }
        let value = unsafeBitCast(raw, to: AXValue.self)
        guard AXValueGetType(value) == .cgRect else { return nil }
        var rect = CGRect.zero
        return AXValueGetValue(value, .cgRect, &rect) ? rect : nil
    }

    private static func attributeNames(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        guard AXUIElementCopyAttributeNames(element, &names) == .success else { return [] }
        return names as? [String] ?? []
    }

    private static func actionNames(_ element: AXUIElement) -> [String] {
        var names: CFArray?
        guard AXUIElementCopyActionNames(element, &names) == .success else { return [] }
        return names as? [String] ?? []
    }
}
