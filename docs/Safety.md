# Operation and recovery

## Local footprint

- `%USERPROFILE%\workspace` is the default project storage folder. In 1.1.0 you can choose a different folder on a fixed local NTFS drive during first installation. Updates retain the recorded folder and do not move projects. `Desktop` is resolved through the Windows known folder API. Desktop entries are junctions except for `00. Workspace.lnk`.
- `%LOCALAPPDATA%\WorkspaceDesktop` contains the handler, history dialog, language catalog, MIT license, installation marker, `History.json`, `WorkspacePaths.json`, their mirrors and a diagnostic log when needed.
- Three verbs under `HKCU\Software\Classes\Directory\shell\WorkspaceDesktop.*` open PowerShell in the signed-in user's session. The installer uses a process-scoped RemoteSigned policy for local scripts. It does not change the machine policy.
- `WorkspaceDesktop Recovery.lnk` in the current user's Startup folder starts one watcher. Optional Quick Access pinning and existing links remain when disabled.

The per-user preference in `Language.txt` is `auto`, `en` or `ru`. Missing or unrecognized values use automatic selection. Restarting a Windows session picks up changes to the Windows display language in Auto mode. A manual selection updates the three Explorer labels. It does not rename folders or rewrite paths. Messages from Windows itself can still appear in the Windows language.

The watcher observes name changes and periodically reconciles state. It indexes top-level folders and most second-level folders, plus explicitly displayed folders and their parents. Discovery can include existing desktop junctions into the workspace. The installer declines an initial installation when it detects such links.

## GitGuard

The optional Explorer extension registers a per-user copy hook and runs the Git inspector in a separate process. Use it only with trusted local projects. Check the original folder, since operations on a desktop junction do not trigger this check. A missing warning does not establish that the work is backed up. [Coverage and exclusions](../GitGuard/README.md#behavior-and-limits)

## Setup diagnostics

The installer reads the current Windows app theme when it opens. The progress bar advances as setup reaches each stage. It does not estimate remaining time. Stage names stay in a temporary local file that setup cleans up on exit. The diagnostic checklist and report can be copied together.

Run the matching installer and choose **Run diagnostics**. On a clean machine the report covers compatibility. For the current installation it also checks the installation marker, payload hashes, readable history (including recovery copies), menu commands and labels, the startup link and watcher signal. A disabled installation is valid without active integration.

Setup checks Windows PowerShell, Explorer automation, local NTFS storage and write access. It creates short-lived files with delete-on-close in the desktop, startup, workspace and app directories (or their parents for missing app and workspace folders). In temporary locations on the desktop and the selected storage volume, it locates a renamed directory by ID, creates and redirects a junction, reads a test byte through it, changes visibility and removes the link while checking the target identity. Cleanup uses non-recursive removal.

The check cannot predict later policy changes or permissions on every project. It does not repair files, toggle integration or resume an interrupted setup. If fresh installation fails after writing files, setup attempts to remove its integration and move the failed program folder to a separate backup.

In 1.1.0, if the first installation stops unexpectedly after setup records its pending state, run the same installer and choose Continue. Setup verifies the recorded location and files before resuming. Unrecognized or modified partial installations require manual inspection. Keep the storage volume mounted with the same drive letter.

## Moving an entire workspace

Use Move in the matching installer with integration active. Keep an independent backup and close writers, editors and history dialogs first. Do not unplug either volume. Setup stops the watcher, saves settings under WorkspaceDesktop-backups and leaves an NTFS junction at the old location. Repeated moves can form a chain, so retain every intermediate path. Existing shortcuts and pins may still use the old path.

Across drives, Robocopy copies into a private staging folder with access for the current user, Administrators and SYSTEM. Per-item ACLs are not transferred. Do not use this mode for shared workspaces that rely on custom permissions. Setup compares file contents using SHA-256, folder entries and junction targets. This is not a filesystem snapshot. Concurrent writes, encrypted files, alternate streams, hard-link identity, cloud placeholders and non-junction reparse points are outside the guarantee. The original tree is kept with a .wd-backup- suffix. Junctions inside it may still point to live files. Never recursively delete through them.

If the copy fails before cutover, inspect any partial copy separately and retry with a new name. After Move.pending is created, reopen the same build to finish the recorded operation. Leave the staging files, backup directory and journal intact. If a location was taken or edited during recovery, inspect both trees before making further changes.

## Before moving data

The desktop and project storage may be on separate volumes in 1.1.0. For regular Explorer operations, keep moves of individual original folders within the selected storage volume. Use Hide when a program must retain uninterrupted access. Very fast moves can skip intermediate names. Copying, replacing a folder with another of the same name, moving off-volume and deleting the original are outside the recovery contract. If a name is taken, inspect both paths before proceeding.

New historical aliases are skipped inside Git working trees. Existing junctions may still be followed by indexers, backup programs and archive tools. Check each tool's reparse-point handling. Avoid packaging a workspace recursively without inspecting links. Do not use recursive deletion on aliases.

## Recovery

For a failed update, follow [update recovery](Updates.md) before attempting a manual repair. Keep the backup folder private. It contains paths, history and per-user settings.

Disable integration with the same installer before manual maintenance. If the primary JSON is invalid, the handler attempts recovery from its mirror and preserves the damaged file. If both are invalid, preserve the entire application folder and inspect `Recovery.log`. Recover only from a known-good copy belonging to this user and volume. Never import another person's NTFS identities. The mirror is not a versioned backup.

For a missing command, check Explorer's classic context menu and whether the selected folder is a managed directory. After checking the installation, a manual refresh is available in Windows PowerShell:

```powershell
$app = Join-Path $env:LOCALAPPDATA WorkspaceDesktop
$storage = (Get-Content -Raw -LiteralPath "$app\Installed-WD1.json" | ConvertFrom-Json).Workspace
& "$app\WorkspaceDesktop.ps1" -Action Sync -Folder $storage -TestMode
```

Sync updates real menu filters and can restore missing managed links. It is not a dry run.

## Tests

`Test.ps1` runs the lab installer with redirected known folders, a separate mutex and `HKCU\Software\WorkspaceTest78091`. Run it in an interactive disposable Windows session. It creates a unique test tree in the user temp folder, starts and stops a test watcher, and leaves the tree for inspection. Use the printed test path to distinguish test files. Never delete targets by traversing junctions. If interrupted, inspect the lab process and registry branch before repeating.

Run `Test-SetupUI.ps1` and `Test-Storage.ps1` sequentially after the baseline suite using Windows PowerShell 5.1 with `-STA`. To exercise cross-volume links, pass `-StorageParent V:\` to the storage test with a writable secondary NTFS volume. This creates a unique test folder on that volume. The lab simulates process exits after publishing files, registering Explorer commands, starting the watcher and configuring GitGuard. It verifies both old paths after a rename.

Run `Test-Move.ps1 -Other V:\` with Git installed and a second fixed NTFS volume to exercise both same-volume and cross-volume moves. It uses disposable Git fixtures, injects interruptions and checks access through old paths.

The baseline suite covers setup and everyday use. The [upgrade suite](Updates.md#reproducing-the-upgrade-tests) exercises 1.0.0 and four earlier previews with integration enabled and disabled. A lab pass does not cover SmartScreen, shell extensions, a real sign-in, every localized Windows build or a fresh machine. Test a new profile before broad deployment.
