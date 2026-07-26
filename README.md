# Scrollable

Scrollable is a native Apple Silicon macOS menu-bar app that adds synchronized
original sound and optional Force Touch haptics to vertical scrolling. It uses
public SwiftUI, AppKit, Core Graphics, AVFoundation, Core Audio, and
ServiceManagement APIs. All processing and preferences stay on the Mac.
Input Monitoring observes scroll gestures; Accessibility checks only whether
the area under the pointer moved, keeping static regions and reached boundaries
quiet without reading text or screen contents.

## Build and test

    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    xcodebuild test -project Scrollable.xcodeproj -scheme Scrollable \
      -destination 'platform=macOS,arch=arm64'
    xcodebuild -project Scrollable.xcodeproj -scheme Scrollable \
      -configuration Release -destination 'platform=macOS,arch=arm64' build

The checked-in project uses an ad-hoc identity for local builds. For a public
release, supply a Developer ID Application identity to Tools/build-release.sh;
notarization credentials are read from environment variables and are never
stored in the repository.

See Documentation/PRIVACY.md, Documentation/INSTALL.md,
Documentation/SOUND_PROVENANCE.md, and Documentation/CLEAN_USER_TEST.md.

Development builds accept --event-source appkit or --event-source coregraphics
to compare the two passive monitoring implementations without changing saved
preferences.

UI verification can force a process-local appearance without changing the
Mac's system setting:

    /path/to/Scrollable.app/Contents/MacOS/Scrollable \
      --transient-settings --appearance dark

## Diagnostic verification

The mixed-scroll stress harness exercises the normalization and detent path at
an intentionally demanding 240 events per second. It samples its own resident
memory and fails if the post-warm-up range exceeds 4 MiB:

    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
    xcrun swiftc Scrollable/ScrollEventSource.swift \
      Scrollable/InputNormalizer.swift Scrollable/DetentScheduler.swift \
      Tools/MixedScrollStress.swift -o /tmp/scrollable-mixed-stress
    /tmp/scrollable-mixed-stress

The accessibility audit uses public macOS accessibility APIs to inspect and
activate the onboarding and Settings UI. `--transient-settings` selects an
in-memory settings store, so this audit does not read or write Scrollable's
saved preferences:

    xcrun swiftc -swift-version 6 -parse-as-library \
      Tools/AccessibilityAudit.swift -o /tmp/scrollable-accessibility-audit
    /tmp/scrollable-accessibility-audit \
      /path/to/DerivedData/Build/Products/Debug/Scrollable.app

The audit runner itself must be allowed under Accessibility in Privacy &
Security. Hardware, permission-lifecycle, VoiceOver, audio-device, sleep/wake,
and clean-Mac release checks remain manual; see
Documentation/CLEAN_USER_TEST.md.
