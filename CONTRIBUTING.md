# Contributing to Workspace Desktop

English and Russian are welcome. You can help by testing a folder move, reporting a barrier or improving a translation. Please follow the [code of conduct](CODE_OF_CONDUCT.md).

## Start with the problem

- [Choose a report form](https://github.com/bekirand/workspace-desktop/issues/new/choose) for bugs, feature requests and compatibility results. Search existing issues first.
- For a path problem, compare opening the old path in Explorer with opening it in the affected app. A successful file read alone cannot establish that the app restored its project state.
- Use [Discussions](https://github.com/bekirand/workspace-desktop/discussions) for setup help or to discuss a large change before writing code.
- Public posts and commits are searchable. Use fictional paths and remove personal data. Follow the [security policy](SECURITY.md) for suspected vulnerabilities.

## Build and test

Fork the repository, clone your fork and create a branch from the latest main. Use a disposable Windows x64 session with local NTFS storage, Git, Windows PowerShell 5.1 and the .NET Framework 4.x x64 C# compiler. From the repository root, run these commands one at a time.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\SetupSource\Build.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\signing\Verify-Installer.ps1
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\Test.ps1
powershell.exe -NoProfile -STA -ExecutionPolicy RemoteSigned -File .\Test-SetupUI.ps1
```

Build writes `WorkspaceDesktop-Setup.exe` to the root. Verification reads the embedded resources. Running the release installer changes the current profile. Use the lab tests for development. They share registry and synchronization names, so keep the suites sequential. See [lab isolation and cleanup](docs/Safety.md#tests).

For changes to setup, recovery or stored data, follow the [upgrade test guide](docs/Updates.md#reproducing-the-upgrade-tests). It requires four historical source archives outside the checkout. If unavailable, identify the untested cases in the pull request. For documentation-only changes, check links and examples. Preview both languages when changing the guides.

## Protect existing folders

Use throwaway data. Exercise name collisions, missing targets and interrupted operations. Check that the intended folder identity survives a rename, that unrelated entries stay untouched and that rollback preserves settings and history. Never recursively delete a junction target as part of cleanup. Keep previous data formats readable or include a tested migration and recovery plan.

## Submit a focused change

Keep implementation, tests and documentation for one outcome together. Write a short English commit subject explaining the change. Review the staged diff for secrets, local paths and generated files. Leave release binaries, tags and signing to the maintainer.

Update English and Russian strings together, including installer text. Check the [accessibility guide](ACCESSIBILITY.md). In the pull request, describe the user impact, tests performed and remaining limitations.
