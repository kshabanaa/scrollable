# Install, update, and uninstall

## Install

1. Download Scrollable.dmg and verify its SHA-256 checksum.
2. Open the disk image and drag Scrollable.app to Applications.
3. Open Scrollable, review the privacy explanation, and choose Enable
   Scrollable.
4. Allow Scrollable in System Settings → Privacy & Security → Input Monitoring.
5. Allow Scrollable in System Settings → Privacy & Security → Accessibility.

Haptics require a Force Touch trackpad. Sound and mouse feedback work without
haptic hardware.

## Update

Quit Scrollable and replace the copy in Applications with the newly downloaded
same-identity version. Reopen it and confirm Input Monitoring and Accessibility
remain allowed. Scrollable has no automatic updater and makes no
update-network request.

## Uninstall

1. Turn off Launch at Login in Scrollable.
2. Quit and move Scrollable.app from Applications to the Trash.
3. Optionally remove Scrollable from Input Monitoring and Accessibility in
   System Settings.
4. Optionally delete local preferences with:

       defaults delete com.shabana.Scrollable

No account or server-side data exists.
