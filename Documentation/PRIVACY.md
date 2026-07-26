# Scrollable privacy policy

Effective July 21, 2026

Scrollable processes only vertical scroll distance, direction, event timing,
continuous-trackpad versus discrete-wheel classification, and gesture/momentum
phase. It also uses the current pointer position to query Accessibility role,
geometry, enabled state, and numeric scroll-range metadata for the element under
the pointer. Short-lived in-memory layout signatures confirm movement when an
app does not expose a scroll range. Processing occurs transiently in memory to
schedule sound and optional haptic feedback.

Scrollable does not collect, store, or transmit keystrokes, pointer history,
screen contents, screenshots, text, URLs, document names, browsing history,
scroll history, device identifiers, analytics, advertising data, or account
information. It contains no networking code. Preferences such as sound,
volume, density, pause time, and excluded application bundle identifiers stay
in macOS UserDefaults on the Mac.

The app requests Input Monitoring solely to receive listen-only scroll events
outside its own interface. It requests Accessibility solely to distinguish
scrollable areas and reached boundaries. It does not read accessibility text,
labels, URLs, document contents, or browsing content. It does not request Screen
Recording, Full Disk Access, microphone, camera, location, contacts, or calendar
access. The listener cannot change, suppress, or inject input.

Removing Scrollable and its preference domain deletes the app and its local
settings. macOS privacy permission entries can be removed in System Settings.
