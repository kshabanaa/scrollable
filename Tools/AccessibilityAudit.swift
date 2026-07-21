import AppKit
import ApplicationServices
import Darwin
import Foundation

struct ElementRecord {
    let element: AXUIElement
    let role: String
    let subrole: String
    let title: String
    let label: String
    let relatedTitle: String
    let value: String
    let actions: [String]

    var searchableText: String {
        [role, subrole, title, label, relatedTitle, value]
            .joined(separator: " ")
    }
}

func attribute(
    _ name: CFString,
    from element: AXUIElement
) -> CFTypeRef? {
    var value: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, name, &value) == .success
    else { return nil }
    return value
}

func stringAttribute(
    _ name: CFString,
    from element: AXUIElement
) -> String {
    attribute(name, from: element) as? String ?? ""
}

func actionNames(from element: AXUIElement) -> [String] {
    var names: CFArray?
    guard AXUIElementCopyActionNames(element, &names) == .success else {
        return []
    }
    return names as? [String] ?? []
}

func records(from application: AXUIElement) -> [ElementRecord] {
    var output: [ElementRecord] = []
    var visited: [AXUIElement] = []

    func visit(_ element: AXUIElement, depth: Int) {
        guard depth < 40, output.count < 2_000 else { return }
        guard !visited.contains(where: { CFEqual($0, element) }) else {
            return
        }
        visited.append(element)
        output.append(ElementRecord(
            element: element,
            role: stringAttribute(kAXRoleAttribute as CFString, from: element),
            subrole: stringAttribute(
                kAXSubroleAttribute as CFString,
                from: element
            ),
            title: stringAttribute(kAXTitleAttribute as CFString, from: element),
            label: stringAttribute(
                kAXDescriptionAttribute as CFString,
                from: element
            ),
            relatedTitle: relatedTitle(from: element),
            value: stringAttribute(kAXValueAttribute as CFString, from: element),
            actions: actionNames(from: element)
        ))
        guard let children = attribute(
            kAXChildrenAttribute as CFString,
            from: element
        ) as? [AXUIElement] else { return }
        for child in children {
            visit(child, depth: depth + 1)
        }
    }

    visit(application, depth: 0)
    if let windows = attribute(
        kAXWindowsAttribute as CFString,
        from: application
    ) as? [AXUIElement] {
        for window in windows {
            visit(window, depth: 0)
        }
    }
    for name in [kAXMainWindowAttribute, kAXFocusedWindowAttribute] {
        if let raw = attribute(name as CFString, from: application),
           CFGetTypeID(raw) == AXUIElementGetTypeID() {
            visit(unsafeDowncast(raw, to: AXUIElement.self), depth: 0)
        }
    }

    // Some LSUIElement applications expose their visible window through
    // hit-testing even when AXWindows is empty. Use public WindowServer
    // geometry to locate that accessibility subtree.
    var processID: pid_t = 0
    AXUIElementGetPid(application, &processID)
    let windowRows = CGWindowListCopyWindowInfo(
        [.optionAll],
        kCGNullWindowID
    ) as? [[String: Any]] ?? []
    for row in windowRows {
        guard row[kCGWindowOwnerPID as String] as? pid_t == processID,
              row[kCGWindowLayer as String] as? Int == 0,
              let bounds = row[kCGWindowBounds as String] as? NSDictionary,
              let frame = CGRect(
                dictionaryRepresentation: bounds as CFDictionary
              )
        else { continue }
        var hitElement: AXUIElement?
        let hitError = AXUIElementCopyElementAtPosition(
            AXUIElementCreateSystemWide(),
            Float(frame.midX),
            Float(frame.midY),
            &hitElement
        )
        guard hitError == .success, var current = hitElement else {
            continue
        }
        for _ in 0..<40 {
            if stringAttribute(
                kAXRoleAttribute as CFString,
                from: current
            ) == kAXWindowRole as String {
                visit(current, depth: 0)
                break
            }
            guard let parent = attribute(
                kAXParentAttribute as CFString,
                from: current
            ), CFGetTypeID(parent) == AXUIElementGetTypeID() else {
                visit(current, depth: 0)
                break
            }
            current = unsafeDowncast(parent, to: AXUIElement.self)
        }
    }
    return output
}

func relatedTitle(from element: AXUIElement) -> String {
    guard let raw = attribute(
        kAXTitleUIElementAttribute as CFString,
        from: element
    ), CFGetTypeID(raw) == AXUIElementGetTypeID() else { return "" }
    let titleElement = unsafeDowncast(raw, to: AXUIElement.self)
    return [
        stringAttribute(kAXTitleAttribute as CFString, from: titleElement),
        stringAttribute(kAXDescriptionAttribute as CFString, from: titleElement),
        stringAttribute(kAXValueAttribute as CFString, from: titleElement)
    ].first(where: { !$0.isEmpty }) ?? ""
}

func waitForRecords(
    application: AXUIElement,
    containing text: String,
    timeout: TimeInterval = 8
) -> [ElementRecord]? {
    let deadline = Date().addingTimeInterval(timeout)
    repeat {
        let snapshot = records(from: application)
        if snapshot.contains(where: {
            $0.searchableText.localizedCaseInsensitiveContains(text)
        }) {
            return snapshot
        }
        RunLoop.current.run(until: Date().addingTimeInterval(0.1))
    } while Date() < deadline
    return nil
}

