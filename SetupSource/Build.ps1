param([switch]$Lab,[switch]$Preview)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $PSScriptRoot
$cs="$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$target='winexe'
$exe='..\WorkspaceDesktop-Setup.exe'
if($Preview){
 if($Lab){throw 'Choose one build type'}
 [void][IO.Directory]::CreateDirectory((Join-Path $PSScriptRoot '..\dist\GitGuardPreview'))
 $exe='..\dist\GitGuardPreview\WorkspaceDesktop-Setup.exe'
}
$flags=@()
if(!(Test-Path -LiteralPath $cs)){throw 'Требуется компилятор .NET Framework x64.'}
if($Lab){
 $target='exe'
 $exe='Lab.exe'
 $flags+= '/define:LAB'
}
if($Lab -and (!$env:WDTest -or !(Test-Path -LiteralPath "$env:WDTest\DesktopDirectory"))){throw 'Укажите тестовую папку WDTest'}
$meta=[IO.File]::ReadAllText("$PSScriptRoot\Upgrade.ps1")
$code=[IO.File]::ReadAllText("$PSScriptRoot\Setup.cs")
$release=[regex]::Match($meta,"(?m)^\`$releaseName='([^']+)'").Groups[1].Value
$number=[regex]::Match($meta,'(?m)^\$releaseBuild=(\d+)').Groups[1].Value
if(!$number -or [int]$number -lt 5 -or $release -notmatch '^\d+\.\d+\.\d+$' -or
   !$code.Contains('AssemblyVersion("'+$release+'.0")') -or !$code.Contains('AssemblyInformationalVersion("'+$release+'")')){throw 'Release metadata mismatch'}
