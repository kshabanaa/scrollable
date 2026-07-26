# Scrollable

**Feel every scroll.**

Scrollable is a native macOS menu-bar utility that adds a short, tactile sound
and optional Force Touch feedback to vertical scrolling. It is built in Swift,
uses public Apple APIs, and keeps all processing on your Mac.

> A quiet layer of texture for your trackpad or mouse — without accounts,
> analytics, networking, or scroll history.

## Highlights

| | |
| --- | --- |
| **Seven original sound profiles** | Linen, Timber, Glasswork, Relay, Pebble, Paperfold, and Orbit. |
| **Sound, haptics, or both** | Sound works on every supported Mac; haptics use a Force Touch trackpad when available. |
| **Velocity-aware feedback** | Slow scrolls stay distinct, while fast gestures remain bounded and responsive. |
| **Smart target filtering** | Accessibility validation suppresses feedback over static areas and reached scroll boundaries when macOS exposes the necessary information. |
| **Private by design** | Scrollable never reads keystrokes, text, URLs, documents, screenshots, or browsing history. |

## Download

Scrollable is built for **Apple Silicon** Macs running **macOS 14 Sonoma or
later**. Download the latest `Scrollable.dmg` from the
[Releases page](../../releases).

Current local packages are developer builds until the project is signed with a
Developer ID certificate and notarized by Apple. A notarized public release is
the required final distribution path.

## Install

1. Open `Scrollable.dmg`.
2. Drag **Scrollable.app** to **Applications**.
3. Open Scrollable from Applications or Spotlight.
4. Turn on **Enable Scrollable**.
5. Allow Scrollable in **System Settings → Privacy & Security → Input
   Monitoring** and **Accessibility**.

The menu-bar panel provides the everyday controls. Open **Settings…** for sound
selection, volume, detent density, login launch, exclusions, privacy, and
diagnostics.

## Privacy

Scrollable observes only the information needed to time feedback:

- vertical scroll distance and direction
- timing, device kind, and momentum state
- accessibility role, geometry, enabled state, and numeric scroll range
- short-lived in-memory signatures used to verify movement

It does **not** collect, store, or transmit text, URLs, document names, screen
contents, scroll history, accounts, analytics, or advertising identifiers.

Read the full [privacy policy](Documentation/PRIVACY.md).

## Build from source

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
xcodebuild test -project Scrollable.xcodeproj -scheme Scrollable \
  -destination 'platform=macOS,arch=arm64'
xcodebuild build -project Scrollable.xcodeproj -scheme Scrollable \
  -configuration Release -destination 'platform=macOS,arch=arm64'
```

To create a local DMG:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  Tools/build-release.sh
```

The artifact is written to `dist/Scrollable.dmg` with a SHA-256 sidecar. The
checked-in configuration uses ad-hoc signing for local development. Supplying a
Developer ID identity and notarization credentials produces the release-ready
path described in [release verification](Documentation/RELEASE_VERIFICATION.md).

## Status

Scrollable is an Apple Silicon release candidate. The core app, settings,
original assets, automated tests, and local packaging are ready. Public release
still requires a stable Developer ID signature, Apple notarization, and final
clean-Mac verification.

## Documentation

- [Install, update, and uninstall](Documentation/INSTALL.md)
- [Privacy policy](Documentation/PRIVACY.md)
- [Sound provenance](Documentation/SOUND_PROVENANCE.md)
- [Clean-Mac verification checklist](Documentation/CLEAN_USER_TEST.md)
- [Release verification](Documentation/RELEASE_VERIFICATION.md)
