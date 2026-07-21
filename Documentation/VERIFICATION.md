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
