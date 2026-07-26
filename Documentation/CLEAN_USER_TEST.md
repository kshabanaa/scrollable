# Clean-user permission and compatibility checklist

Run this checklist on a newly created standard macOS user with no existing
Scrollable privacy entry. Record OS, Mac model, pointing device, app signature,
and results in the release verification log.

1. Install the signed app in Applications. Confirm first launch explains the
   exact scroll metadata observed and makes no permission request.
2. Choose Enable Scrollable. Confirm macOS requests Input Monitoring and
   Accessibility and that the recovery button opens the first missing Privacy &
   Security panel.
3. Deny access. Confirm status reads Permission Needed and scrolling is
   unaffected.
4. Grant access, return to Scrollable, and confirm it becomes Ready without a
   restart.
5. Verify slow scroll, fast flick, momentum, reversal, horizontal gestures, and
   mouse-wheel input in Safari, Chrome, Finder, Preview, Xcode, System Settings,
   and an Electron app. Confirm static regions and top/bottom boundaries remain
   quiet, including nested scroll areas.
6. Revoke access while running. Reopen the menu and confirm feedback stops and
   the recovery action remains available.
7. Re-grant, replace the app with a same-identity update, relaunch, then move it
   away from and back to Applications. Record permission behavior.
8. Test sound-only on a mouse/no-Force-Touch Mac and all three feedback modes on
   a Force Touch trackpad.
9. Verify keyboard-only and VoiceOver navigation for onboarding, menu controls,
   Settings, pause, exclusions, Login Items, reset, and Quit.

The Core Graphics path is the release default. Repeat steps 2–7 with a
development build launched using --event-source appkit before changing that
decision. Use --event-source coregraphics to explicitly select the release
path. The command-line override is not persisted.
