# Scrollable — macOS scroll-feedback app plan

**Status:** Release candidate; external verification pending
**Prepared:** July 21, 2026  
**Primary target:** Apple Silicon (M1 or newer), macOS 14 Sonoma or newer

## 1. Executive decision

Yes, this app is feasible with public macOS APIs.

The intended reference appears to be **Snick**, a small menu-bar app that turns
scrolling into velocity-aware mechanical sounds and Force Touch trackpad
haptics. Our product will reproduce the general interaction, but it will use
original code, branding, and sound assets.

The recommended implementation path is to **restore and refactor the existing
Scrollable prototype** preserved at `../scrollable_archive`, not start from
zero. That archive already contains a native Swift app with global scroll
monitoring, sound, haptics, permissions, settings, launch-at-login support, and
tests. Only source, project files, tests, and verified original assets should be
restored. Generated builds and private signing backups must remain out of the
new project.

There was no Apple product named “M1 Mac Pro.” This plan assumes an **M1
MacBook Pro or M1 MacBook Air**. Sound works on any Mac; haptic feedback needs a
Force Touch trackpad. An M1 Mac mini or another desktop Mac will need a
compatible Magic Trackpad for haptics.

## 2. What research confirmed

Snick's public product description establishes the reference experience:

- A menu-bar-only macOS utility
- Seven mechanical-style sound profiles
- A volume control and haptics toggle
- Velocity-aware spacing between feedback detents
- System-wide scroll observation
- Local processing of scroll data
- macOS 14 or newer
- Force Touch hardware required only for haptics
- Direct download, notarization, and optional Sparkle updates

The core behavior is technically proven with public APIs. Apple's AppKit APIs
provide global event observation and Force Touch feedback, and the open-source
Purrl project demonstrates the basic distance-accumulator approach in Swift.

## 3. Product definition

### Product promise

Scrollable makes a Mac trackpad or mouse feel more tactile by producing a
short, synchronized sound and optional haptic detent while the user scrolls.
It lives quietly in the menu bar and works locally without an account.

### Product principles

- Native, fast, and energy efficient
- Useful within one minute of installation
- Local-first and private by default
- No screen capture, keystroke capture, content inspection, or scroll history
- No analytics, ads, or account for the personal/MVP edition
- Public Apple APIs only; no private frameworks or kernel extensions
- Original identity and original or clearly licensed audio
- Graceful sound-only behavior when haptic hardware is unavailable

### MVP scope

The first usable release will include:

- Menu-bar app with no required main window
- Master enabled/disabled control
- Global vertical scroll detection
- Sound feedback with three polished original presets
- Optional Force Touch haptic feedback
- Volume control
- Detent density control
- Conservative fast-scroll rate limiting
- Permission status, explanation, and recovery flow
- Launch at login
- Local preference persistence
- Sound-only fallback for a mouse or unsupported trackpad
- Quit and reset-settings actions

### Version 1.0 scope

Version 1.0 expands the MVP to:

- Seven original sound presets with two or three variations each
- Separate default tuning for continuous trackpad and discrete mouse input
- Haptic-only mode
- Pause for 15 minutes, one hour, or until tomorrow
- Per-application exclusions
- Clear hardware-compatibility status
- Signed and notarized direct-download build
- DMG or ZIP distribution and release documentation
- Automated update support only if the app will be distributed beyond one Mac

### Explicit non-goals for the first release

- Copying Snick's sounds, names, visuals, binary behavior, or proprietary code
- Custom haptic waveforms; public AppKit exposes only supported feedback patterns
- Screen recording or identifying the content being scrolled
- Cloud sync, accounts, payments, licensing, or analytics
- Mac App Store distribution before its sandbox/input-monitoring feasibility is
  separately validated
- Intel support until the Apple Silicon release is stable

## 4. Existing project recovery plan

The archived prototype is useful, but it is not a clean release source tree.

### Restore

- [x] Copy `Scrollable/`, `Scrollable.xcodeproj/`, `Tools/`, and relevant docs
  from `../scrollable_archive` into this active folder.
- [x] Copy only audio whose origin and license are documented.
- [x] Preserve the archive unchanged as a recovery snapshot.
- [x] Initialize Git before making behavioral changes.
- [x] Add a macOS/Xcode `.gitignore` covering DerivedData, archives, local build
  products, user schemes, signing material, and `.DS_Store`.
- [x] Confirm no secrets, certificates, private keys, absolute user paths, or
  old signing configuration enter source control.

### Do not restore

