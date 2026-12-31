$ErrorActionPreference='Stop'
Set-Location -LiteralPath $PSScriptRoot
$env:WDTest=Join-Path ([IO.Path]::GetTempPath()) ('Test-'+[guid]::NewGuid().ToString('N'))
$labKey=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\WorkspaceTest78091')
if($labKey -and ($labKey.SubKeyCount -or $labKey.ValueCount)){throw 'Тестовая ветка уже занята'}
$b=$env:WDTest
$d="$b\DesktopDirectory"
$r="$b\workspace"
$x="$b\WorkspaceDesktop"
$ps="$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
function Invoke-WD($a,$p){
 & $ps -NoProfile -STA -ExecutionPolicy RemoteSigned -File "$x\WorkspaceDesktop.ps1" -Action $a -Folder $p -TestMode
 if($LASTEXITCODE){throw "failed $a"}
}
function Invoke-Menu($verb,$folder){
 $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey("Software\WorkspaceTest78091\Menu.$verb\command")
 try{$line=$key.GetValue('')}finally{$key.Close()}
 $launcher="$x\WorkspaceLauncher.exe"
 if($line -cne ('"'+$launcher+'" '+$verb+' "%1"')){throw "Unexpected command: $verb"}
 $saved=$env:WDLauncherProbe
 try{
  $env:WDLauncherProbe=$verb
  $p=Start-Process -FilePath $launcher -ArgumentList ($verb+' "'+$folder+'"') -PassThru
  if(!$p.WaitForExit(30000) -or $p.ExitCode -ne 0){throw "Launcher failed: $verb"}
  $report=[IO.File]::ReadAllLines("$b\$verb.txt")
  Check-WD ($report[0] -eq '0' -and $report[1] -ceq $folder) "$verb without console, literal folder"
 }finally{$env:WDLauncherProbe=$saved}
}
function Check-WD([bool]$ok,$title){if(!$ok){throw $title};"PASS $title"}
foreach($n in 'DesktopDirectory','CommonDesktopDirectory','Startup','workspace\Drafts'){[void][IO.Directory]::CreateDirectory((Join-Path $env:WDTest $n))}
[IO.File]::WriteAllText("$r\Drafts\existing.txt",'keep')
& .\SetupSource\Build.ps1 -Lab
Set-Location -LiteralPath $PSScriptRoot
. .\WorkspaceDesktop\Language.ps1
function Test-Labels($mode){
 $text=Get-WDStrings $mode
 foreach($verb in 'Show','Hide','History'){
  $k=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\WorkspaceTest78091\Menu.'+$verb)
  try{if(!$k -or $k.GetValue('MUIVerb') -cne $text[$verb]){return $false}}finally{if($k){$k.Close()}}
 }
 return ((Get-WDMode $x) -eq $mode)
}
Check-WD ((Get-WDStrings auto ru).Show -eq 'Показать на рабочем столе' -and (Get-WDStrings auto en).Show -eq 'Show on desktop' -and (Get-WDStrings auto fr).Show -eq 'Show on desktop') 'automatic display language'
$en=Get-WDStrings en ru
$ru=Get-WDStrings ru en
foreach($k in $en.Keys){
 if(!$en[$k] -or !$ru[$k] -or $en[$k] -match '[а-яё]' -or ([regex]::Matches($en[$k],'\{\d\}').Count -ne [regex]::Matches($ru[$k],'\{\d\}').Count)){throw "Translation $k"}
}
Check-WD ($ru.History -eq 'История расположений' -and $en.History -eq 'Location history') 'bilingual catalog'
& .\SetupSource\Lab.exe ui auto
Check-WD ($LASTEXITCODE -eq 0) 'setup language selector'
$env:WDUpdateFault=$null
$out=& .\SetupSource\Lab.exe diagnose en
$out
Check-WD ($LASTEXITCODE -eq 0 -and "$out" -match 'Compatibility' -and !(Test-Path $x) -and !(Get-ChildItem $b -Filter 'WD-Probe-*')) 'clean compatibility test'
$env:WDUpdateFault='probe'
$out=& .\SetupSource\Lab.exe
Check-WD ($LASTEXITCODE -ne 0 -and "$out" -match 'NTFS Junction' -and !(Test-Path $x) -and !(Get-ChildItem $b -Filter 'WD-Probe-*') -and !(Test-Path "$b\Startup\WorkspaceDesktop Recovery.lnk")) 'preflight refusal'
$env:WDUpdateFault='post'
$out=& .\SetupSource\Lab.exe
Check-WD ($LASTEXITCODE -ne 0 -and "$out" -match 'TestFault' -and !(Test-Path $x) -and !(Get-ChildItem $d -Force) -and !(Get-ChildItem "$b\Startup" -Force) -and !(Test-Labels auto)) 'post-install rollback'
$env:WDUpdateFault=$null
$env:WDTestFail='1'
$out=& .\SetupSource\Lab.exe
$out
Check-WD (($out -join ' ').Contains('IntentionalRollback') -and !(Test-Path $x) -and @((Get-ChildItem $d -Force)).Count -eq 0 -and [IO.File]::ReadAllText("$r\Drafts\existing.txt") -eq 'keep') 'rollback'
$env:WDTestFail=$null
[IO.Directory]::Move($r,"$b\prior")

