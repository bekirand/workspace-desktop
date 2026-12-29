# Operation and recovery

## Local footprint

- `%USERPROFILE%\workspace` contains the real folders. `Desktop` is resolved through the Windows known folder API. Desktop entries are junctions except for `00. Workspace.lnk`.
- `%LOCALAPPDATA%\WorkspaceDesktop` contains the handler, history dialog, language catalog, MIT license, installation marker, `History.json`, `WorkspacePaths.json`, their mirrors and a diagnostic log when needed.
- Three verbs under `HKCU\Software\Classes\Directory\shell\WorkspaceDesktop.*` open PowerShell in the signed-in user's session. The installer uses a process-scoped RemoteSigned policy for local scripts. It does not change the machine policy.
- `WorkspaceDesktop Recovery.lnk` in the current user's Startup folder starts one watcher. Optional Quick Access pinning and existing links remain when disabled.

The per-user preference in `Language.txt` is `auto`, `en` or `ru`. Missing or unrecognized values use automatic selection. Restarting a Windows session picks up changes to the Windows display language in Auto mode. A manual selection updates the three Explorer labels. It does not rename folders or rewrite paths. Messages from Windows itself can still appear in the Windows language.

The watcher observes name changes and periodically reconciles state. It indexes top-level folders and most second-level folders, plus explicitly displayed folders and their parents. Discovery can include existing desktop junctions into the workspace. The installer declines an initial installation when it detects such links.

## Setup diagnostics

The installer reads the current Windows app theme when it opens. The progress bar advances as setup reaches each stage. It does not estimate remaining time. Stage names stay in a temporary local file that setup cleans up on exit. The diagnostic checklist and report can be copied together.

Run the matching installer and choose **Run diagnostics**. On a clean machine the report covers compatibility. For the current installation it also checks the installation marker, payload hashes, readable history (including recovery copies), menu commands and labels, the startup link and watcher signal. A disabled installation is valid without active integration.

Setup checks Windows PowerShell, Explorer automation, local NTFS storage and write access. It creates short-lived files with delete-on-close in the desktop, startup, workspace and app directories (or their parents for missing app and workspace folders). In a unique temporary directory beside the installation, it locates a renamed directory by ID, creates and redirects a junction, reads a test byte through it, changes visibility and removes the link while checking the target identity. Cleanup uses non-recursive removal.

The check cannot predict later policy changes or permissions on every project. It does not repair files, toggle integration or resume an interrupted setup. If fresh installation fails after writing files, setup attempts to remove its integration and move the failed program folder to a separate backup.

## Before moving data

Stay on one local NTFS volume. Use Hide when a program must retain uninterrupted access. Very fast moves can skip intermediate names. Copying, replacing a folder with another of the same name, moving off-volume and deleting the original are outside the recovery contract. If a name is taken, inspect both paths before proceeding.

New historical aliases are skipped inside Git working trees. Existing junctions may still be followed by indexers, backup programs and archive tools. Check each tool's reparse-point handling. Avoid packaging a workspace recursively without inspecting links. Do not use recursive deletion on aliases.

## Recovery

For a failed update, follow [update recovery](Updates.md) before attempting a manual repair. Keep the backup folder private. It contains paths, history and per-user settings.

Disable integration with the same installer before manual maintenance. If the primary JSON is invalid, the handler attempts recovery from its mirror and preserves the damaged file. If both are invalid, preserve the entire application folder and inspect `Recovery.log`. Recover only from a known-good copy belonging to this user and volume. Never import another person's NTFS identities. The mirror is not a versioned backup.

For a missing command, check Explorer's classic context menu and whether the selected folder is a managed directory. After checking the installation, a manual refresh is available in Windows PowerShell:

```powershell
& "$env:LOCALAPPDATA\WorkspaceDesktop\WorkspaceDesktop.ps1" -Action Sync -Folder "$HOME\workspace" -TestMode
```

Sync updates real menu filters and can restore missing managed links. It is not a dry run.

## Tests

`Test.ps1` runs the lab installer with redirected known folders, a separate mutex and `HKCU\Software\WorkspaceTest78091`. Run it in an interactive disposable Windows session. It creates a unique test tree in the user temp folder, starts and stops a test watcher, and leaves the tree for inspection. Use the printed test path to distinguish test files. Never delete targets by traversing junctions. If interrupted, inspect the lab process and registry branch before repeating.

The baseline suite covers setup and everyday use. The [upgrade suite](Updates.md#reproducing-the-upgrade-tests) exercises all four previous packages with integration enabled and disabled. A lab pass does not cover SmartScreen, shell extensions, a real sign-in, every localized Windows build or a fresh machine. Test a new profile before broad deployment.
