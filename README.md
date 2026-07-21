# Scrollable

Scrollable is a native Apple Silicon macOS menu-bar app that adds synchronized
original sound and optional Force Touch haptics to vertical scrolling. It uses
public SwiftUI, AppKit, Core Graphics, AVFoundation, Core Audio, and
ServiceManagement APIs. All processing and preferences stay on the Mac.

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
