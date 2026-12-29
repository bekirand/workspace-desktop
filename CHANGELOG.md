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
