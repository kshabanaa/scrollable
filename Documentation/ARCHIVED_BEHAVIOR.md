# Scrollable

Scrollable is a free, native macOS app that adds a short sound and optional
trackpad haptic feedback while you scroll. It runs entirely on the Mac and is
designed for Apple Silicon, including the M1 MacBook Pro.

## Requirements

- macOS 15 Sequoia or newer
- Xcode 16 or newer
- A trackpad for haptic feedback (sound also works with a mouse)

## Build and run

1. Open `Scrollable.xcodeproj` in Xcode.
2. Select the **Scrollable** scheme and **My Mac** destination.
3. Press **Run**.
4. In Scrollable, click **Grant Access**.
5. Enable Scrollable in **System Settings → Privacy & Security → Input
   Monitoring** and **Accessibility**.
6. Return to Scrollable. The listener restarts automatically when the app
   becomes active.

The project uses the local `Scrollable Local Development` certificate so macOS
recognizes rebuilt copies as the same app and preserves their privacy settings.
That certificate is only for development on this Mac; public distribution still
requires Apple signing and notarization.

## Current features

- System-wide mouse-wheel and trackpad scroll feedback
- The bundled 0.5-second custom WAV plus six local macOS sound profiles
- Prepared audio-player pools and a strict rate limit to prevent click storms
- Optional trackpad haptics, true mute, volume, and feedback-density controls
- Smart filtering for static areas and scroll boundaries
- Automatic permission and event-listener recovery
- Menu-bar controls and optional launch at login

## Privacy

Scrollable observes scroll events and, when smart filtering is enabled, briefly
checks the accessibility role and geometry beneath the pointer. It does not read
keystrokes, capture screens, save pointer locations or accessibility data, or
connect to the network. Disable **Only respond to scrollable areas** if you do
not want to grant Accessibility access.

## Developer checks

Run the pure scroll-cadence tests with:

```sh
swiftc Scrollable/ScrollCadence.swift Tools/ScrollCadenceTests.swift \
  -o /tmp/scrollable-cadence-tests
/tmp/scrollable-cadence-tests

swiftc Scrollable/ScrollTargetDetector.swift \
  Scrollable/TemporalMotionTracker.swift \
  Tools/ScrollTargetDecisionTests.swift \
  -o /tmp/scrollable-target-tests
/tmp/scrollable-target-tests

swiftc Scrollable/TemporalMotionTracker.swift \
  Tools/TemporalMotionTrackerTests.swift \
  -o /tmp/scrollable-motion-tests
/tmp/scrollable-motion-tests
```

`Tools/ScrollTargetProbe.swift`, `Tools/scroll-test.html`, and
`Tools/static-test.html` are manual diagnostics for browser filtering.
`Tools/ScrollTargetLiveProbe.swift` checks Chromium/Electron scrolling and
boundaries against a running application.