$resources=@('/resource:..\LICENSE,LICENSE')
$native=(& "$PSScriptRoot\..\GitGuard\Build.ps1" -Installed | Select-Object -Last 1)
& $cs /nologo /target:winexe /platform:x64 /optimize+ /win32icon:Workspace.ico /r:System.Windows.Forms.dll "/out:$native\WorkspaceLauncher.exe" WorkspaceLauncher.cs
if($LASTEXITCODE){throw 'Launcher compilation failed'}
foreach($file in @{'WorkspaceLauncher.exe'='WorkspaceLauncher.exe';'GitGuard8.dll'='Probe.dll';'GitInspect.exe'='Inspect.exe'}.GetEnumerator()){
 $bin=Join-Path $native $file.Value
 if(!$Lab){Copy-Item -LiteralPath $bin -Destination "$PSScriptRoot\Payload-$($file.Key)" -Force}
 $resources+="/resource:$bin,$($file.Key)"
}
foreach($n in 'GitGuard.ps1','Install.ps1','WorkspaceDesktop.ps1','Places.ps1','Language.ps1','Upgrade.ps1'){
 $src=if($n -in 'Install.ps1','Upgrade.ps1'){$n}else{"..\WorkspaceDesktop\$n"}
 $s=[IO.File]::ReadAllText((Resolve-Path -LiteralPath $src).Path)
 if($n -eq 'Install.ps1'){$s=$s.Replace('# include:move',[IO.File]::ReadAllText("$PSScriptRoot\Move.ps1"))}
 if($Lab){
  if($n -eq 'GitGuard.ps1'){
   $s=$s.Replace('Software\Classes\CLSID\','Software\WorkspaceTest78091\Class.').Replace('Software\Classes\Directory\shellex\CopyHookHandlers\','Software\WorkspaceTest78091\Hook.')
   if($s.Contains('Software\Classes\')){throw 'Unisolated GitGuard'}
  }
  if($n -eq 'Upgrade.ps1'){
   $s=$s.Replace('67ECD52535208E3D0F896ABADB5DD16CB1C793F8A4AF8594F2501865C35AF1BF','917FEB4DF6CEB9F238FB2F36FB832E740AAF929391FCA050337EFECE3AE40E77')
   $s=$s.Replace('E01A1550392D904EC2427FE1178D2CDE1DCE25C9C4CD0CCD065BB1AAAE28E525','863AD6AC7AF83B77CB724D9CF18066041EB7A932D7304A3151C42960062307F2')
   $s=$s.Replace('EA8EE74BDF619D44AEEDEB1530E1EAC23400F4DA15092281889E35A00FF32334','CAD2A47CD23F19370094E2B2DA485D464DC1C400BF6ABE9DD58F7ED7F72DE8F6')
   $s=$s.Replace('CAAF0127396520D4A5544D9A6BC5AE610374A96A9A68DEE7537210B6743C9C70','D71BC1290058C26AFF8D36672B24724A24A05831F4868A7D14056C6E3D62FE85')
   $s=$s.Replace('B56119BA3C27FC1C0A6C35FC4DD2A4ABBAE2136A948ED46284AB5DD158429DAD','3EF5A19E7E2A9511382C118F49BC19FFF0AA4EAD7C3284B469F7B3628693E068')
   foreach($point in 'payload','metadata','watch'){
    $s=$s.Replace("# lab:$point",('if($env:WDUpdateFault -eq ''' + $point + '''){throw "TestFault"}'))
   }
   $s=$s.Replace('# lab:interrupt','if($env:WDUpdateFault -eq "interrupt"){exit 43}')
  }
  $s=$s.Replace('# lab:copyVolume','if($env:WDTestCross -eq "1"){$cross=$true}')
  foreach($point in 'freshFiles','freshShell','freshWatch','freshGuard','moveRoot','moveState'){
   $s=$s.Replace("# lab:$point",('if($env:WDUpdateFault -eq ''' + $point + '''){exit 43}'))
  }
  foreach($point in 'probe','post'){
   $s=$s.Replace("# lab:$point",('if($env:WDUpdateFault -eq ''' + $point + '''){throw "TestFault"}'))
  }
  if($n -eq 'Places.ps1'){
   $s=$s.Replace('if($script:wdLab)','if($true)')
   $probe='if($env:WDLauncherProbe -eq "History"){$form.add_Shown({if($form.Visible){[IO.File]::WriteAllText("$env:WDTest\Shown.txt",$form.Text)};$form.Close()})}'
   $s=$s.Replace('  [void]$form.ShowDialog()',($probe+[Environment]::NewLine+'  [void]$form.ShowDialog()'))
  }
  if($n -eq 'WorkspaceDesktop.ps1'){
   $probe=@'
if($env:WDLauncherProbe -eq $Action){
 Add-Type -Namespace Lab -Name ConsoleProbe -MemberDefinition '[System.Runtime.InteropServices.DllImport("kernel32.dll")] public static extern System.IntPtr GetConsoleWindow();'
 [IO.File]::WriteAllLines("$env:WDTest\$Action.txt",[string[]]@([Lab.ConsoleProbe]::GetConsoleWindow().ToString(),$Folder))
}
'@
   $s=$s.Replace('function Fail(',($probe+[Environment]::NewLine+'function Fail('))
  }
  $s=$s.Replace("Join-Path `$HOME 'workspace'","Join-Path `$env:WDTest 'workspace'").Replace("Join-Path `$env:LOCALAPPDATA 'WorkspaceDesktop'","Join-Path `$env:WDTest 'WorkspaceDesktop'")
  foreach($name in 'DesktopDirectory','CommonDesktopDirectory','Startup'){
   $s=$s.Replace("[Environment]::GetFolderPath('$name')","(Join-Path `$env:WDTest '$name')")
  }
  $s=$s.Replace('Software\Classes\Directory\shell\WorkspaceDesktop.','Software\WorkspaceTest78091\Menu.').Replace('Local\Workspace','Local\SandboxWD78091')
  if($s -match 'Software\\Classes\\Directory\\shell\\WorkspaceDesktop|Local\\Workspace|GetFolderPath\(|\$HOME\b|\$env:LOCALAPPDATA'){throw "Не удалось изолировать $n"}
  $s=$s.Replace(' $state=New-ReleaseState $null'," if(`$env:WDTestFail){throw 'IntentionalRollback'}`n `$state=New-ReleaseState `$null")
 }
 [void][scriptblock]::Create($s)
 [IO.File]::WriteAllText("$PSScriptRoot\Payload-$n",$s,[Text.UTF8Encoding]::new($true))
 $resources+="/resource:Payload-$n,$n"
}
& $cs /nologo /win32icon:Workspace.ico /optimize+ /platform:x64 /codepage:65001 "/target:$target" "/out:$exe" @flags @resources /r:System.Windows.Forms.dll /r:System.Drawing.dll /r:Microsoft.VisualBasic.dll Setup.cs
if($LASTEXITCODE){throw 'Compilation failed'}