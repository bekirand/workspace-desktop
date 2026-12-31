# Accessibility in Workspace Desktop

We want people to manage folders with the keyboard and to read every decision before a path changes. This page describes version 1.1.0 on Windows x64. Reports in English and Russian are welcome.

## Using the controls

- GitGuard focuses Cancel when it opens. Escape cancels. Use Tab to reach Show details. In high contrast, the standard Windows prompt defaults to No.

- Setup follows the Windows light or dark app theme at launch. Some custom controls use Windows system colors in high contrast mode.
- In File Explorer, select a folder and try Shift+F10 to open its context menu. Windows 11 may put the commands under **Show more options**.
- In setup, try Tab and Shift+Tab to move focus. Check the focused button before pressing Enter because the default action changes with the screen. Escape activates the cancel or back action where available.
- In Location history, select a row and use **Open folder** as an alternative to double-clicking. The confirmation dialog defaults to declining the change.

## Known limits

Setup uses a fixed layout with automatic form scaling disabled. Large text, high DPI and smaller screens may affect readability or clip controls. Custom drawing can affect contrast and focus visibility. Full keyboard navigation, screen reader announcements and every combination of Windows display settings have not been verified. We make no formal conformance claim.

## Report a barrier

[Open a bug report](https://github.com/bekirand/workspace-desktop/issues/new?template=bug_report.yml). Include the screen, affected control, Windows build, input method, display scale and assistive software version if relevant. Explain what you expected to see or hear. A text description is enough. Omit personal files and paths. If the form is hard to use, [start a discussion](https://github.com/bekirand/workspace-desktop/discussions).
