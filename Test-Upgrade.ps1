param([string]$Archives=(Join-Path $PSScriptRoot 'dist'),[string[]]$Versions=@('1.0.0','1.1.0-beta','1.1.0-beta.2','1.1.0-beta.3','1.1.0-beta.4'))
$ErrorActionPreference='Stop'
$Archives=(Resolve-Path -LiteralPath $Archives).Path
Add-Type -AssemblyName System.IO.Compression.FileSystem
. (Join-Path $PSScriptRoot 'SetupSource\Upgrade.ps1')
$trusted=@{
 '1.0.0'='182AB8FD891D59A50BDF5F9048692DEE68B5903061AF7A57ED6043C8CDA3196F'
 '1.1.0-beta.4'='FDBE2F33B309A838FF228D04541A6F0259CD1536E099F5D5DFA1BC45918888B7'
 '1.1.0-beta'='CCC21E15FB6CDD5435BF65C534261B29724F35F83BC0E98834B9F8EF299A6A1B'
 '1.1.0-beta.2'='6A5A7ECA85D8BD2E59A4090DAD32F5727DF0CFAF7997875BE17C5B0AD14FE9AF'
 '1.1.0-beta.3'='5C344B80977C396652AEA279916CBCBAFE46718D0BE1287B10B797221AB8143F'
}
$base=Join-Path ([IO.Path]::GetTempPath()) ('WD-Test-'+[guid]::NewGuid().ToString('N'))
$branch='Software\WorkspaceTest78091'
$setup=Join-Path $PSScriptRoot 'SetupSource\Lab.exe'
$env:WDTestFail=$env:WDUpdateFault=$null
$reg=[Microsoft.Win32.Registry]::CurrentUser
function Assert-Free{
 $key=$reg.OpenSubKey($branch)
 if($key){
  try{if($key.SubKeyCount -or $key.ValueCount){throw 'Lab registry branch already in use'}}finally{$key.Close()}
 }
}
function Check([bool]$ok,$title){
 if(!$ok){throw "FAIL $version $title"}
 "PASS $version $title"
}
function Get-Label{
 $key=$reg.OpenSubKey("$branch\Menu.Show")
 if($key){try{return $key.GetValue('MUIVerb')}finally{$key.Close()}}
}
function Has-Watcher{
 $evt=$null
 if([Threading.EventWaitHandle]::TryOpenExisting(('Local\SandboxWD78091DesktopStop_'+[Security.Principal.WindowsIdentity]::GetCurrent().User.Value),[ref]$evt)){$evt.Dispose();return $true}
 return $false
}
function Run-Handler($verb,$folder){
 $null=& "$PSHOME\powershell.exe" -NoProfile -STA -ExecutionPolicy RemoteSigned -File "$app\WorkspaceDesktop.ps1" -Action $verb -Folder $folder -TestMode
 if($LASTEXITCODE){throw "Failed $verb"}
}
function Test-Paths {
 return ([IO.File]::ReadAllText("$ws\Studio\Atlas\data.txt") -eq 'keep' -and [IO.File]::ReadAllText("$desk\Atlas\data.txt") -eq 'keep' -and [IO.File]::ReadAllText("$desk\My Atlas\data.txt") -eq 'keep' -and ((Get-Item -LiteralPath "$desk\Atlas" -Force).Attributes -band 2) -and !((Get-Item -LiteralPath "$desk\My Atlas" -Force).Attributes -band 2))
}
function Get-Commands {
 foreach($verb in 'Show','Hide','History'){
  $cmd=$reg.OpenSubKey("$branch\Menu.$verb\command")
  if($cmd){try{$cmd.GetValue('')}finally{$cmd.Dispose()}}
 }
}
function Fingerprint {
 return ((@(Get-Commands) -join ',') + ',') + (@(foreach($n in 'WorkspaceLauncher.exe','GitGuard.txt','GitGuard8.dll','GitInspect.exe','GitGuard.ps1','WorkspaceDesktop.ps1','Places.ps1','Language.ps1','Language.txt','History.json','WorkspacePaths.json','Installed-WD1.json','Disabled-WD1.json'){
  if(Test-Path -LiteralPath "$app\$n"){(Get-FileHash -LiteralPath "$app\$n").Hash}
 }) -join ',')
}
Assert-Free
if(Has-Watcher){throw 'Lab watcher already in use'}
"Lab $base"
$env:WDTest=$base
[void][IO.Directory]::CreateDirectory("$base\DesktopDirectory")
& "$PSScriptRoot\SetupSource\Build.ps1" -Lab
foreach($version in $Versions){
 if(!$trusted.ContainsKey($version)){throw 'Unknown test archive'}
 $file="WorkspaceDesktop-$version-source.zip"
 $archive=Join-Path $Archives "v$version\$file"
 if(!(Test-Path -LiteralPath $archive)){$archive=Join-Path $Archives $file}
 if((Get-FileHash -LiteralPath $archive).Hash -ne $trusted[$version]){throw 'Wrong source archive'}
 [IO.Compression.ZipFile]::ExtractToDirectory($archive,$base)
 $old="$base\workspace-desktop-$version\SetupSource"
 & "$old\Build.ps1" -Lab
 Set-Location -LiteralPath $PSScriptRoot
 foreach($off in $false,$true){
  Assert-Free
  $env:WDTest="$base\$version-$off"
  $app="$env:WDTest\WorkspaceDesktop"
  $desk="$env:WDTest\DesktopDirectory"
  $ws="$env:WDTest\workspace"
  $auto="$env:WDTest\Startup\WorkspaceDesktop Recovery.lnk"
  foreach($n in 'DesktopDirectory','CommonDesktopDirectory','Startup','workspace\Studio\Atlas','workspace\Archive'){[void][IO.Directory]::CreateDirectory("$env:WDTest\$n")}
  [IO.File]::WriteAllText("$ws\Studio\Atlas\data.txt",'keep')
  $out=& "$old\Lab.exe"
  if($LASTEXITCODE){throw "Install $out"}
  Check ((& $setup inspect) -eq "update|$version") "legacy detection (disabled=$off)"
  if($version -in '1.0.0','1.1.0-beta.3','1.1.0-beta.4'){$null=& "$old\Lab.exe" language en}
  Run-Handler Show "$ws\Studio\Atlas"
  [IO.Directory]::Move("$desk\Atlas","$desk\My Atlas")
  Start-Sleep -Milliseconds 1400
  [IO.Directory]::Move("$ws\Studio\Atlas","$ws\Archive\Atlas")
  Start-Sleep -Milliseconds 1500
  Check (Test-Paths) 'legacy F2 and move'
  $label=Get-Label
  $lnk=(Get-FileHash -LiteralPath $auto).Hash
  if($off){$null=& "$old\Lab.exe" remove;if($LASTEXITCODE){throw 'Legacy disable'}}
  $screen=& $setup ui
  Check ($LASTEXITCODE -eq 0 -and $screen -contains 'plan=update') 'update form'
  $prior=Fingerprint
  $opt=if($version -eq '1.0.0'){'on'}else{'keep'}
  if($version -in '1.0.0','1.1.0-beta.4'){
   foreach($fault in 'probe','post'){
    $env:WDUpdateFault=$fault
    $failure=& $setup update ru $opt
    $env:WDUpdateFault=$null
    Check ($LASTEXITCODE -ne 0 -and "$failure" -match 'TestFault' -and (Fingerprint) -eq $prior -and !(Test-Path "$app\Update.pending") -and (Test-Paths) -and ((Has-Watcher) -eq !$off)) "health fault $fault (disabled=$off)"
   }
  }
  $env:WDUpdateFault=if($off){'metadata'}else{'watch'}
  $err=& $setup update ru $opt
  $env:WDUpdateFault=$null
  if(!$LASTEXITCODE -or "$err" -notmatch 'TestFault'){throw "Expected injected fault, got $err"}
  Check ((Fingerprint) -eq $prior -and !(Test-Path "$app\Update.pending") -and (Test-Paths) -and ((Has-Watcher) -eq !$off)) "rollback (disabled=$off)"
  if(!$off){Check ((Get-Label) -eq $label -and (Get-FileHash $auto).Hash -eq $lnk) 'restored menu and startup'}
  if(!$off -and $version -in '1.0.0','1.1.0-beta.3','1.1.0-beta.4'){
   $env:WDUpdateFault='payload'
   $err=& $setup update
   $env:WDUpdateFault=$null
   Check ($LASTEXITCODE -ne 0 -and "$err" -match 'TestFault' -and (Fingerprint) -eq $prior -and (Has-Watcher)) 'partial replacement rollback'
   $env:WDUpdateFault='interrupt'
   $err=& $setup update
   $env:WDUpdateFault=$null
   Check ((& $setup inspect) -eq 'recover|') 'interruption detected'
   $out=& $setup recover
   Check ($LASTEXITCODE -eq 0 -and (Fingerprint) -eq $prior -and (Has-Watcher)) 'restart recovery'
  }
  if($off -and $version -eq '1.1.0-beta.2'){
   $original=[IO.File]::ReadAllBytes("$app\Places.ps1")
   [IO.File]::AppendAllText("$app\Places.ps1",'# edited')
   $out=& $setup update
   Check ($LASTEXITCODE -ne 0 -and (& $setup inspect) -eq 'unknown|' -and [IO.File]::ReadAllText("$app\Places.ps1").EndsWith('# edited')) 'custom script protected'
   [IO.File]::WriteAllBytes("$app\Places.ps1",$original)
   foreach($n in 'History.json','History.json.bak'){
    [IO.File]::Copy("$app\$n","$env:WDTest\$n")
    [IO.File]::WriteAllText("$app\$n",'{bad')
   }
   $invalid=Fingerprint
   $out=& $setup update
   Check ($LASTEXITCODE -ne 0 -and (Fingerprint) -eq $invalid -and !(Test-Path "$app\Update.pending")) 'invalid history rollback'
   foreach($n in 'History.json','History.json.bak'){[IO.File]::Copy("$env:WDTest\$n","$app\$n",$true)}
  }
  $wantedMode=if($version -in '1.0.0','1.1.0-beta.3','1.1.0-beta.4'){'en'}else{'auto'}
  $out=& $setup update $wantedMode $opt
  if($LASTEXITCODE){throw "Update failed $out"}
  $state=if($off){"$app\Disabled-WD1.json"}else{"$app\Installed-WD1.json"}
  $doc=[IO.File]::ReadAllText($state)|ConvertFrom-Json
  $commands=@(Get-Commands)
  Check ((Test-Path -LiteralPath "$app\WorkspaceLauncher.exe") -and $commands.Count -eq $(if($off){0}else{3}) -and !($commands -notmatch 'WorkspaceLauncher\.exe" (Show|Hide|History) "%1"$')) 'launcher migration'
  Check ($doc.Build -eq $releaseBuild -and $doc.Release -eq $releaseName -and (& $setup inspect) -eq "same|$releaseName") "version after update (disabled=$off)"
  if($version -in '1.0.0','1.1.0-beta.4'){
   Check ((& "$old\Lab.exe" inspect) -eq 'newer|') 'earlier installer respects build order'
  }
  Check ((Has-Watcher) -eq !$off -and (Test-Path -LiteralPath $auto) -eq !$off -and [bool](Get-Label) -eq !$off) 'integration state'
  if($version -eq '1.0.0'){
   $hook="HKCU:\$branch\Hook.WorkspaceDesktop.GitGuard"
   Check ((Test-Path $hook) -eq !$off -and (Test-Path "$app\GitGuard.txt")) 'GitGuard preference and registration'
  }
  $snap=Get-ChildItem "$app-backups" -Directory | Sort-Object CreationTimeUtc -Descending | Select-Object -First 1
  $meta=Get-Content "$($snap.FullName)\Snapshot.json" -Raw -Encoding UTF8|ConvertFrom-Json
  Check ($meta.From -eq $version -and $meta.Files.'History.json' -eq (Get-FileHash "$($snap.FullName)\History.json").Hash) 'backup'
  $wanted=if($version -in '1.0.0','1.1.0-beta.3','1.1.0-beta.4'){'en'}else{'auto'}
  Check ([IO.File]::ReadAllText("$app\Language.txt") -eq $wanted -and (Test-Paths)) 'language and junctions'
  if($off){$out=& $setup;if($LASTEXITCODE){throw "Re-enable $out"}}else{Check ((Get-FileHash $auto).Hash -eq $lnk) 'startup preserved'}
  if($version -eq '1.0.0'){Check (Test-Path $hook) 'GitGuard active after enable'}
  Run-Handler Hide "$desk\My Atlas"
  Run-Handler Show "$ws\Archive\Atlas"
  Run-Handler History "$ws\Archive\Atlas"
  Check ((Has-Watcher) -and (Test-Paths)) 'new Show, Hide, History'
  if(!$off -and $version -in '1.0.0','1.1.0-beta.3','1.1.0-beta.4'){
   [IO.File]::WriteAllText("$app\Places.ps1",'broken')
   Check ((& $setup inspect) -eq "repair|$releaseName") 'damage detected'
   $out=& $setup repair
   Check ($LASTEXITCODE -eq 0 -and (Test-Paths) -and (& $setup inspect) -eq "same|$releaseName") 'repair'
  }
  $out=& $setup remove
  if($LASTEXITCODE){throw "Disable $out"}
  Check (!(Has-Watcher) -and (Test-Path "$app\Disabled-WD1.json")) 'disable'
  $path="$app\Disabled-WD1.json"
  $raw=[IO.File]::ReadAllText($path)
  $future=$raw|ConvertFrom-Json
  $future.Build=9000
  [IO.File]::WriteAllText($path,($future|ConvertTo-Json -Depth 10))
  $pre=Fingerprint
  $out=& $setup update
  Check ($LASTEXITCODE -ne 0 -and (& $setup inspect) -eq 'newer|' -and (Fingerprint) -eq $pre) 'downgrade blocked'
  [IO.File]::WriteAllText($path,$raw)
 }
}
Assert-Free
$reg.DeleteSubKey($branch,$false)
"Lab $base"
