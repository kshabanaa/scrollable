# Verification log

This file records reproducible evidence for completed checklist items. Build
products and machine-specific diagnostic output remain outside the repository.

## Environment

- Architecture: arm64
- Build host: macOS 26.3.1
- Xcode: 26.6 (17F113)
- Swift: 6.3.3
- Minimum deployment target: macOS 14.0

## Phase 0

- Debug build: succeeded, thin arm64 Mach-O, ad-hoc signed.
- Release build: succeeded, thin arm64 Mach-O, ad-hoc signed.
- Hardened runtime: verified after signing; CodeDirectory flags include
  adhoc,runtime for both configurations.
- Gatekeeper: correctly rejects the local Release app because it is not signed
  with a Developer ID certificate and is not notarized.
- Restored pure checks: ScrollCadenceTests, ScrollTargetDecisionTests, and
  TemporalMotionTrackerTests all passed.
- Idle sample after five seconds: 0.0% CPU, 11 threads, approximately 48 MB
  reported by top (121,184 KB RSS reported by ps).
- Prepared AVAudioPlayer play-call overhead using the archived engine shape:
  median 10.829 ms, p95 21.936 ms over 50 calls. This measures call acceptance,
  not acoustic onset.
- Permission behavior: launch with permission absent performs preflight only,
  leaves the listener stopped, and does not poll. Grant/deny/revoke behavior
  remains a manual clean-user Phase 1 gate.

## Final automated verification

- XCTest: 22 tests executed with 0 failures, including event-source lifecycle,
  target-boundary decisions, high-speed cadence, and launch-at-login
  status/failure paths.
- Debug: clean arm64 Swift 6 build succeeded with macOS 14 deployment target.
- Release: optimized archive succeeded; packaged executable is thin arm64.
- Bundle: com.shabana.Scrollable, version 1.0.0, LSUIElement enabled.
- Resources: AppIcon.icns plus 21 validated original WAV files (seven presets,
  three variations each).
- Signature: strict deep verification passed; local CodeDirectory flags are
  adhoc,runtime. TeamIdentifier is intentionally absent.
- Package: dist/Scrollable-1.0.0.zip and SHA-256 file created; checksum
  145661a240952806d4ffcf3089c772c231279a5fc312ffee60f19ed29f8d3b31.
- Gatekeeper: local package is correctly rejected because no Developer ID
  identity/notarization ticket is available.
- Shipping executable: no HTTP(S) URL strings, no TCP/UDP sockets after launch,
  and no linked networking framework.
- Final idle sample after five seconds: 0.0% CPU, 10 threads, approximately
  23 MB reported by top (87,824 KB RSS reported by ps).
- Rate-capped prepared 21-asset pool: play-call median 11.018 ms, p95
  21.467 ms, max 57.692 ms over 100 calls. These values measure API call
  acceptance rather than acoustic onset.
- Xcode static analysis: succeeded. Reported warnings are limited to Xcode's
  signed XCTest injection libraries and empty App Intents metadata.
- Launch at Login: `SMAppService.Status` mapping, the approval-required state,
  and registration-failure messaging passed injected tests without changing
  the host's Login Items.
- Accessibility structure: public-API AX audits of Debug and Release activated
  **Not Now** through `AXPress`, found all required controls/text, and confirmed
  labels and actions for every interactive control. The runs used the
  preference-free `--transient-settings` mode.
- Mixed-scroll stress: the production input normalizer and detent scheduler ran
  for 1,800 seconds at up to 240 synthetic events/second across trackpad,
  mouse, momentum, direction reversal, horizontal-ignore, and gesture-end
  cases. It processed 341,604 events and 37,737 bounded emissions; post-warm-up
  RSS varied by 458,752 bytes against a 4 MiB failure limit, with no increasing
  trend. Audio-device and haptic hardware testing remains a separate manual
  gate.

## UI polish verification — July 23, 2026

- Onboarding, Settings, and the real menu-bar panel were visually inspected at
  their production sizes. Hierarchy, spacing, text wrapping, selection states,
  status messaging, and adaptive colors were clear with no clipped controls.
- Onboarding and Settings were exercised in both light and dark appearances.
  The process-local `--appearance` override used for dark-mode QA does not
  change system or persisted app preferences.
