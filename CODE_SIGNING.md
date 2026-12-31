# Code signing policy

**Workspace Desktop 1.1.0 ships without a Windows Authenticode signature.** The maintainer signs the Git commit and annotated tag with SSH. The tag records SHA-256 values for the installer and source ZIP. A Git signature does not establish a Windows publisher.

[Privacy policy](PRIVACY.md) · [Report a concern](SECURITY.md) · [Release notes](CHANGELOG.md)

## Who can sign

| Responsibility | Maintainer |
| --- | --- |
| Author and committer | [@bekirand](https://github.com/bekirand) |
| Reviewer of outside contributions | [@bekirand](https://github.com/bekirand) |
| Release and signing approver | [@bekirand](https://github.com/bekirand) |

One maintainer currently holds all three roles. Contributors have no signing privileges. Every outside change requires maintainer review before merge, including changes to workflows, build scripts and installer resources. Every signing request requires a separate manual decision by the approver. Anyone with repository write or signing access must use multi-factor authentication on GitHub and on their signing account.

## Release controls

- Only this project's installer built from reviewed source is eligible. Never submit local uploads, pull request builds, third-party binaries, test installers or a previously published version for signing.
- Review the release diff, signed source revision, build logs, test results and exact artifact before approval. For a future signing service, require a GitHub-hosted build with verifiable origin, an approved repository and protected version tag, and enforced file metadata. Reject unexpected files or mismatches.
- Verify the result before publishing. Compute final checksums after signing. Release changed binaries under a new version. Keep the original artifacts available for comparison.
- Pause signing if a credential, build or release may be compromised. Investigate reports with the signing provider and notify users of affected versions and corrective steps.

## Verify version 1.1.0

Download `WorkspaceDesktop-Setup.exe`, `WorkspaceDesktop-1.1.0-source.zip` and `SHA256SUMS` from the [1.1.0 release](https://github.com/bekirand/workspace-desktop/releases/tag/v1.1.0). GitHub also generates a download called **Source code (zip)**. Its packaging differs, so use the named ZIP for this check.

Run the commands below in the download folder. Compare both hashes with the release manifest and the signed tag message. The [checksum in the repository](SHA256SUMS) covers only the distributed EXE. Stop if any expected value differs. Local builds can have different hashes because the .NET Framework compiler generates fresh module identifiers and timestamps.

```powershell
Get-FileHash -Algorithm SHA256 -LiteralPath .\WorkspaceDesktop-Setup.exe
Get-FileHash -Algorithm SHA256 -LiteralPath .\WorkspaceDesktop-1.1.0-source.zip
```

With a trusted SSH allowed-signers file configured in Git, run `git verify-tag v1.1.0` and `git verify-commit "v1.1.0^{}"` in the repository. Confirm the maintainer's signing key independently. The [release preparation guide](signing/README.md) describes the inactive SignPath integration. No signing provider is attached to this release.
