![Workspace Desktop. Hide the icon. Keep the path.](docs/banner.png)

![Windows x64](docs/badges/windows.svg) ![NTFS Junction](docs/badges/junction.svg) ![Offline](docs/badges/offline.svg) [![MIT License](docs/badges/mit.svg)](LICENSE)

[На русском](README.ru.md) · [v1.1.0](CHANGELOG.md) · Created by [@bekirand](https://github.com/bekirand)

**Workspace Desktop lets you hide folders on your Windows desktop without breaking the paths your apps use.**

Keep your projects, documents and personal files in `workspace`. Use File Explorer’s right-click menu to show just the folders you need today. When you’re done with a folder, right-click its icon and choose **Hide from desktop**.

The icon disappears, but the path still works. Workspace Desktop uses a built-in Windows feature called an **NTFS junction** to give one folder two paths. Both paths lead to the same files, so there’s nothing to copy or sync.

**New in 1.1.0** · [GitGuard](#gitguard) warns you about local Git work at risk. You can also [move your workspace](#move-storage) to another drive and keep its old path working. Show, Hide and Location history now open without a terminal window.

[Install](#install) · [Diagnostics](#check-your-system) · [How paths keep working](#how-paths-keep-working) · [Location history](#how-path-history-works) · [Update](#update) · [Build and test](#build-and-test)

## Show a folder on your desktop

A new `workspace` starts empty. Keep folders at the top level or group them however you like. In this example, we create Studio and Archive, then show just one project from Studio on the desktop.

![In workspace, we create Studio and Archive, right-click Atlas inside Studio and choose Show on desktop.](docs/organize-en.gif)

*The animations illustrate Explorer workflows with sample folders.*

**GIF на русском** · [Показать папку](docs/organize-ru.gif) · [Скрыть значок](docs/hide-ru.gif) · [Вернуть расположение](docs/restore-ru.gif) · [GitGuard](docs/gitguard-ru.gif)

## Install

Requires Windows x64, Windows PowerShell 5.1 and fixed local NTFS drives. OneDrive desktops are unsupported. [System requirements](docs/Safety.md)

**Choose where your projects live.** Setup suggests `%USERPROFILE%\workspace`. Select **Browse…** to use a different folder such as `D:\Projects`. The app installs separately in `%LOCALAPPDATA%\WorkspaceDesktop`. Updates leave your projects in place.

[Code signing policy](CODE_SIGNING.md) · [Privacy policy](PRIVACY.md) · [Uninstall](UNINSTALL.md)

1. Download `WorkspaceDesktop-Setup.exe` from [**Releases → v1.1.0**](https://github.com/bekirand/workspace-desktop/releases/tag/v1.1.0) or [build it from source](#build-and-test). The installer is unsigned. Before you run the downloaded installer, compare its SHA-256 hash with the [release checksum](SHA256SUMS).
2. Run setup and choose **Install**. You can also pin `workspace` to Quick Access in File Explorer.
3. Open **00. Workspace** on the desktop. This shortcut opens your chosen storage folder. Existing projects stay where they are.
4. Create a folder there or choose an existing one. Right-click it and select **Show on desktop**. On Windows 11, you may need to select **Show more options** first.

Setup follows your Windows light or dark theme at launch. When setup finishes, choose **Open workspace** to pick your first folder. [Preview the installer](docs/setup-en.png)

If the first installation stops unexpectedly, reopen the same EXE and select **Continue** when offered.

## Move storage

Close projects and history windows and pause sync. With integration enabled, reopen the same installer and choose **Move…**. Select the parent directory and enter a new folder name. For `D:\Projects`, select `D:\` and enter `Projects`. The destination must be new. Review both paths before confirming.

A hidden NTFS junction keeps the old path accessible. Keep it and the original drive letter available while anything still uses the old path. Moving across drives requires space for a full copy. The new copy is private to the current user, administrators and SYSTEM. Custom permissions are not migrated. Setup verifies the copy and retains the original beside the old path with a `.wd-backup-…` suffix. If interrupted, connect both drives and reopen the same installer. Choose **Continue** if offered.

Setup does not edit Git settings or chat databases. Apps that compare physical paths or file IDs may need to be relinked.

## Check your system

Open the installer and choose **Run diagnostics** before installation or later, for example after a Windows update. Setup creates temporary files, redirects a test junction and reads a file through it.

Setup checks compatibility automatically before installing or updating. It stops if a required operation fails. After installation, setup checks the program files, history, Explorer commands, startup shortcut and watcher. A critical failure triggers a rollback attempt.

The checklist shows where a check stopped. Choose **Copy report** to keep the result. Remove personal paths before sharing it. **Run diagnostics again** repeats the checks. Installing or repairing requires a separate action.

## How paths keep working

**Atlas**, the project in the first animation, lives in `workspace\Studio\Atlas`. Suppose a build script reads `Desktop\Atlas\config.json`. Can it still find the file after you hide the icon?

Try it with any folder you’ve shown on the desktop.

1. Open the folder from your desktop and copy its path from the File Explorer address bar.
2. Right-click the desktop icon and choose **Hide from desktop**.
3. Open a new File Explorer window, paste the path into the address bar and press Enter. The same folder opens. In the example, the script can still read `config.json` without any changes.

![The Atlas icon disappears. Pasting its old desktop path into File Explorer reveals the same config.json file.](docs/hide-en.gif)

<details>
<summary>How it works under the hood</summary>

**What Windows does.** When an app opens `Desktop\Atlas\config.json`, Windows follows the link at `Desktop\Atlas` to `workspace\Studio\Atlas` and opens `config.json` there. Windows has supported these links, called [junction points](https://learn.microsoft.com/en-us/sysinternals/downloads/junction), since Windows 2000.

**What Workspace Desktop does.** **Show on desktop** creates the junction or makes an existing one visible. **Hide from desktop** sets the `Hidden` attribute on the junction itself. The path stays available. If File Explorer is set to show hidden items, you’ll still see the icon.

**When you move a folder.** If you move Atlas from Studio to Archive within `workspace`, a background process uses the tracked folder’s NTFS ID to find it and update the desktop junction. When possible, it also leaves a hidden junction in Studio. You can manage previous paths in [Location history](#how-path-history-works).

</details>

> **Deleting a file through the desktop folder also removes it from `workspace`.** Workspace Desktop restores links. You’ll need a separate backup to recover deleted files.

| Action | What happens |
| --- | --- |
| Right-click a folder in `workspace` | If the icon is visible, the menu offers **Hide from desktop**. Otherwise it offers **Show on desktop**. |
| Rename the desktop icon with F2 | The original folder keeps its name. Workspace Desktop remembers the new icon name and creates a hidden link at the old path. |
| Move or rename a tracked folder within `workspace` | Workspace Desktop finds the folder by its NTFS ID, updates the desktop link and preserves the previous path when possible. |
| Delete the desktop icon created by Workspace Desktop | The original stays in `workspace`. The app tries to recreate the link as a hidden junction. Show the folder again to bring back its last desktop name. |

Restoring a path after a rename, move or deletion can take a moment. If an app is using the folder right now, choose **Hide from desktop**.

## How path history works

Suppose you moved Atlas from Studio to Archive and now want to move it back. A hidden link still occupies the original path.

Right-click Atlas and choose **Location history**. Select the previous path in Studio, click **Restore location** and confirm the move. Workspace Desktop replaces the link with the original folder.

![Selecting the previous Studio path in Location history moves Atlas back from Archive to Studio after confirmation.](docs/restore-en.gif)

You can open the history from the original folder in `workspace` or its desktop icon. Each command acts on the selected row.

| Command | What it does |
| --- | --- |
| Open folder | Opens the selected path in File Explorer so you can check its contents. |
| Restore location | Select an old workspace path to move the original folder back. Select an earlier desktop name to show that icon and hide the current one. |
| Forget path | Removes the hidden link and frees the name. The original folder stays in place, but apps can no longer reach it through that path. |

### Which folders are tracked?

Workspace Desktop tracks top-level folders in `workspace` and most folders one level below them. When you show a deeper folder on your desktop, the app also tracks that folder and its parents.

Workspace Desktop won’t create a hidden link at a previous location inside a Git working tree. Deleting an individual project or moving it to another drive in Explorer breaks tracking. To move the entire workspace, use **Move…** in the installer. [Limits and recovery](docs/Safety.md)

## GitGuard

Suppose an old project folder holds the Git history for another worktree. When Explorer calls GitGuard, it warns you before deleting the folder. Select **Show details** to see the linked worktree path, then **Cancel** to keep both folders in place.

![GitGuard shows local work and a linked worktree before Atlas is deleted](docs/gitguard-en.gif)

**Enable GitGuard.** Install Git for Windows in its default Program Files location. Check **GitGuard** during installation or update. To change it later, reopen setup and select **Save settings**. GitGuard is off by default. Enable it only for trusted projects.

GitGuard checks uncommitted changes, untracked files, linked worktrees and branches with commits absent from locally known remote branches. These refs may be stale because the check runs without fetching. Renaming and moving folders can also trigger warnings.

Checks apply to ordinary folders in your workspace. Junctions, including desktop icons, are skipped. Command-line tools, other apps and some Explorer operations can bypass the check. [Scope and limitations](GitGuard/README.md#behavior-and-limits)

## Change the language

**Auto (Windows)** uses Russian when the Windows display language is Russian and English otherwise. You can choose **English** or **Русский** during setup or at any time afterward.

Open **Location history** and choose a language in the upper right. The window updates immediately. Reopen the Explorer menu to see the translated commands. You can also run the same installer, choose a language and click **Save settings**.

## Update

Close any location history windows and run the new `WorkspaceDesktop-Setup.exe`. Check the versions and choose **Update**. Leave the old version installed. Disabled integration stays disabled.

- **Before updating**, setup backs up the program, settings and history to `%LOCALAPPDATA%\WorkspaceDesktop-backups`. The backup excludes project files.
- **If an update fails**, setup tries to roll back automatically. If setup is interrupted while replacing files, run the same EXE again and choose **Roll back**.
- **To replace the current version’s program files**, choose **Repair**.

You can upgrade directly from 1.0.0. Setup does not upgrade manual installations or modified program files. [Compatibility and recovery](docs/Updates.md)

<details>
<summary>What runs in the background and how to turn it off</summary>

A background process starts under your account when you sign in to Windows. It tracks folder moves and updates links locally. No internet connection is required.

Scripts and history live in `%LOCALAPPDATA%\WorkspaceDesktop`. If the history becomes corrupted, the app tries to restore it from a local copy.

Run the installer for your current version and choose **Disable** to remove the Explorer commands and stop the background process. Folders, links, scripts and history stay in place. To resume automatic path recovery, run the installer again and choose **Enable**.

To remove the program files and local history, follow the [uninstall instructions](UNINSTALL.md). Check which paths you still need first.

</details>

## Build and test

You’ll need the .NET Framework 4.x x64 C# compiler, Visual Studio 2022 C++ x64 build tools with a Windows SDK, and Git. Run these commands from the repository root in a disposable Windows session.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\SetupSource\Build.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test.ps1
powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File .\Test-SetupUI.ps1
powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File .\Test-Storage.ps1
powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File .\Test-Move.ps1
```

The installer appears in the repository root. The tests use temporary folders and a separate registry branch. They cover rollback after a failed installation, name collisions and damaged history. The baseline suite prints 41 lines marked `PASS`. [Baseline tests](docs/Safety.md#tests) · [Upgrade tests](docs/Updates.md#reproducing-the-upgrade-tests)

## Report a problem

[Report a bug, suggest a feature or share compatibility results](https://github.com/bekirand/workspace-desktop/issues/new/choose). You can write in English or Russian. Use sample folders and keep private paths and logs out of public reports.

[Contributing](CONTRIBUTING.md) · [Accessibility](ACCESSIBILITY.md)

[Project history and authorship](docs/Origins.md) · [Release notes](CHANGELOG.md) · [Security](SECURITY.md)