- The large window now uses a public `NSVisualEffectView` behind a transparent
  title bar and window, with material-backed cards. It picks up color from the
  desktop like the menu-bar panel while retaining contrast in both appearances.
  macOS Reduce Transparency automatically restores an opaque background.
- Settings state changes were exercised for enable/disable, all three feedback
  modes, Diagnostics disclosure, scrolling, and live listener feedback.
- The menu-bar extra was opened through its real accessibility status item.
  Its mode, preset, sliders, pause, launch-at-login, Settings, and Quit controls
  were exposed with labels and actions; Preview was activated successfully.
- Final Debug and optimized Release accessibility runs both passed. The
  Release audit exposed 203 onboarding nodes, 249 Settings nodes, and 23
  interactive controls; every non-system control exposed a title/value label
  and at least one accessibility action.
- No custom animation is present, so the polished UI does not bypass the
  system's reduced-motion preference.
- Final-source verification: 17 XCTest cases passed with zero failures, static
  analysis succeeded, clean Debug test/build output succeeded, and the
  optimized Release arm64 build passed strict deep signature verification with
  all 21 expected WAV resources.

## App icon verification — July 25, 2026

- The final original icon uses a tapered white S-shaped motion ribbon with
  three tactile grooves on a restrained indigo-to-cyan frosted squircle. It
  contains no text, copied marks, device artwork, or archived branding.
- The icon was inspected at 1024, 64, 32, and 16 points. Its silhouette remains
  recognizable at menu-bar and Finder sizes, and all three grooves remain
  legible at 64 points.
- The transparent outer matte was regenerated with edge contraction, feathering,
  and color despill; the packaged 1024-pixel representation has an alpha channel
  and no visible chroma fringe.
- `AppIcon-v4.icns` contains the complete macOS icon size set and is selected by
  `CFBundleIconFile`. Applications-grid comparison showed that a 90% canvas fill
  still appeared undersized, so the approved artwork now uses a nearly
  full-bleed squircle matching standard macOS application icons. Prior icon
  files remain in source for rollback but are not copied into the app bundle.
- The icon-integrated Debug test run executed 17 XCTest cases with zero failures.
  The optimized Release build succeeded and passed thin-arm64 and strict
  deep-signature checks.
- The menu-bar item uses a dedicated 36-pixel Retina template extracted from
  the approved S ribbon. AppKit renders it white on dark menu bars and black on
  light menu bars at 18 points, matching native status items while retaining
  its dynamic accessibility status label.

## Scroll-target filtering — July 25, 2026

- Candidate detents now pass through `ScrollTargetDetector` before sound or
  haptics are delivered. Accessibility work runs on a bounded serial queue;
  overlapping checks are coalesced into one latest pending candidate rather
  than building an unbounded queue on the listen-only event callback.
- Known scrollbar ranges reject upward input at the minimum, downward input at
  the maximum, disabled controls, and unusable range metadata. Scroll areas
  without ranges, web areas, and group-only Electron hierarchies require
  short-lived layout movement before feedback is accepted.
- Input Monitoring and Accessibility are both required. The onboarding,
  recovery UI, privacy policy, install guide, and clean-user checklist explain
  the distinct purpose of each permission.
- Final-source Debug XCTest executed 22 cases with zero failures, including
  three target-decision cases and a high-speed audio-starvation regression.
  The optimized arm64 Release build succeeded.
- Live static-area, boundary, nested-scroll, and cross-application behavior
  remains a user/hardware permission gate in the test matrix.

## Unverified external/manual gates

- Fresh-user permission grant/deny/revoke/re-grant, update, and relocation
- Cross-application behavior in the full Safari/Chrome/Electron/Finder/Preview/
  Xcode matrix
- Force Touch, mouse, high-resolution wheel, external Magic Trackpad, multiple
  displays, and macOS 14/15 hardware
- Built-in/headphone/Bluetooth comfort and acoustic-onset testing
- Sleep/wake, logout/login, and active energy profiling
- Live VoiceOver and a full keyboard-only walkthrough (automated AX structure
  and activation pass, and light/dark appearance checks are complete)
- Developer ID signing, Apple notarization, stapling, and clean-Mac Gatekeeper

The clean-user and hardening checklists define the evidence required before
these items can be checked.
