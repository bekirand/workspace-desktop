# Run in a clean checkout of the signed 1.1.0 tag with SSH trust configured.
[CmdletBinding()]
param([string]$Directory)
if (!$Directory) { $Directory = Join-Path $PSScriptRoot '..\dist\v1.1.0' }
$ErrorActionPreference = 'Stop'
$Directory = (Resolve-Path -LiteralPath $Directory).Path
$root = Split-Path -Parent $PSScriptRoot
$tag = 'v1.1.0'
$installer = 'WorkspaceDesktop-Setup.exe'
$source = 'WorkspaceDesktop-1.1.0-source.zip'
$prefix = 'workspace-desktop-1.1.0/'
function Read-GitOutput {
    $result = & git -C $root @args
    if ($LASTEXITCODE) { throw "Git failed: $args" }
    $result
}
$ref = "refs/tags/$tag"
Read-GitOutput verify-tag $ref
if ((Read-GitOutput rev-parse HEAD) -cne (Read-GitOutput rev-parse "$ref^{commit}")) {
    throw 'HEAD does not match the release tag'
}
Read-GitOutput verify-commit HEAD
Read-GitOutput diff --quiet HEAD --
$tagText = @(Read-GitOutput cat-file tag $ref)
$items = @(Get-ChildItem -LiteralPath $Directory -Force)
$expected = @($installer,$source,'LICENSE','SHA256SUMS')
if ($items.Count -ne $expected.Count) { throw 'Unexpected release file count' }
foreach ($item in $items) {
    if ($item.Name -cnotin $expected -or $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
        throw "Unexpected release item: $($item.Name)"
    }
}
$manifest = @(Get-Content -LiteralPath (Join-Path $Directory 'SHA256SUMS'))
if ($manifest.Count -ne 2) { throw 'Expected two checksum entries' }
foreach ($name in $installer,$source) {
    $digest = (Get-FileHash -LiteralPath (Join-Path $Directory $name) -Algorithm SHA256).Hash
    $line = $digest.ToLowerInvariant() + '  ' + $name
    if ($line -cnotin $manifest -or $line -cnotin $tagText) { throw "Checksum mismatch: $name" }
    if ($name -eq $installer -and $line -cne [IO.File]::ReadAllText("$root\SHA256SUMS").TrimEnd()) {
        throw 'Tagged installer checksum mismatch'
    }
}
if ((Get-FileHash -LiteralPath (Join-Path $Directory 'LICENSE')).Hash -ne (Get-FileHash -LiteralPath "$root\LICENSE").Hash) {
    throw 'License mismatch'
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$files = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
foreach ($file in (Read-GitOutput ls-tree -r --name-only HEAD)) { [void]$files.Add($prefix + $file) }
$zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $Directory $source))
try {
    foreach ($entry in $zip.Entries) {
        if (!$files.Remove($entry.FullName)) { throw "Unexpected or duplicate entry: $($entry.FullName)" }
        $path = Join-Path $root $entry.FullName.Substring($prefix.Length)
        $stream = $entry.Open()
        try { $actual = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash }
        finally { $stream.Dispose() }
        if ($actual -ne (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash) { throw "Source mismatch: $path" }
    }
    if ($files.Count) { throw 'Incomplete source ZIP' }
} finally { $zip.Dispose() }
& "$PSScriptRoot\Verify-Installer.ps1" -Path (Join-Path $Directory $installer) -Tag $tag -ReleasePackage
"PASS $tag release package"
