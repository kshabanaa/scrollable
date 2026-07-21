# Release verification status

Scrollable 1.0.0 is locally buildable, testable, archivable, and packageable.
The repository intentionally contains no certificate, private key, Apple ID,
app-specific password, provisioning profile, or notarization ticket.

## Local release candidate

- Bundle identifier: com.shabana.Scrollable
- Minimum OS: macOS 14.0
- Architecture: arm64 only
- Language mode: Swift 6
- Hardened runtime: enabled and verified in the local ad-hoc signature
- Distribution artifact: ZIP with SHA-256 sidecar
- Automated update framework: none
- Networking: none

## Public release blockers

A public 1.0 cannot be called complete until a Developer ID Application
identity and Apple notarization credentials are supplied outside the
repository, the archive is notarized and stapled, Gatekeeper accepts it on a
clean supported Mac, and the manual hardware/application matrix passes.

Run Tools/build-release.sh with DEVELOPER_ID_APPLICATION, APPLE_ID,
APPLE_TEAM_ID, and APP_SPECIFIC_PASSWORD set in the environment. The script
archives, signs, submits, staples, reassesses, packages, and hashes the app.
