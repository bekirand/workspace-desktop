# Signing setup for maintainers

**Inactive for 1.1.0.** The [regular workflow](../.github/workflows/build.yml) builds and verifies the unsigned installer without signing credentials. [github-actions.yml](github-actions.yml) is a template outside the workflow directory. No part of this setup publishes a release.

## Before applying

1. Check the [Foundation conditions](https://signpath.org/terms). A maintained public project, an existing release of the EXE and evidence of real adoption are needed. Keep the MIT license, installation warnings, [removal instructions](../UNINSTALL.md) and [privacy policy](../PRIVACY.md) current.
2. Keep the exact link label **Code signing policy** on the repository and every download page. For GitHub Releases, use a full link to CODE_SIGNING.md in the matching tag. Confirm the repository URL first.
3. Enforce MFA for all team members. Protect the main branch and release tags, require review of outside changes and restrict who can update workflows and issue releases. CODEOWNERS routes requests but does not enforce these controls. Record actual role changes in the [policy](../CODE_SIGNING.md).
4. The following credit is reserved for use **only after acceptance and activation**. Add it to the policy for releases that actually use the service.

> Free code signing provided by [SignPath.io](https://signpath.io/), certificate by [SignPath Foundation](https://signpath.org/)

## After approval, for a new version

1. Follow [GitHub integration](https://docs.signpath.io/trusted-build-systems/github). Connect the approved public repository and GitHub-hosted runners. Require origin verification, the reviewed signing workflow, protected stable tags, **manual approval** and a submitter-only token. Review the exact build, commit, test logs and unsigned hash in the signing request. Reject requests outside this process.
2. Bump the release and build following [Updates](../docs/Updates.md). Match the three-part ProductVersion and four-part FileVersion in [artifact-configuration.xml](artifact-configuration.xml) to the EXE. Import and validate the rules in SignPath for each version. The Actions ZIP must contain only the root-level installer. The XML limits signing to that PE file. Never submit the source ZIP. See the [schema examples](https://docs.signpath.io/artifact-configuration/examples) and [metadata reference](https://docs.signpath.io/artifact-configuration/reference).
3. Review the action revisions, replace the SignPath v3 reference with a verified full commit SHA and confirm the exact owner/repository guard. Configure the protected GitHub environment `signpath-release` with release-tag restrictions, the secret `SIGNPATH_API_TOKEN` and variables `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG`, `SIGNPATH_POLICY_SLUG` and `SIGNPATH_CONFIG_SLUG`. Never place credentials in the repository or ordinary build jobs.
4. Only after these checks, copy the template into the workflows directory on the default branch and the next release revision. Enable the repository variable `SIGNPATH_ENABLED=true`. Manually dispatch on a protected version tag and repeat its name. The template excludes v1.1.0. Confirm provider-side approval and certificate identity in a controlled trial before production use.
5. The final job checks the returned signature, timestamp, publisher, resources and metadata. If the certificate differs from the expected Foundation identity, investigate with the provider. Keep signing disabled on failure. Review the verified artifact independently before publishing.

## Checksums and immutable tags

The signed EXE has a new hash. For future service-signed releases, keep final hashes outside the source snapshot. Remove the old tracked installer checksum and update the README and verification instructions **before** creating the new tag. Tag the reviewed source once, sign the resulting installer, add the source ZIP hash to the final SHA256SUMS and sign that manifest separately with the maintainer's release key. Never move a public tag to insert a later checksum. Download the exact verified binary rather than rebuilding it. Keep unsigned CI builds out of release assets.

To check the unsigned build locally, run from the project root in Windows PowerShell 5.1.

```powershell
& .\SetupSource\Build.ps1
Set-Location ..
& .\signing\Verify-Installer.ps1 -Tag v1.1.0
```

The build script changes the working directory to SetupSource. The verification script reads the compiled resources without launching setup. Run the separate baseline and upgrade suites before a release.

## Check the 1.1.0 release package

Use a clean checkout of the signed tag with an independently trusted SSH allowed-signers file. Put only the release EXE, the named source ZIP, LICENSE and the two-entry SHA256SUMS in one directory. Keep preview builds and GitHub's automatic source archives outside it.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\signing\Verify-Release.ps1 -Directory .\dist\v1.1.0
```

This checks the tag and commit signatures, compares both downloads with the signed checksums, matches the ZIP to the tracked files and verifies the installer resources. The release check compares embedded GitGuard DLL, inspector and launcher hashes to `payload-sha256.txt` in the signed tree. Before tagging a new release, refresh all three entries from the verified build outputs `SetupSource/Payload-GitGuard8.dll`, `SetupSource/Payload-GitInspect.exe` and `SetupSource/Payload-WorkspaceLauncher.exe`. Use the original release EXE for this step. A fresh build has different compiler metadata.
