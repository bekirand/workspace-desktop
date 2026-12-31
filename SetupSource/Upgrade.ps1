# Build orders releases. Version in Installed-WD1.json describes the data schema.
$releaseBuild=13
$releaseName='1.1.0'
$payload=@('WorkspaceDesktop.ps1','Places.ps1','Language.ps1','LICENSE','GitGuard.ps1','GitGuard8.dll','GitInspect.exe','WorkspaceLauncher.exe')
$stateFiles=@('Installed-WD1.json','Disabled-WD1.json','Language.txt','GitGuard.txt','History.json','History.json.bak','WorkspacePaths.json','WorkspacePaths.json.bak')
$legacy=@{
 1=@('67ECD52535208E3D0F896ABADB5DD16CB1C793F8A4AF8594F2501865C35AF1BF','98E35FD9AF189E08E7D12D06CEFC469E446A62F50E0C7B9EE145874948C046FD')
 2=@('E01A1550392D904EC2427FE1178D2CDE1DCE25C9C4CD0CCD065BB1AAAE28E525','98E35FD9AF189E08E7D12D06CEFC469E446A62F50E0C7B9EE145874948C046FD')
 3=@('B56119BA3C27FC1C0A6C35FC4DD2A4ABBAE2136A948ED46284AB5DD158429DAD','CAAF0127396520D4A5544D9A6BC5AE610374A96A9A68DEE7537210B6743C9C70','EA8EE74BDF619D44AEEDEB1530E1EAC23400F4DA15092281889E35A00FF32334')
}
function File-Hash($file){
 if(![IO.File]::Exists($file)){return ''}
 $stream=[IO.File]::OpenRead($file)
 $sha=[Security.Cryptography.SHA256]::Create()
 try{return [BitConverter]::ToString($sha.ComputeHash($stream)).Replace('-','')}
 finally{$sha.Dispose();$stream.Dispose()}
}
function Assert-Files($dir,$names){
 foreach($leaf in $names){
  $file=Join-Path $dir $leaf
  $item=Get-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
  if($item -and ($item.PSIsContainer -or ($item.Attributes -band 1024))){throw ($ui.UnsafeFile -f $file)}
 }
}
function New-ReleaseState($prior){
 $hashes=[ordered]@{}
 foreach($leaf in $payload){$hashes[$leaf]=File-Hash (Join-Path $PSScriptRoot $leaf)}
 # Carry forward unrecognized metadata; the v1 histories already contain stable IDs.
 $state=[ordered]@{}
 if($prior){foreach($p in $prior.PSObject.Properties){$state[$p.Name]=$p.Value}}
 $state.Version=1
 $state.App=$app
 $state.Workspace=$ws
 $state.Build=$releaseBuild
 $state.Release=$releaseName
 $state.Files=$hashes
 return $state
}
function Inspect-App {
 if([IO.File]::Exists($moveJournal)){
  Assert-Files $app ($payload+$stateFiles+@('Move.pending','Install.pending','Update.pending'))
  if($resume -or ![IO.File]::Exists($marker) -or [IO.File]::Exists($journal) -or [IO.File]::Exists($pending)){return 'unknown|'}
  $moveInfo=[IO.File]::ReadAllText($moveJournal)|ConvertFrom-Json
  if($moveInfo.Build -ne $releaseBuild -or $moveInfo.Id -notmatch '^\d{8}-\d{6}-[a-f0-9]{32}$'){return 'unknown|'}
  foreach($leaf in $payload){
   $expected=File-Hash (Join-Path $PSScriptRoot $leaf)
   if(!$expected -or (File-Hash (Join-Path $app $leaf)) -ne $expected){return 'unknown|'}
  }
  return 'finishmove|'
 }
 if([IO.File]::Exists($journal) -and !$checkingInstall){
  Assert-Files $app ($payload+$stateFiles+@('Install.pending','Update.pending'))
  if($resume -or [IO.File]::Exists($pending)){return 'unknown|'}
  $intent=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($journal))
  if($intent.Version -ne 1 -or $intent.Build -ne $releaseBuild -or $intent.Release -ne $releaseName -or
     $intent.App -ne $app -or $intent.Workspace -ne $ws -or $intent.Pin -isnot [bool] -or
     $intent.Guard -notin 'on','off','keep' -or $intent.Language -notin 'en','ru','auto'){return 'unknown|'}
  foreach($leaf in $payload){
   $hash=File-Hash (Join-Path $PSScriptRoot $leaf)
   if(!$hash -or $hash -ne $intent.Files.$leaf -or $hash -ne (File-Hash (Join-Path $app $leaf))){return 'unknown|'}
  }
  if([IO.File]::Exists($marker)){
   $saved=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($marker))
   if($saved.App -ne $app -or $saved.Workspace -ne $ws -or $saved.Build -ne $releaseBuild){return 'unknown|'}
  }
  return 'continue|'
 }
 if(![IO.Directory]::Exists($app)){return 'install|'}
 Assert-Files $app ($payload+$stateFiles+@('Update.pending'))
 if([IO.File]::Exists($pending)){return 'recover|'}
 if([IO.File]::Exists($marker) -eq [IO.File]::Exists($disabled)){return 'unknown|'}
 $data=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($record))
 if($data.App -ne $app -or $data.Workspace -ne $ws){return 'unknown|'}
 if($data.Version -gt 1 -or $data.Build -gt $releaseBuild){return 'newer|'}
 if($data.Version -ne 1){return 'unknown|'}
 if($data.Build -lt 13 -and (Test-Path -LiteralPath (Join-Path $app 'WorkspaceLauncher.exe'))){return 'unknown|'}
 if($null -eq $data.Build -or $data.Build -lt 8){
  foreach($name in 'GitGuard.txt','GitGuard.ps1','GitGuard8.dll','GitInspect.exe'){
   if(Test-Path -LiteralPath (Join-Path $app $name)){return 'unknown|'}
  }
 }
 if($null -eq $data.Build){
  if((File-Hash (Join-Path $app 'LICENSE')) -ne 'E40AA479707FA6F56F8F3D0EACDAAD58064FAAD04296DD201D889878797BF442'){return 'unknown|'}
  foreach($id in $legacy.Keys){
   $list=$legacy[$id]
   $ok=$true
   for($i=0;$i -lt 3;$i++){
    if((File-Hash (Join-Path $app $payload[$i])) -ne [string]$list[$i]){$ok=$false;break}
   }
   if($ok){
    $name=if($id -eq 1){'1.1.0-beta'}else{"1.1.0-beta.$id"}
    return "update|$name"
   }
  }
  return 'unknown|'
 }
 # Build 4 was the first installer to record a build number.
 if($data.Build -lt 4 -or $data.Release -notmatch '^\d+\.\d+\.\d+[-.a-z0-9]*$'){return 'unknown|'}
 foreach($leaf in $payload){
  if($data.Build -lt 13 -and $leaf -eq 'WorkspaceLauncher.exe'){continue}
  if($data.Build -lt 8 -and $leaf -like 'Git*'){
   continue
  }
  $hash=File-Hash (Join-Path $app $leaf)
  if(!$hash -or $hash -ne $data.Files.$leaf -or ($data.Build -eq $releaseBuild -and $hash -ne (File-Hash (Join-Path $PSScriptRoot $leaf)))){
   if($data.Build -eq $releaseBuild){return "repair|$releaseName"}
   return 'unknown|'
  }
 }
 if($data.Build -lt $releaseBuild){return "update|$($data.Release)"}
 return "same|$releaseName"
}
function Stop-WDWatch {
 $mx=[Threading.Mutex]::new($false,('Local\WorkspaceHistory_'+$sid))
 $free=$false
 try{
  try{$free=$mx.WaitOne(0)}catch [Threading.AbandonedMutexException]{$free=$true}
  if($free){return $false}
  $signal=[Threading.EventWaitHandle]::OpenExisting($signalName)
  try{[void]$signal.Set()}finally{$signal.Dispose()}
  try{$free=$mx.WaitOne(15000)}catch [Threading.AbandonedMutexException]{$free=$true}
  if(!$free){throw $ui.Busy}
  return $true
 }finally{if($free){$mx.ReleaseMutex()};$mx.Dispose()}
}
function Start-WDWatch([switch]$Staged){
 $arguments=$watchArgs
 if($Staged){$arguments+=' -Staged'}
 $script:watch=Start-Process -FilePath $ps -ArgumentList $arguments -WindowStyle Hidden -WorkingDirectory $app -PassThru
 # Cold Windows PowerShell and Add-Type can take over 15 seconds on a busy VM.
 $deadline=[DateTime]::UtcNow.AddSeconds(60)
 while([DateTime]::UtcNow -lt $deadline -and !$script:watch.HasExited){
  Start-Sleep -Milliseconds 150
  $evt=$null
  if([Threading.EventWaitHandle]::TryOpenExisting($signalName,[ref]$evt)){
   $evt.Dispose()
   if(!$script:watch.HasExited){return}
  }
 }
 if($script:watch.HasExited){throw $ui.NotRunning}
 throw $ui.NotReady
}
function Replace-File($source,$dest){
 $tmp=$dest+'.'+[guid]::NewGuid().ToString('N')
 try{
  [IO.File]::Copy($source,$tmp,$false)
  if((File-Hash $tmp) -ne (File-Hash $source)){throw ($ui.UnsafeFile -f $dest)}
  if([IO.File]::Exists($dest)){[IO.File]::Replace($tmp,$dest,$tmp+'.old');[IO.File]::Delete($tmp+'.old')}
  else{[IO.File]::Move($tmp,$dest)}
 }finally{if([IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
}
function Set-MenuCommands([bool]$legacy){
 if($resume){return}
 foreach($v in $verbs.Keys){
  $cmd=$reg.OpenSubKey($prefix+$v+'\command',$true)
  try{
   if(!$cmd -or $cmd.GetValue('') -notin @((Command-Line $v),(Legacy-Command $v))){throw ($ui.ChangedVerb -f $v)}
   $line=if($legacy){Legacy-Command $v}else{Command-Line $v}
   if($cmd.GetValue('') -ne $line){$cmd.SetValue('',$line)}
  }finally{if($cmd){$cmd.Close()}}
 }
}
function Read-Integration($mode='current'){
 # Allow a mixture only while recovering an interrupted registry migration.
 $labels=@{}
 if([IO.File]::Exists($auto) -and ($resume -or !(Test-Shortcut $auto $ps $watchArgs))){throw $ui.ChangedStartup}
 foreach($v in $verbs.Keys){
  $key=$reg.OpenSubKey($prefix+$v)
  if($resume){if($key){$key.Close();throw $ui.MenuChanged};continue}
  if(!$key){throw $ui.MenuChanged}
  try{
   $cmd=$key.OpenSubKey('command')
   $allowed=@()
   if($mode -ne 'legacy'){$allowed+=Command-Line $v}
   if($mode -ne 'current'){$allowed+=Legacy-Command $v}
   try{if(!$cmd -or $cmd.GetValue('') -notin $allowed){throw ($ui.ChangedVerb -f $v)}}finally{if($cmd){$cmd.Close()}}
   $labels[$v]=$key.GetValue('MUIVerb')
   if(!$labels[$v]){throw $ui.MenuChanged}
  }finally{$key.Close()}
 }
 return $labels
}
function Backup-Release($running,$labels,$old){
 Ensure-DirForBackup
 $id=[DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N')
 $dir=Join-Path $backupRoot $id
 [void][IO.Directory]::CreateDirectory($dir)
 $hashes=@{}
 foreach($leaf in ($payload+$stateFiles)){
  $from=Join-Path $app $leaf
  if(![IO.File]::Exists($from)){continue}
  $to=Join-Path $dir $leaf
  [IO.File]::Copy($from,$to,$false)
  $hashes[$leaf]=File-Hash $from
  if((File-Hash $to) -ne $hashes[$leaf]){throw ($ui.UnsafeFile -f $to)}
 }
 if([IO.File]::Exists($auto)){
  $lnk=Join-Path $dir 'Startup.lnk'
  [IO.File]::Copy($auto,$lnk,$false)
  if((File-Hash $lnk) -ne (File-Hash $auto)){throw $ui.ChangedStartup}
 }
 $info=[ordered]@{Version=1;From=$old;Target=$releaseBuild;App=$app;Disabled=$resume;Running=$running;Labels=$labels;Files=$hashes}
 [IO.File]::WriteAllText((Join-Path $dir 'Snapshot.json'),($info|ConvertTo-Json -Depth 6),$enc)
 return $dir
}
function Ensure-DirForBackup {
 Ensure-Real $backupRoot
 [void][IO.Directory]::CreateDirectory($backupRoot)
}
function Restore-Release($dir){
 Ensure-Real $dir
 Assert-Files $dir ($payload+$stateFiles+@('Snapshot.json'))
 $info=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $dir 'Snapshot.json')))
 $recordLeaf=[IO.Path]::GetFileName($record)
 if(!$info.Files.$recordLeaf -or $info.Running -isnot [bool]){throw $ui.Version}
 if($info.Version -ne 1 -or $info.App -ne $app -or $info.Target -ne $releaseBuild -or $info.Disabled -ne $resume){throw $ui.Version}
 foreach($leaf in ($payload+$stateFiles)){
  $hash=$info.Files.$leaf
  if($hash -and (File-Hash (Join-Path $dir $leaf)) -ne $hash){throw ($ui.UnsafeFile -f $leaf)}
 }
 # The migration only writes these files. Never remove an unrelated item.
 Set-GuardKeys $false
 foreach($leaf in ($payload+@('GitGuard.txt','Language.txt',[IO.Path]::GetFileName($record)))){
  $dest=Join-Path $app $leaf
  if($info.Files.$leaf){
   if((File-Hash $dest) -ne $info.Files.$leaf){Replace-File (Join-Path $dir $leaf) $dest}
  }elseif([IO.File]::Exists($dest)){
   if($leaf -notin 'GitGuard.txt','Language.txt' -and (File-Hash $dest) -ne (File-Hash (Join-Path $PSScriptRoot $leaf))){throw ($ui.UnsafeFile -f $dest)}
   if($leaf -eq 'GitGuard.txt'){$null=Get-GuardPreference}
   if($leaf -eq 'GitGuard8.dll'){
    # Explorer may keep a mapped DLL open after unregistration.
    [IO.File]::Move($dest,(Join-Path $dir ('RolledBack-'+[guid]::NewGuid().ToString('N')+'.dll')))
   }else{[IO.File]::Delete($dest)}
  }
 }
 $original=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText((Join-Path $dir $recordLeaf)))
 Set-MenuCommands ($original.Build -lt 13)
 if(!$resume){Update-WDLabels @{Show=$info.Labels.Show;Hide=$info.Labels.Hide;History=$info.Labels.History}}
 if(!$resume -and (Get-GuardPreference) -eq 'on'){Set-GuardKeys $true}
 [IO.File]::Delete($pending)
 return [bool]$info.Running
}
function Update-Release($plan){
 if(![IO.Directory]::Exists($ws)){throw ($ui.Missing -f $ws)}
 $dir=$null
 $running=$false
 $restart=$false
 $held=$false
 $armed=$false
 $guard=[Threading.Mutex]::new($false,('Local\WorkspaceDesktop_'+$sid))
 try{
  Test-GuardKeys
  $mode=if($plan -eq 'recover|'){'recover'}elseif($plan -like 'update|*' -and ([IO.File]::ReadAllText($record)|ConvertFrom-Json).Build -lt 13){'legacy'}else{'current'}
  $null=Read-Integration $mode
  if(!$resume){$running=Stop-WDWatch}
  $restart=$running
  try{$held=$guard.WaitOne(15000)}catch [Threading.AbandonedMutexException]{$held=$true}
  if(!$held){throw $ui.Busy}
  if((Inspect-App) -ne $plan){throw $ui.Version}
  $labels=Read-Integration $mode
  if($plan -eq 'recover|'){
   $id=[IO.File]::ReadAllText($pending)
   if($id -notmatch '^\d{8}-\d{6}-[a-f0-9]{32}$'){throw $ui.Version}
   $dir=Join-Path $backupRoot $id
  Show-Stage 'rollback'
   $restart=Restore-Release $dir
   return ($ui.RecoveredUpdate -f $dir)
  }
  $prior=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($record))
  Show-Stage 'backup'
  $dir=Backup-Release $running $labels ($plan.Split('|')[1])
  $state=New-ReleaseState $prior
  $stage=Join-Path $dir 'New'
  [void][IO.Directory]::CreateDirectory($stage)
  [IO.File]::WriteAllText((Join-Path $stage 'Language.txt'),$Language)
  [IO.File]::WriteAllText((Join-Path $stage 'State.json'),($state|ConvertTo-Json -Depth 12),$enc)
  [IO.File]::WriteAllText((Join-Path $stage 'Pending'),[IO.Path]::GetFileName($dir))
  [IO.File]::Move((Join-Path $stage 'Pending'),$pending)
  Show-Stage 'files'
  $armed=$true
  foreach($leaf in $payload){
   if((File-Hash (Join-Path $app $leaf)) -ne $state.Files[$leaf]){
    Replace-File (Join-Path $PSScriptRoot $leaf) (Join-Path $app $leaf)
   }
   # lab:payload
  }
  Replace-File (Join-Path $stage 'Language.txt') (Join-Path $app 'Language.txt')
  Replace-File (Join-Path $stage 'State.json') $record
  Set-MenuCommands $false
  if(!$resume){Update-WDLabels $verbs}
  Set-GuardPreference $GitGuard $resume
  # lab:interrupt
  # lab:metadata
  Show-Stage 'verify'
  Invoke-Handler Validate $ws
  if(!$resume){Start-WDWatch -Staged}
  if((File-Hash $record) -ne (File-Hash (Join-Path $stage 'State.json'))){throw $ui.Version}
  foreach($leaf in $payload){
   if((File-Hash (Join-Path $app $leaf)) -ne $state.Files[$leaf]){throw ($ui.UnsafeFile -f $leaf)}
  }
  if((Get-WDMode $app) -ne $Language){throw $ui.Version}
  $after=Read-Integration
  if(!$resume){
   foreach($v in $verbs.Keys){if($after[$v] -cne $verbs[$v]){throw $ui.MenuChanged}}
   if($watch.HasExited){throw $ui.NotRunning}
  }
  Show-Stage 'integration'
  Test-Integration $resume
  # lab:post
  # lab:watch
  [IO.File]::Delete($pending)
  $armed=$false
  $restart=$false
  return ($ui.Updated -f $releaseName,$dir)
 }catch{
  $failure=$_.Exception.Message
  if(!$armed){throw}
  try{
   $restart=$false
   if($watch -and !$watch.HasExited){
    if(!(Stop-WDWatch) -and !$watch.HasExited){$watch.Kill();$watch.WaitForExit()}
   }
  Show-Stage 'rollback'
   $restart=Restore-Release $dir
  }catch{throw ($ui.RollbackFailed -f $failure,$_.Exception.Message,$dir)}
  throw ($ui.RolledBack -f $failure,$dir)
 }finally{
  if($held){$guard.ReleaseMutex()}
  $guard.Dispose()
  if($restart){Start-WDWatch}
 }
}
