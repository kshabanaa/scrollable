# Restored prototype baseline

Recorded July 21, 2026 on an Apple Silicon Mac running macOS 26.3.1 with
Xcode 26.6 and Swift 6.3.3.

## Safe restoration differences

- User-specific Xcode state, generated builds, installed app copies, signing
  configuration/backups, preferences, and privacy state were not restored.
- The archived scroll-click-0.5s.wav was not restored because the archive
  contains no authorship or license record for it.
- The project uses the stable app.scrollable.Scrollable bundle identifier,
  targets arm64 and macOS 14+, and uses local ad-hoc signing until a Developer
  ID Application identity is supplied.
- Smart Accessibility filtering began as prototype behavior at this baseline.
  Later user testing made it required because input-only feedback continued over
  static regions and reached boundaries.

## Verification

The baseline commands and measurements are recorded in
Documentation/VERIFICATION.md. Hardware- and privacy-panel-dependent behavior
is documented as a manual gate instead of being inferred from compilation.