- `build/` and DerivedData
- Installed `.app` copies
- `build/Signing/` or any private certificate/key backup
- Cleared privacy databases, preferences, or machine-specific state
- Old generated logs unless one is needed to document a reproducible defect

### Baseline cleanup

- [x] Replace `com.local.Scrollable` with a stable owned bundle identifier.
- [ ] Configure automatic Apple Development signing for development, or create
  a new stable local identity for personal builds.
- [x] Keep the hardened runtime enabled.
- [x] Rebuild with the installed full Xcode application, not Command Line Tools
  alone.
- [x] Run the existing cadence, target-decision, and motion-tracker tests.
- [x] Record a baseline for CPU, memory, audio latency, and permission behavior.

## 5. Recommended technical architecture

Use **Swift 6, SwiftUI, and AppKit**. Keep the feedback path native and avoid
Electron because this app must be low-latency, low-power, and deeply integrated
with macOS input and haptic APIs.

```text
Global scroll event
        |
        v
ScrollEventSource (listen-only)
        |
        v
InputNormalizer
  - trackpad vs mouse
  - signed distance
  - direction and momentum
        |
        v
DetentScheduler
  - distance accumulator
  - density threshold
  - velocity adaptation
  - rate limit / burst cap
        |
        +------------------+
        |                  |
        v                  v
AudioFeedbackEngine   HapticFeedbackEngine
        |                  |
        +--------+---------+
                 v
          Diagnostics only
       (counts and timing; no history)
```

### Components

| Component | Responsibility |
|---|---|
| `AppModel` | Single observable source of runtime state |
| `SettingsStore` | Typed `UserDefaults` persistence and migrations |
| `PermissionCoordinator` | Explain, request, re-check, and recover permissions |
| `ScrollEventSource` | Protocol for a listen-only global scroll event stream |
| `CGEventTapSource` | Preserve the archive's proven Core Graphics implementation |
| `NSEventSource` | Feasibility alternative matching Snick/Purrl's approach |
| `InputNormalizer` | Convert precise trackpad and line-based mouse events to common units |
| `DetentScheduler` | Pure/testable distance, direction, velocity, and rate model |
| `AudioFeedbackEngine` | Preload and play bounded overlapping transient sounds |
| `HapticFeedbackEngine` | Call `NSHapticFeedbackManager` safely and rate-limit pulses |
| `MenuBarView` | Quick controls, status, pause, settings, and quit |
| `LaunchAtLoginService` | Wrap `SMAppService` registration and status |
| `UpdateService` | Optional Sparkle integration after the personal MVP |

### Event-source feasibility gate

Do not commit the product to a permission model based only on documentation.
During the first engineering spike, test both approaches on a fresh macOS user:

1. The archive's listen-only `CGEventTap`, which normally maps to Input
   Monitoring.
2. `NSEvent` global/local `.scrollWheel` monitors, which matches the public
   approach described by Snick and Purrl and may use Accessibility permission.

Choose the source that reliably covers Safari, Finder, Chromium/Electron apps,
PDFs, trackpad momentum, and mouse wheels. Keep the second implementation behind
`ScrollEventSource` as a diagnostic fallback until the release candidate is
stable.

User testing confirmed that false detents over static regions and at scroll
boundaries are a meaningful product problem. Accessibility-based target
validation is therefore **on by default** and requires a second, clearly
explained permission. Queries are serialized off the event callback and limited
to roles, geometry, scroll ranges, and short-lived movement signatures; they
must never read text or screen content.

### Detent algorithm

The algorithm must operate on distance, not raw event count:

```text
on scroll(event):
    normalized = normalize(event)

    if normalized.direction changed:
        accumulatedDistance = 0

    accumulatedDistance += abs(normalized.distance)
    threshold = thresholdFor(density, inputDevice, velocity)

    while accumulatedDistance >= threshold and burstBudget remains:
        if minimumInterval has elapsed:
            emit sound and optional haptic
        accumulatedDistance -= threshold
```

Required safeguards:

- Reset or damp the accumulator when direction changes.
- Distinguish continuous/precise trackpad input from mouse-wheel input.
- Treat momentum as part of the same gesture, but use a stricter burst cap.
- Use a monotonic clock.
- Bound work per input event; never create an unbounded callback loop.
- Cap audio and haptic rates independently because comfortable limits differ.
- Drop feedback rather than queue it when the system cannot keep up.
- Never block the event callback with file I/O, network I/O, or AX queries.

### Audio approach

