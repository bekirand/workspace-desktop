param([string]$Other=[IO.Path]::GetTempPath(),[switch]$Built)
$ErrorActionPreference='Stop'
$env:WDTestCross=$env:WDTestFail=$env:WDUpdateFault=$null
$id=[guid]::NewGuid().ToString('N').Substring(0,10)
$base=Join-Path ([IO.Path]::GetTempPath()) "WDMove-$id"
$env:WDTest=$base
$registry='Software\WorkspaceTest78091'
$key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($registry)
if($key -and ($key.SubKeyCount -or $key.ValueCount)){throw 'Test registry busy'}
$app="$base\WorkspaceDesktop"
$desk="$base\DesktopDirectory"
$exe="$PSScriptRoot\SetupSource\Lab.exe"
$ws="$base\workspace"
$second="$base\Local Projects"
$third=Join-Path $Other "Архив проектов $id"
foreach($p in $desk,"$base\CommonDesktopDirectory","$base\Startup","$ws\Atlas","$ws\Second"){[void][IO.Directory]::CreateDirectory($p)}
if(!$Built){& "$PSScriptRoot\SetupSource\Build.ps1" -Lab}
function Invoke-LocalGit {
 $output=& git -c user.name=WDTest -c user.email=wdtest@example.invalid -c commit.gpgSign=false -c core.hooksPath=NUL @args
 if($LASTEXITCODE){throw "Git $args failed"}
 return $output
}
function Run-Setup{
 $out=(& $exe @args) -join ' '
 if($LASTEXITCODE){throw "Setup $args $out"}
 $out
}
function Check-Move($ok,$msg){if(!$ok){throw $msg};"PASS $msg"}
function Run-Action($action,$path){
 & "$PSHOME\powershell.exe" -STA -NoProfile -ExecutionPolicy RemoteSigned -File "$app\WorkspaceDesktop.ps1" -Action $action -Folder $path -TestMode
 if($LASTEXITCODE){throw $action}
}
"Lab $base -> $third"
$savedGit=@(Get-ChildItem Env: | Where-Object Name -like 'GIT_*')
try{
 foreach($entry in $savedGit){[Environment]::SetEnvironmentVariable($entry.Name,$null,'Process')}
 $env:GIT_CONFIG_GLOBAL='NUL'
 $env:GIT_CONFIG_NOSYSTEM='1'
 $env:GIT_ALLOW_PROTOCOL=''
 [IO.File]::WriteAllText("$ws\Atlas\data.txt",'keep')
 $gitRoot="$ws\Repo"
 $tree="$base\LinkedTree"
 Invoke-LocalGit init -q $gitRoot
 Invoke-LocalGit -C $gitRoot commit -q --allow-empty -m fixture
 Invoke-LocalGit -C $gitRoot worktree add -q -b localWD $tree
 [IO.File]::WriteAllText("$tree\only-here.txt",'keep')
 $tip=Invoke-LocalGit -C $tree rev-parse HEAD
 $null=Run-Setup normal en on $ws
 Run-Action Show "$ws\Atlas"
 Run-Action Show "$ws\Second"
 Run-Action Hide "$ws\Second"
 [IO.Directory]::Move("$ws\Atlas","$ws\Renamed")
 Run-Action Sync $ws
 Check-Move (Test-Path "$ws\Atlas\data.txt") 'initial alias'
 foreach($bad in "$ws\nested","$desk\bad",$base){
  $out=& $exe move en keep $bad
  Check-Move ($LASTEXITCODE -ne 0 -and (Test-Path "$ws\Atlas\data.txt")) "blocked $bad"
 }
 $env:WDUpdateFault='moveRoot'
 $out=& $exe move en keep $second
 $env:WDUpdateFault=$null
 Check-Move ($LASTEXITCODE -ne 0 -and (Test-Path "$app\Move.pending") -and (Test-Path "$second\Renamed\data.txt") -and !(Test-Path $ws)) 'interruption after rename'
 $file="$app\GitGuard.ps1"
 $original=[IO.File]::ReadAllBytes($file)
 try{
  [IO.File]::AppendAllText($file,'# changed')
  Check-Move ((Run-Setup inspect) -eq 'unknown|') 'changed payload blocks move recovery'
 }finally{[IO.File]::WriteAllBytes($file,$original)}
 Check-Move ((Run-Setup inspect) -eq 'finishmove|') 'recovery offered'
 Run-Setup finishmove en
 $null=Run-Setup diagnose en
 Check-Move ([IO.File]::ReadAllText("$ws\Atlas\data.txt") -eq 'keep') 'old root works'
 $env:WDTestCross='1'
 $env:WDUpdateFault='moveState'
 $out=& $exe move en keep $third
 $env:WDUpdateFault=$null
 Check-Move ($LASTEXITCODE -ne 0 -and (Test-Path "$app\Move.pending") -and ([IO.File]::ReadAllText("$app\Installed-WD1.json")|ConvertFrom-Json).Workspace -eq $third) 'interruption after state'
 Run-Setup finishmove en
 $null=Run-Setup diagnose en
 $env:WDTestCross=$null
 $copy=@(Get-ChildItem -LiteralPath $base -Directory -Force -Filter 'Local Projects.wd-backup-*')
 Check-Move ($copy.Count -eq 1 -and [IO.File]::ReadAllText(($copy[0].FullName+'\Renamed\data.txt')) -eq 'keep') 'source retained'
 Run-Action Sync $third
 foreach($p in $ws,$second,$third,$desk){
  Check-Move ([IO.File]::ReadAllText("$p\Atlas\data.txt") -eq 'keep') "historical path $p"
 }
 foreach($p in $ws,$second){Check-Move ((Get-Item -LiteralPath $p -Force).Attributes -band 2) 'hidden old root'}
 Check-Move (@((Get-Item "$desk\Atlas" -Force).Target)[0] -eq "$third\Renamed") 'desktop points to new target'
 Check-Move ((Get-Item "$desk\Second" -Force).Attributes -band 2) 'hidden item retained'
 Check-Move ([IO.File]::ReadAllText("$app\GitGuard.txt",[Text.Encoding]::Unicode).Substring(1) -eq $third) 'GitGuard scope'
 Check-Move ((New-Object -ComObject WScript.Shell).CreateShortcut("$desk\00. Workspace.lnk").TargetPath -eq $third) 'navigation shortcut'
 [IO.Directory]::Move("$third\Renamed","$third\Again")
 Run-Action Sync $third
 Check-Move ([IO.File]::ReadAllText("$ws\Atlas\data.txt") -eq 'keep' -and @((Get-Item "$desk\Atlas" -Force).Target)[0] -eq "$third\Again") 'rename after migration'
 $last=Join-Path $Other "Final $id"
 Run-Setup move en keep $last
 $null=Run-Setup diagnose en
 Check-Move ([IO.File]::ReadAllText("$ws\Atlas\data.txt") -eq 'keep') 'normal move'
 Check-Move ((Invoke-LocalGit -C $tree rev-parse HEAD) -eq $tip -and (Invoke-LocalGit -C "$last\Repo" rev-parse localWD) -eq $tip) 'external Git worktree still resolves'
 Check-Move ((Invoke-LocalGit -C $tree status --porcelain) -eq '?? only-here.txt') 'untracked work preserved'
 'PASS relocation suite'
}finally{
 foreach($entry in Get-ChildItem Env: | Where-Object Name -like 'GIT_*'){[Environment]::SetEnvironmentVariable($entry.Name,$null,'Process')}
 foreach($entry in $savedGit){[Environment]::SetEnvironmentVariable($entry.Name,$entry.Value,'Process')}
 $env:WDTestCross=$env:WDUpdateFault=$null
 if((Test-Path "$app\Installed-WD1.json") -and !(Test-Path "$app\Move.pending")){& $exe remove}
}