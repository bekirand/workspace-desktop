param([switch]$Installed,[switch]$PreviewUI)
$ErrorActionPreference='Stop'
$src=$PSScriptRoot
$dist=Join-Path (Split-Path $src) 'dist\GitGuard'
$run=Join-Path $dist ('run-'+[guid]::NewGuid().ToString('N').Substring(0,10))
[void][IO.Directory]::CreateDirectory($run)
$vs=& "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if(!$vs){throw 'Visual Studio C++ x64 required'}
Push-Location -LiteralPath $run
try{
 $vc=Join-Path $vs 'Common7\Tools\Launch-VsDevShell.ps1'
 & $vc -Arch amd64 -HostArch amd64 -SkipAutomaticLocation |Out-Host
 Set-Location -LiteralPath $run
 $flags=@('/nologo','/std:c++17','/W4','/WX','/utf-8','/O2','/MT','/EHsc','/guard:cf')
 if($Installed){$flags+='/DWD_INSTALLED'}
 & rc.exe /nologo /fo icon.res /i "$src\..\SetupSource" "$src\Icon.rc"
 if($LASTEXITCODE){throw 'Icon failed'}
 if($PreviewUI){
  & cl.exe @flags "$src\Preview.cpp" icon.res user32.lib gdi32.lib advapi32.lib dwmapi.lib /link /OUT:Preview.exe
  if($LASTEXITCODE){throw 'Preview build failed'}
  & .\Preview.exe
  if($LASTEXITCODE){throw 'Warning test failed'}
  Write-Output $run
  return
 }
 & cl.exe @flags /LD "$src\Hook.cpp" icon.res gdi32.lib advapi32.lib dwmapi.lib user32.lib ole32.lib uuid.lib /link /OUT:Probe.dll "/DEF:$src\Hook.def" /DYNAMICBASE /NXCOMPAT
 if($LASTEXITCODE){throw 'Probe failed'}
 if(!$Installed){
 & cl.exe @flags "$src\Exercise.cpp" user32.lib shell32.lib shlwapi.lib ole32.lib uuid.lib /link /OUT:Exercise.exe /DYNAMICBASE /NXCOMPAT
 if($LASTEXITCODE){throw 'Exercise failed'}
 }
 & "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:exe /codepage:65001 /platform:x64 /out:Inspect.exe "$src\Inspect.cs"
 if($LASTEXITCODE){throw 'Inspect failed'}
 if($Installed){Write-Output $run;return}
 Copy-Item -LiteralPath "$src\Session.ps1","$src\Test.ps1","$src\Test-Explorer.cmd" -Destination $run
 [IO.File]::WriteAllText("$run\Test-Explorer.cmd",[IO.File]::ReadAllText("$src\Test-Explorer.cmd"),[Text.Encoding]::ASCII)
 foreach($mode in 'Workspace','Stop','Cleanup'){
  $cmd=[IO.File]::ReadAllText("$src\Test-Explorer.cmd").Replace('-Mode Demo',"-Mode $mode")
  [IO.File]::WriteAllText("$run\$mode.cmd",$cmd,[Text.Encoding]::ASCII)
 }
 Write-Output $run
}finally{Pop-Location}