Keep the existing prepared `AVAudioPlayer` pool for the first restored build.
Profile it before rewriting it. If audible latency, clipping, or dropped rapid
detents remains, move to a prewarmed `AVAudioEngine` with decoded in-memory
buffers and a bounded pool of `AVAudioPlayerNode` instances.

Release audio requirements:

- Short transient samples, generally 15–60 ms
- Two or three subtle variations per preset to avoid repetition
- Preloaded before monitoring starts
- Bounded polyphony and conservative default volume
- No disk access from the scroll callback
- No reliance on `/System/Library/Sounds` for final presets
- Provenance/license record for every bundled asset
- Reinitialize cleanly after headphones, speakers, or sample rate changes

### Haptic approach

Use `NSHapticFeedbackManager.defaultPerformer` and the public generic feedback
pattern. Haptics must be optional, rate-limited, triggered only from a user's
scroll action, and silently skipped when compatible hardware is absent. Apple
warns against excessive or unnecessary haptic feedback, so comfort testing is
a release requirement, not just a polish task.

## 6. Menu-bar experience

### First launch

1. Explain in one short screen what Scrollable does.
2. State exactly which scroll values are observed and what is never collected.
3. Ask for Input Monitoring and Accessibility only when the user selects
   **Enable Scrollable**, and explain why each is needed.
4. Deep-link to the correct Privacy & Security panel.
5. Detect the granted state when the app becomes active again.
6. Play a preview and show “Ready” without requiring a restart when possible.

### Menu contents

- Status: Ready, Permission Needed, Paused, or Unsupported Haptics
- Enabled toggle
- Sound preset picker
- Volume slider with mute
- Detent density slider: Sparse, Balanced, Dense
- Haptics toggle or unavailable explanation
- Preview button
- Pause submenu
- Launch at Login toggle
- Open Settings
- Quit Scrollable

Status must not be communicated by color alone. Every control needs a keyboard
path and VoiceOver label.

## 7. Privacy and security contract

Scrollable may observe only the values needed for timing feedback:

- Scroll distance/magnitude
- Direction
- Event timing
- Continuous trackpad vs discrete wheel classification
- Gesture/momentum phase when available
- Current pointer position for hit-testing
- Accessibility role, geometry, enabled state, and numeric scroll range
- Short-lived in-memory movement signatures used to confirm actual scrolling

The app must not collect, store, or transmit:

- Keystrokes
- Screen contents or screenshots
- Text, URLs, document names, or browsing history
- Pointer histories
- A log of what, where, or when the user scrolled
- Device identifiers or analytics in the MVP

Preferences remain local in `UserDefaults`. If Sparkle is added later, disclose
that update checks contact the release host and can reveal the IP address and
app version. Use HTTPS, signed update archives, and protected signing keys.

## 8. Distribution strategy

### Personal MVP

- Build locally with a stable signature so macOS privacy permissions survive
  ordinary rebuilds.
- Install in `/Applications` for realistic permission and launch-at-login tests.
- Do not reuse archived private signing keys unless their provenance and storage
  are deliberately reviewed.

### Public version 1.0

- Join/use the Apple Developer Program.
- Archive an optimized Release build.
- Sign with Developer ID Application and enable the hardened runtime.
- Notarize and staple the result.
- Package as a simple DMG or ZIP.
- Publish SHA-256 checksums and installation/privacy documentation.
- Add Sparkle only when ongoing external distribution justifies update
  infrastructure; sign updates with Sparkle's EdDSA mechanism.

Direct distribution is the recommended first release channel. Mac App Store
work is a later investigation because sandboxed global event monitoring and
the permission story need a dedicated review proof-of-concept.

## 9. Implementation milestones

Effort estimates are focused development time, not calendar promises.

| Phase | Deliverable | Estimate | Exit gate |
|---|---|---:|---|
| 0. Safe restoration | Clean, buildable Git working tree | 0.5–1 day | Existing tests pass; no secrets/build artifacts |
| 1. Permission spike | One reliable event source and onboarding choice | 1 day | Fresh-user test passes in target apps |
| 2. Feedback MVP | Stable sound + optional haptics | 1–2 days | Slow, fast, momentum, and mouse tests feel correct |
| 3. Product UX | Menu, settings, permissions, launch at login | 1–2 days | Complete first-run flow without developer help |
| 4. Original sound pack | Three MVP sounds, then seven for 1.0 | 1–3 days | Asset provenance and comfort QA complete |
| 5. Hardening | Performance, recovery, accessibility, compatibility | 2–4 days | Release test matrix passes |
| 6. Release | Signed/notarized installer and docs | 1–2 days | Clean-Mac install and update/uninstall verified |

