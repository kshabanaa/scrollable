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

- XCTest: 14 tests executed with 0 failures, including both event-source
  lifecycle checks.
- Debug: clean arm64 Swift 6 build succeeded with macOS 14 deployment target.
- Release: optimized archive succeeded; packaged executable is thin arm64.
- Bundle: com.shabana.Scrollable, version 1.0.0, LSUIElement enabled.
- Resources: AppIcon.icns plus 21 validated original WAV files (seven presets,
  three variations each).
- Signature: strict deep verification passed; local CodeDirectory flags are
  adhoc,runtime. TeamIdentifier is intentionally absent.
- Package: dist/Scrollable-1.0.0.zip and SHA-256 file created; checksum
  7882ad2e6d273fcff640b1a18bf606fa8f6953a22bcfb37043bbc2a33f499488.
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

## Unverified external/manual gates

- Fresh-user permission grant/deny/revoke/re-grant, update, and relocation
- Cross-application behavior in the full Safari/Chrome/Electron/Finder/Preview/
  Xcode matrix
- Force Touch, mouse, high-resolution wheel, external Magic Trackpad, multiple
  displays, and macOS 14/15 hardware
- Built-in/headphone/Bluetooth comfort and acoustic-onset testing
- Thirty-minute stress, sleep/wake, logout/login, and energy profiling
- Live VoiceOver/keyboard/appearance QA (the UI capture service failed)
- Developer ID signing, Apple notarization, stapling, and clean-Mac Gatekeeper

The clean-user and hardening checklists define the evidence required before
these items can be checked.