& .\SetupSource\Lab.exe
Check-WD (Test-Path "$x\Installed-WD1.json") 'install'
Check-WD (Test-Labels auto) 'automatic Explorer labels'
$out=& .\SetupSource\Lab.exe diagnose ru
$out
Check-WD ($LASTEXITCODE -eq 0 -and (Test-Labels auto)) 'diagnose enabled installation'
$startupFile="$b\Startup\WorkspaceDesktop Recovery.lnk"
[IO.File]::Move($startupFile,"$b\hold.lnk")
try{
 $out=& .\SetupSource\Lab.exe diagnose en
 Check-WD ($LASTEXITCODE -ne 0 -and !(Test-Path $startupFile) -and (Test-Labels auto)) 'detect missing startup without repairing it'
}finally{[IO.File]::Move("$b\hold.lnk",$startupFile)}
& .\SetupSource\Lab.exe language en
Check-WD ($LASTEXITCODE -eq 0 -and (Test-Labels en) -and (Test-Path "$x\Installed-WD1.json")) 'English without disabling'
& .\SetupSource\Lab.exe ui en
Check-WD ($LASTEXITCODE -eq 0) 'setup remembers English'
& .\SetupSource\Lab.exe language ru
Check-WD ($LASTEXITCODE -eq 0 -and (Test-Labels ru)) 'Russian without disabling'
& .\SetupSource\Lab.exe language auto
Check-WD ($LASTEXITCODE -eq 0 -and (Test-Labels auto)) 'return to automatic'
& .\SetupSource\Lab.exe language en
Check-WD ((Test-Path -LiteralPath $r) -and @(Get-ChildItem -LiteralPath $r -Force).Count -eq 0) 'empty workspace'
Check-WD (@(Get-ChildItem -LiteralPath $d -Force).Count -eq 1 -and (Test-Path "$d\00. Workspace.lnk")) 'only navigation shortcut'
[IO.Directory]::Move("$b\prior\Drafts","$r\Drafts")
[void][IO.Directory]::CreateDirectory("$r\Archive")
[void][IO.Directory]::CreateDirectory("$r\work")
Invoke-WD Show "$r\work"
Check-WD (@((Get-Item -LiteralPath "$d\work").Target)[0] -eq "$r\work") 'top-level name unchanged'
Invoke-Menu Hide "$d\work"
Check-WD ([bool]((Get-Item -LiteralPath "$d\work" -Force).Attributes -band 2)) 'launcher hides junction'
[void][IO.Directory]::CreateDirectory("$r\Drafts\Имя [12]")
Invoke-Menu Show "$r\Drafts\Имя [12]"
Invoke-Menu History "$d\Имя [12]"
Check-WD ([IO.File]::ReadAllText("$b\Shown.txt") -ceq $en.History) 'visible history dialog'
Check-WD (@((Get-Item -LiteralPath "$d\Имя [12]").Target)[0] -eq "$r\Drafts\Имя [12]") 'literal brackets'
$p="$r\Drafts\Проект 91"
[void][IO.Directory]::CreateDirectory($p)
[IO.File]::WriteAllText("$p\test.txt","audit")
Invoke-WD Show $p
Rename-Item -LiteralPath "$d\Проект 91" -NewName 'Новый [91]'
Start-Sleep -Milliseconds 1800
Check-WD ([IO.File]::ReadAllText("$d\Проект 91\test.txt") -eq 'audit') 'F2'
[IO.Directory]::Move($p,"$r\Archive\Moved")
Start-Sleep -Milliseconds 1800
Check-WD ([IO.File]::ReadAllText("$p\test.txt") -eq 'audit' -and [IO.File]::ReadAllText("$d\Новый [91]\test.txt") -eq 'audit') 'move'
Invoke-WD Hide "$d\Новый [91]"
Invoke-WD Show "$r\Archive\Moved"
$rows=Invoke-WD History "$r\Archive\Moved"
Check-WD ((Test-Labels en) -and ($rows -join ' ') -match 'Original Current location' -and ($rows -join ' ') -match 'Previous path') 'history language switch and watcher refresh'
Check-WD (!((Get-Item -LiteralPath "$d\Новый [91]" -Force).Attributes -band 2)) 'retain name'
& .\SetupSource\Lab.exe remove
Check-WD ((Test-Path "$x\Disabled-WD1.json") -and !(Test-Path "$b\Startup\WorkspaceDesktop Recovery.lnk")) 'disable'
& .\SetupSource\Lab.exe ui en
Check-WD ($LASTEXITCODE -eq 0) 'disabled setup remembers English'
foreach($n in 'History.json','WorkspacePaths.json'){[IO.File]::WriteAllText("$x\$n",'{bad')}
& .\SetupSource\Lab.exe
Check-WD (Test-Path "$x\Installed-WD1.json") 're-enable'
Check-WD (Test-Labels en) 'language persists across re-enable'
Check-WD (@(Get-ChildItem $x -Filter '*.damaged-*').Count -eq 2) 'JSON recovery'