struct AuditFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

func require(
    _ condition: @autoclosure () -> Bool,
    _ message: String
) throws {
    guard condition() else { throw AuditFailure(message: message) }
}

@main
struct AccessibilityAudit {
    @MainActor
    static func main() async {
        do {
            try await run()
        } catch {
            fputs(
                "AccessibilityAudit: \(error.localizedDescription)\n",
                stderr
            )
            exit(1)
        }
    }

    @MainActor
    private static func run() async throws {
        guard AXIsProcessTrusted() else {
            throw AuditFailure(message: "caller is not AX trusted")
        }
        guard CommandLine.arguments.count == 2 else {
            throw AuditFailure(
                message: "usage: AccessibilityAudit /path/to/Scrollable.app"
            )
        }

        let appURL = URL(fileURLWithPath: CommandLine.arguments[1])
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.arguments = ["--transient-settings"]
        configuration.activates = true
        let runningApplication = try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<NSRunningApplication, Error>) in
            NSWorkspace.shared.openApplication(
                at: appURL,
                configuration: configuration
            ) { application, error in
                if let application {
                    continuation.resume(returning: application)
                } else {
                    continuation.resume(
                        throwing: error ?? CocoaError(.executableNotLoadable)
                    )
                }
            }
        }
        defer {
            _ = Darwin.kill(runningApplication.processIdentifier, SIGTERM)
            usleep(200_000)
            if !runningApplication.isTerminated {
                _ = Darwin.kill(runningApplication.processIdentifier, SIGKILL)
            }
        }

        let application = AXUIElementCreateApplication(
            runningApplication.processIdentifier
        )
        _ = AXUIElementSetAttributeValue(
            application,
            "AXEnhancedUserInterface" as CFString,
            kCFBooleanTrue
        )
        guard let onboarding = waitForRecords(
            application: application,
            containing: "Make scrolling feel tactile"
        ) else {
            throw AuditFailure(
                message: "external AX bridge did not expose onboarding"
            )
        }

        let notNow = onboarding.first {
            $0.role == kAXButtonRole as String &&
                $0.searchableText.contains("Not Now")
        }
        let enable = onboarding.first {
            $0.role == kAXButtonRole as String &&
                $0.searchableText.contains("Enable Scrollable")
        }
        try require(notNow != nil, "Not Now button is missing")
        try require(enable != nil, "Enable Scrollable button is missing")
        try require(
            notNow?.actions.contains(kAXPressAction as String) == true,
            "Not Now has no keyboard/press action"
        )
        try require(
            enable?.actions.contains(kAXPressAction as String) == true,
            "Enable Scrollable has no keyboard/press action"
        )
        for requiredText in [
            "Observed", "Never collected", "Always local",
            "Input Monitoring"
        ] {
            try require(
                onboarding.contains {
                    $0.searchableText.contains(requiredText)
                },
                "onboarding text missing: \(requiredText)"
            )
        }

        guard let notNow else {
            throw AuditFailure(message: "Not Now button is missing")
        }
        let pressResult = AXUIElementPerformAction(
            notNow.element,
            kAXPressAction as CFString
        )
        try require(pressResult == .success, "could not activate Not Now")

        guard let settings = waitForRecords(
            application: application,
            containing: "Reset All Settings"
        ) else {
            throw AuditFailure(message: "settings did not appear")
        }
        for requiredText in [
            "Enable Scrollable", "Feedback mode", "Sound preset",
            "Detent density", "Input Monitoring", "Launch Scrollable at login",
            "Excluded Applications", "Reset All Settings"
        ] {
            try require(
                settings.contains {
                    $0.searchableText.contains(requiredText)
                },
                "settings control missing: \(requiredText)"
            )
        }

        let interactiveRoles: Set<String> = [
            kAXButtonRole as String,
            kAXCheckBoxRole as String,
            kAXPopUpButtonRole as String,
            kAXSliderRole as String
        ]
        let interactive = settings.filter {
            interactiveRoles.contains($0.role)
        }
        let standardUnlabeledSubroles: Set<String> = [
            kAXCloseButtonSubrole as String,
            kAXMinimizeButtonSubrole as String,
            kAXZoomButtonSubrole as String,
            kAXFullScreenButtonSubrole as String,
            // AppKit exposes these virtual children beneath an AXSlider. The
            // parent slider carries the user-facing title and value.
            "AXIncrementArrow",
            "AXDecrementArrow",
            "AXIncrementPage",
            "AXDecrementPage"
        ]
        let unlabeled = interactive.filter {
            !standardUnlabeledSubroles.contains($0.subrole) &&
                $0.title.isEmpty &&
                $0.label.isEmpty &&
                $0.relatedTitle.isEmpty &&
                $0.value.isEmpty
        }
        try require(
            unlabeled.isEmpty,
            "\(unlabeled.count) interactive controls lack title/value labels"
        )
        try require(
            interactive.allSatisfy { !$0.actions.isEmpty },
            "an interactive control exposes no accessibility action"
        )

        print(
            "AccessibilityAudit: passed " +
            "(onboarding=\(onboarding.count) nodes, " +
            "settings=\(settings.count) nodes, " +
            "interactive=\(interactive.count))"
        )
    }
}