Expected outcome from the existing prototype:

- **Personal MVP:** approximately 3–5 focused development days
- **Release-quality 1.0:** approximately 8–13 focused development days, plus
  access to the listed hardware for compatibility testing

## 10. Detailed work breakdown

### Phase 0 — Safe restoration

- [x] Restore only clean source/test/project files.
- [x] Create Git history and a baseline tag.
- [x] Fix Xcode selection and signing configuration.
- [x] Build an arm64 Debug and Release app.
- [x] Run current pure Swift tests.
- [x] Document any behavior that differs from the archived installed build.

### Phase 1 — Feasibility and permission proof

- [x] Add the `ScrollEventSource` protocol.
- [x] Wrap the existing `CGEventTap` implementation.
- [x] Build a minimal `NSEvent` alternative.
- [ ] Test both from a fresh macOS account with permissions initially absent.
- [ ] Test grant, deny, revoke, re-grant, app update, and app relocation.
- [ ] Verify and document the two-permission release path on a fresh account.
- [x] Confirm all monitoring is listen-only.

### Phase 2 — Feedback engine

- [x] Separate device normalization from cadence scheduling.
- [x] Add explicit direction, gesture, and momentum handling.
- [x] Add separate mouse and trackpad defaults.
- [x] Add independent audio/haptic rate caps and burst budgets.
- [x] Keep feedback callbacks nonblocking.
- [x] Add haptic-only mode and unsupported-device fallback.
- [x] Add deterministic unit tests for every cadence edge case.
- [x] Validate candidate detents against the scroll target without blocking the
  event callback.
- [x] Add deterministic tests for top, bottom, disabled, normalized, and
  unknown scroll ranges.

### Phase 3 — UX and preferences

- [x] Simplify the menu-bar panel around the MVP controls.
- [x] Build first-run permission education and recovery.
- [x] Add local typed settings and migration/versioning.
- [x] Verify launch-at-login status and failure messaging.
- [x] Add temporary pause controls.
- [x] Add keyboard navigation and VoiceOver labels.
- [x] Add a safe reset-to-defaults action.

### Phase 4 — Audio quality

- [x] Confirm provenance of the archived custom WAV.
- [x] Replace system sound references with original bundled sounds.
- [x] Trim, normalize, and loudness-match every transient.
- [x] Produce controlled variations to reduce machine-gun repetition.
- [ ] Test built-in speakers, headphones, Bluetooth audio, and mute.
- [x] Profile the player pool; migrate engines only if measurements justify it.

### Phase 5 — Hardening

- [x] Convert pure executable checks into an XCTest target.
- [x] Add tests for settings migrations and permission-state transitions.
- [x] Add a manual clean-user permission script/checklist.
- [x] Stress-test 30 minutes of mixed scrolling with no increasing memory use.
- [ ] Test sleep/wake, logout/login, audio-device changes, and app relaunch.
- [ ] Verify event-tap recovery after timeout or user-input disablement.
- [ ] Measure idle and active CPU, memory, and energy impact.
- [ ] Complete VoiceOver, keyboard-only, light/dark mode, and reduced-motion QA.
- [ ] Verify static regions, top/bottom boundaries, and nested scroll areas
  across the application matrix.

### Phase 6 — Release

- [x] Finalize the Scrollable name, icon, and bundle identifier.
- [x] Produce the privacy policy and permission explanation.
- [ ] Archive, sign, notarize, staple, and verify the app.
- [ ] Build a DMG/ZIP and test Gatekeeper on a clean Mac user or second Mac.
- [x] Publish release notes, checksum, install, update, and uninstall steps.
- [x] Keep release certificates and update keys outside the repository.

## 11. Test matrix

### Hardware and OS

- M1 MacBook Pro or Air with built-in Force Touch trackpad
- At least one newer Apple Silicon Mac
- External Magic Trackpad, if available
- Standard USB or Bluetooth mouse
- High-resolution/free-spin mouse wheel, if available
- macOS 14, 15, and the current shipping macOS supported by Xcode

### Applications and content

- Safari
- Chrome
- An Electron app
- Finder
- System Settings
- Preview with a long PDF
- Xcode or another native AppKit app
- Long pages, short pages, nested scroll areas, and scroll boundaries

### Interaction cases