$repo="$r\Archive\Repo"
[void][IO.Directory]::CreateDirectory("$repo\inner")
# Windows PowerShell drops empty GIT_CONFIG_VALUE_* entries when spawning Git.
$init=[Diagnostics.ProcessStartInfo]::new((Get-Command git.exe).Source,('init -q "'+$repo+'"'))
$init.UseShellExecute=$false
$init.EnvironmentVariables['GIT_CONFIG_COUNT']='0'
$init.EnvironmentVariables['GIT_CONFIG_GLOBAL']='NUL'
$init.EnvironmentVariables['GIT_CONFIG_NOSYSTEM']='1'
$proc=[Diagnostics.Process]::Start($init)
$proc.WaitForExit()
if($proc.ExitCode){throw 'git'}
Invoke-WD Show "$repo\inner"
[IO.Directory]::Move("$repo\inner","$repo\renamed")
Start-Sleep -Milliseconds 1800
Check-WD (!(Test-Path -LiteralPath "$repo\inner") -and @((Get-Item -LiteralPath "$d\inner").Target)[0] -eq "$repo\renamed") 'git rename'
$jj=Get-Item -LiteralPath "$d\inner"
if($jj.LinkType -ne 'Junction' -or $jj.Parent.FullName -ne $d -or @($jj.Target)[0] -ne "$repo\renamed"){throw 'wrong test pointer'}
[IO.Directory]::Delete($jj.FullName,$false)
Start-Sleep -Milliseconds 1800
Check-WD ([bool]((Get-Item -LiteralPath "$d\inner" -Force).Attributes -band 2)) 'delete'
[void][IO.Directory]::CreateDirectory("$r\Archive\collision")
[void][IO.Directory]::CreateDirectory("$d\collision")
[IO.File]::WriteAllText("$d\collision\keep.txt",'keep')
& $ps -NoProfile -ExecutionPolicy RemoteSigned -File "$x\WorkspaceDesktop.ps1" -Action Show -Folder "$r\Archive\collision" -TestMode
Check-WD ($LASTEXITCODE -eq 1 -and [IO.File]::ReadAllText("$d\collision\keep.txt") -eq 'keep') 'name collision'
& .\SetupSource\Lab.exe remove
Check-WD (Test-Path "$x\Disabled-WD1.json") 'stop'
$out=& .\SetupSource\Lab.exe diagnose en
Check-WD ($LASTEXITCODE -eq 0 -and "$out" -match 'disabled' -and !(Test-Path "$b\Startup\WorkspaceDesktop Recovery.lnk")) 'diagnose disabled installation'
$env:WDUpdateFault='post'
$out=& .\SetupSource\Lab.exe
Check-WD ($LASTEXITCODE -ne 0 -and "$out" -match 'TestFault' -and (Test-Path "$x\Disabled-WD1.json") -and !(Test-Path "$x\Installed-WD1.json")) 're-enable rollback'
$env:WDUpdateFault=$null
foreach($n in 'History.json','History.json.bak'){[IO.File]::WriteAllText("$x\$n",'{bad')}
$out=& .\SetupSource\Lab.exe diagnose en
Check-WD ($LASTEXITCODE -ne 0 -and "$out" -match 'History.json' -and [IO.File]::ReadAllText("$x\History.json") -eq '{bad' -and (Test-Path "$x\Disabled-WD1.json")) 'diagnose corrupt history without changes'
& .\SetupSource\Lab.exe
Check-WD ((Test-Path "$x\Disabled-WD1.json") -and !(Test-Path "$b\Startup\WorkspaceDesktop Recovery.lnk") -and [IO.File]::ReadAllText("$x\History.json") -eq '{bad' -and [IO.File]::ReadAllText("$r\Archive\Moved\test.txt") -eq 'audit') 'both copies invalid'


$empty=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\WorkspaceTest78091')
if($empty -and !$empty.SubKeyCount -and !$empty.ValueCount){
 $empty.Close()
 [Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey('Software\WorkspaceTest78091',$false)
}
"Test directory $b"
