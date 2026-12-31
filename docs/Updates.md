# Local updates and recovery

The installer operates locally. It never checks GitHub, downloads code or schedules upgrades. Close history windows and pause folder moves during maintenance. Start the new installer under the same Windows account.

| Installed state | What to expect |
| --- | --- |
| No application folder | Fresh install |
| Known earlier package | Update, including when integration is disabled |
| Current package | Settings, disable or enable, and repair |
| Current package with missing or modified program files | Repair replaces managed scripts, binaries and the license after backing them up |
| Later build or schema | Setup blocks the downgrade |
| Manual install, unknown legacy scripts, invalid installation marker or foreign paths | Setup stops. Preserve the folder and investigate before making changes |
| Interrupted replacement | Run the same new installer and choose Roll back before retrying |

## What changes

**1.1.0 updates 1.0.0 directly.** The four early beta packages predate 1.0.0. Setup uses the internal build number to determine upgrade order. The data schema stays at version 1.

| Package | Internal build | How setup identifies it |
| --- | --- | --- |
| `1.1.0-beta` | 1 | Original script hashes |
| `1.1.0-beta.2` | 2 | Original script hashes |
| `1.1.0-beta.3` | 3 | Original script hashes |
| `1.1.0-beta.4` | 4 | Installation marker and file hashes |
| `1.0.0` (local draft) | 5 | Installation marker and file hashes |
| `1.0.0` (diagnostics draft) | 6 | Installation marker and file hashes |
| `1.0.0` | 7 | Installation marker and file hashes |
| Local development builds | 8–12 | Installation marker and file hashes |
| `1.1.0` | 13 | Installation marker and file hashes |

The first three installers only recorded the schema and paths. Their internal numbers are assigned during detection. Hash comparisons detect differences. They cannot establish who published an unsigned installer.

Before updating, repairing or re-enabling, setup tests the environment. A failed preflight leaves the installation in place. Recovery of a pending update and disabling integration skip the junction test. During an update, setup validates the staged files, history, integration state and watcher before clearing the pending marker. A failure at this stage invokes the existing snapshot rollback. Disabled installations must stay disabled.

The installer checks existing menu commands and startup link ownership. It stops the watcher for active installations, waits for exclusive access and copies the managed files into a unique folder under `%LOCALAPPDATA%\WorkspaceDesktop-backups`. The snapshot includes the old marker, scripts, license, language preference, both histories and their mirrors when available, menu labels, integration state and the startup link when present. Setup migrates the three original PowerShell menu commands to WorkspaceLauncher.exe and restores the previous commands on rollback. The startup link and Quick Access pin stay in place. A missing or foreign command or a modified startup link can prevent an update.

Builds 1 and 2 start with automatic language selection unless you choose another option. Builds 3 and 4 preserve the saved language by default. Existing v1 records, preferred names and NTFS identities are reused. Existing folders and category links from the first preview remain. New installations do not create categories.

Setup replaces managed files individually, checks the installed hashes and verifies the two history stores using the new reader. A valid mirror is sufficient. The staged watcher opens its queues before commit and waits for permission to reconcile paths. Disabled installations stay offline. No user project contents are copied into backups.

## If an update fails

- An ordinary error during replacement triggers rollback to the saved files and menu labels. Setup restarts the previous watcher if it was running. If the error occurs before replacement, the old files are still in place.
- If setup is killed during replacement, keep `Update.pending` and the matching snapshot. Run the same installer again and choose **Roll back**. Setup verifies the backup before restoring managed files. Retry the update after resolving the original problem.
- If rollback itself fails, preserve the application directory, the backup path printed by setup and the error message. Check free disk space, permissions and locked files. Do not copy history from another Windows profile or volume. Repair only replaces application files. It cannot reconstruct a lost project or two damaged copies of a history store.
- Backups are retained locally until you remove them. Keep them private and do not remove a pending snapshot. Do not launch the archived startup shortcut.

## Preparing the next release

1. Increase `$releaseBuild` in `SetupSource/Upgrade.ps1` for every distributable build. Never reuse a build number or compare version strings alphabetically. Set `$releaseName` and `AssemblyInformationalVersion` to the same three-part version. Use that version with a trailing zero for `AssemblyVersion` in `SetupSource/Setup.cs`. For example, the next patch could use version `1.1.1`, assembly `1.1.1.0` and internal build `13`. Keep the data schema number separate. Update the version restrictions in the [installer metadata rules](../signing/artifact-configuration.xml) and verify them against the compiled file.
2. Keep the existing file list and command paths compatible or add explicit migrations and rollback handling for changes. Preserve unknown marker fields. Test new history formats on copies before committing them.
3. Build the installer, run the baseline suite and extend the upgrade tests with the last shipped version. Refresh both READMEs, release notes, checksums and source archive. Keep exact previous source archives and installers. Follow the [signing guide](../signing/README.md) for future signed binaries and final checksums.
4. Verify on a separate Windows profile before publishing. Test a real sign-in, Explorer, SmartScreen, locked files and recovery. No signing or publication is performed by these tests.

## Reproducing the upgrade tests

Use Windows PowerShell 5.1 in a disposable Windows session. To check the public upgrade alone, put the named 1.0.0 source archive in `dist` and run `.\Test-Upgrade.ps1 -Versions 1.0.0`. The full matrix also requires the maintainer’s local archives. Place the original `WorkspaceDesktop-<version>-source.zip` archives for `1.0.0`, `1.1.0-beta`, `1.1.0-beta.2`, `1.1.0-beta.3` and `1.1.0-beta.4` directly under the archive directory or in its corresponding `v<version>` subfolders. The suite checks exact archive hashes before compiling the old lab installers.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-Upgrade.ps1 -Archives .\dist
```

Run these commands sequentially. Expect 41 baseline checks and 163 checks across 1.0.0 and four previews. Run `powershell.exe -STA -NoProfile -ExecutionPolicy RemoteSigned -File .\Test-SetupUI.ps1` separately for 17 setup interface checks. All three suites use the same isolated registry branch and mutex names. The lab builds redirect known folders and replace release fingerprints with their matching lab equivalents. Fault injection is compiled into the lab payload only. The test directories remain under the printed temporary paths for inspection. See [safety notes](Safety.md).