- Slow one-finger scrolling
- Fast flick and momentum decay
- Direction reversal
- Very small movements
- Mouse wheel and high-resolution wheel
- Horizontal scroll, which should be ignored in the MVP unless enabled later
- Multiple displays
- Headphones connect/disconnect
- Sleep and wake
- Permission denial, revocation, and restoration
- Enable/disable and pause while a gesture is active

## 12. Quality gates

### MVP acceptance

- Feedback works system-wide in Safari, Chrome, Finder, Preview, and Xcode.
- Slow scrolling produces distinct detents; fast scrolling stays responsive
  without an uncontrolled audio or haptic storm.
- Direction reversal does not emit a stale detent.
- Static regions and reached scroll boundaries do not emit feedback.
- Disabling Scrollable stops output immediately.
- Sound settings persist across relaunch.
- Haptics can always be disabled and fail silently on unsupported hardware.
- The app requests no permission unrelated to the enabled feature set.
- No scroll data is written to disk or sent over the network.
- Idle operation uses no polling loop and has no meaningful sustained CPU use.

### Version 1.0 acceptance

- All seven shipped sounds are original or documented as licensed.
- First installation succeeds on a clean Mac without Xcode.
- Permission grant, denial, revocation, and re-grant all have a recovery path.
- The app survives sleep/wake and audio-device changes.
- Automated cadence/settings tests pass in a clean build.
- VoiceOver and keyboard-only flows are complete.
- Release is Developer ID signed, notarized, stapled, and Gatekeeper verified.
- Privacy policy accurately matches network and runtime behavior.

## 13. Main risks and mitigations

| Risk | Impact | Mitigation |
|---|---|---|
| Permission behavior differs by macOS version | Monitoring fails or onboarding is confusing | Complete Phase 1 on fresh accounts before UI polish |
| Code-signature changes reset privacy grants | Repeated permission prompts | Use a stable bundle ID and stable signing identity early |
| Excessive haptics feel unpleasant or are suppressed | Poor experience and battery concerns | Separate haptic rate cap, conservative defaults, real-device comfort QA |
| Fast scrolling overloads audio | Buzzing, clipping, high CPU | Preload assets, cap bursts/polyphony, drop late detents |
| AX target validation is app-specific and slow | Latency and false positives | Run it on one bounded serial queue, drop overlapping checks, and test the application matrix |
| System audio files change or have unclear redistribution rights | Inconsistent or risky release | Bundle original, documented sounds |
| App Store sandbox conflicts with event monitoring | Review rejection or broken app | Ship Developer ID direct download first |
| Desktop Mac has no Force Touch device | Haptics appear broken | Detect/fail gracefully and explain sound-only mode |
| Archive contains private signing backups | Credential exposure | Never restore or commit `build/Signing/` |

## 14. Decisions to keep visible

Recommended defaults unless product goals change:

| Decision | Default |
|---|---|
| Product name | Scrollable |
| Hardware target | M1-or-newer Mac, Force Touch optional |
| Minimum OS | macOS 14 if the restored code passes; otherwise macOS 15 |
| Frameworks | SwiftUI + AppKit/Core Graphics/AVFoundation |
| Distribution | Personal build first; Developer ID direct download for 1.0 |
| Business model | Free personal MVP; decide public pricing later |
| Analytics | None |
| Smart scroll-area filtering | On by default; Accessibility permission required |
| Updater | Defer until external distribution |
| Intel build | Defer until Apple Silicon 1.0 is stable |

## 15. Definition of done

This project is complete for version 1.0 when a non-developer can download the
notarized app on a clean supported Mac, understand and grant its two required
permissions, select a sound, and feel synchronized scroll feedback without
noticeable lag, instability, excessive resource use, or hidden data collection.

## 16. Research references

- [Snick product page](https://snick.vercel.app/)
- [Snick privacy policy](https://snick.vercel.app/privacy)
- [Apple: NSEvent global event monitor](https://developer.apple.com/documentation/appkit/nsevent/addglobalmonitorforevents%28matching%3Ahandler%3A%29)
- [Apple: NSHapticFeedbackPerformer](https://developer.apple.com/documentation/appkit/nshapticfeedbackperformer)
- [Apple: AXIsProcessTrustedWithOptions](https://developer.apple.com/documentation/applicationservices/1459186-axisprocesstrustedwithoptions)
- [Apple: SwiftUI MenuBarExtra](https://developer.apple.com/documentation/swiftui/menubarextra)
- [Purrl: MIT-licensed Swift reference implementation](https://github.com/rbc33/Purrl)
- [Sparkle documentation](https://sparkle-project.org/documentation/)
