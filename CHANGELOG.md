# Workspace Desktop 1.1.0

## GitGuard and workspace storage

- Open Location history, show a folder or hide it from Explorer without a terminal window. Setup migrates existing menu commands automatically.
- Enable GitGuard in setup to review local changes, untracked files, branches and linked worktrees before supported folder operations in Explorer. Cancel is selected by default. GitGuard requires Git for Windows and is off by default.
- Choose a project folder on a fixed local NTFS drive during setup. Move the entire workspace later using **Move…**. A hidden junction keeps the previous path usable while the old drive remains connected.
- Resume interrupted first installations and storage moves with the same installer. Cross-drive moves verify file contents and keep the original tree as a backup. Custom permissions do not transfer.
- Upgrade directly from 1.0.0. Setup preserves the integration state, language and folder history. Keep your own project backups.

[Upgrade and recovery](docs/Updates.md) · [Limits](docs/Safety.md) · [GitGuard](GitGuard/README.md)

# Workspace Desktop 1.0.0

First public release · Windows x64 · English and Russian · MIT · [@bekirand](https://github.com/bekirand)

The Windows installer is unsigned. Verify its SHA-256 against the signed Git tag before running it. For the source checksum, download the release asset named `WorkspaceDesktop-1.0.0-source.zip`. GitHub packages its automatic **Source code (zip)** separately.

[Code signing policy](CODE_SIGNING.md) · [Privacy policy](PRIVACY.md) · [Uninstall](UNINSTALL.md)

## Desktop and folders

- Choose any folder layout under `workspace`. Use File Explorer to show only the projects you want on your desktop.
- Hide a desktop icon while keeping its path available through an NTFS junction. Rename the icon with F2 without renaming the original.
- Restore a previous location, open it or release its name in **Location history**.

## Installation and updates

- The standalone installer follows the Windows theme, shows live setup stages and offers to open your workspace on completion. Diagnostics list each check and let you copy the report or retry.
- Select English, Russian or the Windows display language. Change it later without reinstalling.
- Test real NTFS junction operations before setup or on an installed copy.
- Setup checks compatibility before changing the installation and attempts rollback if the final health checks fail.
- Upgrade from any of the four packaged previews. Setup backs up the program and settings, checks the new installation and rolls back on error.
- Repair the program files or disable Explorer integration and the watcher while retaining your projects and history.

See [installation and limits](README.md#install) and [update recovery](docs/Updates.md). Back up project files separately. Editing or deleting files through a junction changes the original folder.
