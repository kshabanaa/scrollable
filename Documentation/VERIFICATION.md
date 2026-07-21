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

- XCTest: 17 tests executed with 0 failures, including both event-source
  lifecycle checks and launch-at-login status/failure paths.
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
- Accessibility structure: a public-API AX audit exposed 212 onboarding nodes
  and 257 Settings nodes, activated **Not Now** through `AXPress`, found all
  required controls/text, and confirmed labels and actions for 18 interactive
  controls. The run used the preference-free `--transient-settings` mode.
- Mixed-scroll stress: the production input normalizer and detent scheduler ran
  for 1,800 seconds at up to 240 synthetic events/second across trackpad,
  mouse, momentum, direction reversal, horizontal-ignore, and gesture-end
  cases. It processed 341,604 events and 37,737 bounded emissions; post-warm-up
  RSS varied by 458,752 bytes against a 4 MiB failure limit, with no increasing
  trend. Audio-device and haptic hardware testing remains a separate manual
  gate.

## Unverified external/manual gates

- Fresh-user permission grant/deny/revoke/re-grant, update, and relocation
- Cross-application behavior in the full Safari/Chrome/Electron/Finder/Preview/
  Xcode matrix
- Force Touch, mouse, high-resolution wheel, external Magic Trackpad, multiple
  displays, and macOS 14/15 hardware
- Built-in/headphone/Bluetooth comfort and acoustic-onset testing
- Sleep/wake, logout/login, and active energy profiling
- Live VoiceOver/keyboard/appearance QA (automated AX structure and activation
  pass, but assistive-technology and appearance checks remain manual)
- Developer ID signing, Apple notarization, stapling, and clean-Mac Gatekeeper

The clean-user and hardening checklists define the evidence required before
these items can be checked.
