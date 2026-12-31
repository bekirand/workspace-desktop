[CmdletBinding()]
param(
    [string]$Path,
    [string]$Tag,
    [switch]$ReleasePackage,
    [switch]$Signed
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
if (!$Path) { $Path = Join-Path $root 'WorkspaceDesktop-Setup.exe' }
$exe = Get-Item -LiteralPath $Path
if ($exe.Name -cne 'WorkspaceDesktop-Setup.exe' -or ($exe.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Expected a regular WorkspaceDesktop-Setup.exe'
}
[xml]$config = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $PSScriptRoot 'artifact-configuration.xml')
$ns = [Xml.XmlNamespaceManager]::new($config.NameTable)
$ns.AddNamespace('sp','http://signpath.io/artifact-configuration/v1')
$pe = $config.SelectSingleNode('/sp:artifact-configuration/sp:zip-file/sp:pe-file',$ns)
if (!$pe -or !$pe.SelectSingleNode('sp:authenticode-sign',$ns) -or $config.SelectNodes('//*').Count -ne 4) {
    throw 'Expected one EXE signing rule in one ZIP'
}
$info = $exe.VersionInfo
if ($info.ProductVersion -notmatch '^\d+\.\d+\.\d+$' -or $info.FileVersion -cne ($info.ProductVersion + '.0') -or
    $info.ProductName -cne 'Workspace Desktop' -or $info.CompanyName -cne '@bekirand' -or
    $info.OriginalFilename -cne $exe.Name -or ($Tag -and $Tag -cne ('v' + $info.ProductVersion))) {
    throw 'Release identity or version mismatch'
}
$fields = @{
    'path' = $exe.Name
    'product-name' = $info.ProductName
    'product-version' = $info.ProductVersion
    'file-version' = $info.FileVersion
    'company-name' = $info.CompanyName
    'original-filename' = $info.OriginalFilename
}
foreach ($key in $fields.Keys) {
    if ($pe.GetAttribute($key) -cne $fields[$key]) { throw "Invalid SignPath restriction: $key" }
}
$sig = Get-AuthenticodeSignature -LiteralPath $exe.FullName
if ($Signed) {
    if ($sig.Status -ne 'Valid' -or !$sig.TimeStamperCertificate -or
        $sig.SignerCertificate.GetNameInfo([Security.Cryptography.X509Certificates.X509NameType]::SimpleName,$false) -cne 'SignPath Foundation') {
        throw 'Missing trusted, timestamped SignPath Foundation signature'
    }
} elseif ($sig.Status -ne 'NotSigned') { throw 'Expected unsigned build input' }

# Read resources in memory without starting setup.
$assembly = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes($exe.FullName))
$resources = @{
    'GitGuard.ps1' = 'WorkspaceDesktop\GitGuard.ps1'
    'GitGuard8.dll' = 'SetupSource\Payload-GitGuard8.dll'
    'WorkspaceLauncher.exe' = 'SetupSource\Payload-WorkspaceLauncher.exe'
    'GitInspect.exe' = 'SetupSource\Payload-GitInspect.exe'
    'LICENSE' = 'LICENSE'
    'Install.ps1' = 'SetupSource\Install.ps1'
    'Upgrade.ps1' = 'SetupSource\Upgrade.ps1'
    'WorkspaceDesktop.ps1' = 'WorkspaceDesktop\WorkspaceDesktop.ps1'
    'Places.ps1' = 'WorkspaceDesktop\Places.ps1'
    'Language.ps1' = 'WorkspaceDesktop\Language.ps1'
}
if ($assembly.GetManifestResourceNames().Count -ne $resources.Count) { throw 'Unexpected resource count' }
foreach ($name in $resources.Keys) {
    $stream = $assembly.GetManifestResourceStream($name)
    if (!$stream) { throw "Missing resource: $name" }
    if ($name -match '\.(exe|dll)$') {
        try {
            $hash = (Get-FileHash -InputStream $stream -Algorithm SHA256).Hash
            if ($ReleasePackage) {
                # Signed release tree records the exact embedded binaries. A clean
                # checkout has no compiler output and rebuilds have new metadata.
                $expected = @(Get-Content -LiteralPath "$PSScriptRoot\payload-sha256.txt" |
                    Where-Object { $_ -cmatch ('^[0-9a-f]{64}  '+[regex]::Escape($name)+'$') })
                if ($expected.Count -ne 1) { throw "Missing or duplicate payload hash: $name" }
                $binaryHash = $expected[0].Substring(0,64)
            } else {
                $binaryHash = (Get-FileHash -LiteralPath (Join-Path $root $resources[$name])).Hash
            }
            if ($hash -ne $binaryHash) { throw "Binary mismatch: $name" }
        } finally { $stream.Dispose() }
        continue
    }
    $reader = [IO.StreamReader]::new($stream)
    try {
        $source = [IO.File]::ReadAllText((Join-Path $root $resources[$name]))
        if ($name -eq 'Install.ps1') {
            $source = $source.Replace('# include:move',[IO.File]::ReadAllText((Join-Path $root 'SetupSource\Move.ps1')))
        }
        if (![string]::Equals($reader.ReadToEnd(),$source,[StringComparison]::Ordinal)) { throw "Resource mismatch: $name" }
    } finally { $reader.Dispose() }
}
Get-FileHash -LiteralPath $exe.FullName -Algorithm SHA256
