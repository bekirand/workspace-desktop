# Included in the installer resource. A move is published only after the new
# metadata is staged. Once publication starts, replay it from the durable plan.
function Under-Root($path,$base){
 return ($path -eq $base -or $path.StartsWith($base+'\',[StringComparison]::OrdinalIgnoreCase))
}
function Move-Path($path){
 if(!(Under-Root $path $from)){throw $ui.Storage}
 return $to+$path.Substring($from.Length)
}
function Check-Copy($a,$b){
 # Walk ordinary directories only. Never dereference a junction during verification.
 $entries=[IO.Directory]::GetFileSystemEntries($a)
 if($entries.Length -ne [IO.Directory]::GetFileSystemEntries($b).Length){throw ($ui.CopyMismatch -f $a)}
 foreach($path in $entries){
  $other=[IO.Path]::Combine($b,[IO.Path]::GetFileName($path))
  $attrs=[IO.File]::GetAttributes($path)
  # Robocopy /SJ can omit the hidden bit on the junction itself.
  if(($attrs -band 1026) -eq 1026 -and ([IO.File]::GetAttributes($other) -band 1026) -eq 1024){
   $junction=Get-Item -LiteralPath $other -Force
   if($junction.LinkType -ne 'Junction'){throw ($ui.CopyMismatch -f $path)}
   & "$env:WINDIR\System32\attrib.exe" +H $other /L | Out-Null
   if($LASTEXITCODE){throw $ui.FlagFailed}
  }
  if(($attrs -band 0x4417) -ne ([IO.File]::GetAttributes($other) -band 0x4417) -or ($attrs -band 16384)){throw ($ui.CopyMismatch -f $path)}
  if($attrs -band 1024){
   $source=Get-Item -LiteralPath $path -Force
   $dest=Get-Item -LiteralPath $other -Force
   if($source.LinkType -ne 'Junction' -or $dest.LinkType -ne 'Junction' -or !$source.Target -or @($source.Target)[0] -ne @($dest.Target)[0]){throw ($ui.CopyMismatch -f $path)}
  }elseif($attrs -band 16){Check-Copy $path $other}
  elseif((File-Hash $path) -ne (File-Hash $other)){throw ($ui.CopyMismatch -f $path)}
 }
}
function Stage-MoveState($snapshot,$cross){
 $ids=@{}
 $ids[[WorkspaceIdentity]::Id($from)]=[WorkspaceIdentity]::Id($to)
 $indexPath=Join-Path $snapshot 'WorkspacePaths.json'
 if([IO.File]::Exists($indexPath)){
  $index=[IO.File]::ReadAllText($indexPath)|ConvertFrom-Json
  foreach($r in $index.Folders){
   $next=Move-Path $r.Path
   if($cross -and [WorkspaceIdentity]::Id($r.Path) -eq $r.Id){
    $id=[WorkspaceIdentity]::Id($next)
    if(!$id){throw ($ui.CopyMismatch -f $next)}
    $ids[$r.Id]=$id
   }
   $r.Path=$next
  }
  foreach($r in $index.Folders){
   if($ids[$r.Id]){$r.Id=$ids[$r.Id]}
   if($ids[$r.Parent]){$r.Parent=$ids[$r.Parent]}
  }
  foreach($a in $index.Aliases){
   if($cross -and $a.LinkId){
    $path=[WorkspaceIdentity]::Locate($from,$a.LinkId)
    if($path){$a.LinkId=[WorkspaceIdentity]::Id((Move-Path $path))}
   }
   if($ids[$a.Parent]){$a.Parent=$ids[$a.Parent]}
   if($ids[$a.Target]){$a.Target=$ids[$a.Target]}
  }
  [IO.File]::WriteAllText("$snapshot\New-WorkspacePaths.json",($index|ConvertTo-Json -Depth 10),$enc)
 }
 if([IO.File]::Exists("$snapshot\History.json")){
  $history=[IO.File]::ReadAllText("$snapshot\History.json")|ConvertFrom-Json
  foreach($r in $history.Links){
   $r.Source=Move-Path $r.Source
   if($r.SourceId -and $ids[$r.SourceId]){$r.SourceId=$ids[$r.SourceId]}
  }
  [IO.File]::WriteAllText("$snapshot\New-History.json",($history|ConvertTo-Json -Depth 10),$enc)
 }
 if([IO.File]::Exists($guardFile)){
  $null=Get-GuardPreference
  $tag=[IO.File]::ReadAllText($guardFile,[Text.Encoding]::Unicode).Substring(0,1)
  [IO.File]::WriteAllBytes("$snapshot\New-GitGuard.txt",[Text.Encoding]::Unicode.GetBytes($tag+$to))
 }
 $data=[IO.File]::ReadAllText($marker)|ConvertFrom-Json
 $data.Workspace=$to
 [IO.File]::WriteAllText("$snapshot\New-Installed-WD1.json",($data|ConvertTo-Json -Depth 10),$enc)
 Make-Shortcut "$snapshot\New-Startup.lnk" $ps ($opts+' -Action Watch -Folder "'+$to+'"') $app
 if([IO.File]::Exists($nav)){
  if(!(Test-Shortcut $nav $from '')){throw ($ui.DesktopTaken -f $nav)}
  [IO.File]::Copy($nav,"$snapshot\Navigation.lnk")
  # A shortcut created before a same-volume rename may point at a missing target.
  Make-Shortcut "$snapshot\New-Navigation.lnk" $to '' $to
 }
}
function New-RootLink($stub,$to){
 $null=New-Item -ItemType Junction -Path $stub -Target $PSScriptRoot
 [WorkspaceIdentity]::Point($stub,$PSScriptRoot,$to)
 & "$env:WINDIR\System32\attrib.exe" +H $stub /L | Out-Null
 $item=Get-Item -LiteralPath $stub -Force
 if($LASTEXITCODE -or !($item.Attributes -band 2) -or @($item.Target)[0] -ne $to){throw $ui.FlagFailed}
}
function Prepare-Move {
 Show-Stage 'backup'
 $labels=Read-Integration
 if(![IO.File]::Exists($auto)){throw $ui.ChangedStartup}
 Test-GuardKeys
 $snapshot=Backup-Release $true $labels $releaseName
 $id=[IO.Path]::GetFileName($snapshot)
 $cross=[IO.Path]::GetPathRoot($from) -ne [IO.Path]::GetPathRoot($to)
 # lab:copyVolume
 $original=[WorkspaceIdentity]::Id($from)
 if(!$original){throw $ui.Storage}
 if($cross){
  Show-Stage 'copy'
  # The copy is never merged with another tree or automatically removed.
  $copy=$to+'.wd-copy-'+$id
  if(Test-Path -LiteralPath $copy){throw ($ui.Exists -f $copy)}
  # Stage private data without inheriting broad permissions from a drive root.
  $acl=[Security.AccessControl.DirectorySecurity]::new()
  $acl.SetAccessRuleProtection($true,$false)
  foreach($who in $sid,'S-1-5-18','S-1-5-32-544'){
   $trustee=[Security.Principal.SecurityIdentifier]::new($who)
   $acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($trustee,'FullControl','ContainerInherit,ObjectInherit','None','Allow'))
  }
  [void][IO.Directory]::CreateDirectory($copy,$acl)
  $log=& "$env:SystemRoot\System32\robocopy.exe" $from $copy /E /SJ /SL /COPY:DAT /DCOPY:DAT /R:1 /W:1 /NFL /NDL /NJH /NJS /NP
  if($LASTEXITCODE -ge 2){throw (($ui.CopyMismatch -f $copy)+[Environment]::NewLine+($log -join [Environment]::NewLine))}
  Show-Stage 'verify'
  Ensure-Real $copy
  Check-Copy $from $copy
  [IO.Directory]::Move($copy,$to)
 }
 Stage-MoveState $snapshot $cross
 $links=@(foreach($item in Get-ChildItem -LiteralPath $desk -Force -Directory){
  if($item.LinkType -ne 'Junction'){continue}
  $target=@($item.Target)[0]
  if($target -and (Under-Root $target $from)){
   [ordered]@{Name=$item.Name;Id=[WorkspaceIdentity]::Id($item.FullName);Target=$target}
  }
 })
 $stub=$from+'.wd-link-'+$id
 New-RootLink $stub $to
 $newId=if($cross){[WorkspaceIdentity]::Id($to)}else{$original}
 $hashes=@{}
 foreach($entry in Get-ChildItem -LiteralPath $snapshot -Force -File -Filter 'New-*'){$hashes[$entry.Name]=File-Hash $entry.FullName}
 $planData=[ordered]@{Hashes=$hashes;Id=$id;From=$from;To=$to;Cross=$cross;OldId=$original;NewId=$newId;StubId=[WorkspaceIdentity]::Id($stub);Links=$links;Build=$releaseBuild}
 $tmp="$snapshot\Move.json"
 [IO.File]::WriteAllText($tmp,($planData|ConvertTo-Json -Depth 6),$enc)
 [IO.File]::Move($tmp,$moveJournal)
}
function Publish-Move {
 $id=$m.Id
 if($id -notmatch '^\d{8}-\d{6}-[a-f0-9]{32}$' -or $m.Build -ne $releaseBuild){throw $ui.Version}
 $snapshot=Join-Path $backupRoot $id
 Ensure-Real $snapshot
 if($m.Cross -isnot [bool] -or $null -eq $m.Links){throw $ui.Version}
 Assert-Files $snapshot @('Snapshot.json','New-Installed-WD1.json','Installed-WD1.json')
 $snapshotInfo=[IO.File]::ReadAllText("$snapshot\Snapshot.json")|ConvertFrom-Json
 $originalState=[IO.File]::ReadAllText("$snapshot\Installed-WD1.json")|ConvertFrom-Json
 if($snapshotInfo.App -ne $app -or $snapshotInfo.Target -ne $releaseBuild -or
    $snapshotInfo.Files.'Installed-WD1.json' -ne (File-Hash "$snapshot\Installed-WD1.json") -or
    $originalState.Workspace -ne $from -or $originalState.App -ne $app){throw $ui.Version}
 foreach($part in $m.Hashes.psobject.Properties){
  if($part.Name -notmatch '^New-(Startup\.lnk|Navigation\.lnk|History\.json|WorkspacePaths\.json|GitGuard\.txt|Installed-WD1\.json)$' -or
     (File-Hash (Join-Path $snapshot $part.Name)) -ne $part.Value){throw $ui.Version}
 }
 if(!$m.Hashes.'New-Installed-WD1.json' -or !$m.Hashes.'New-Startup.lnk'){throw $ui.Version}
 $cross=[IO.Path]::GetPathRoot($from) -ne [IO.Path]::GetPathRoot($to)
 # lab:copyVolume
 $nextState=[IO.File]::ReadAllText("$snapshot\New-Installed-WD1.json")|ConvertFrom-Json
 if($nextState.Workspace -ne $to -or $nextState.App -ne $app -or $cross -ne $m.Cross){throw $ui.Version}
 $held=if($cross){$from+'.wd-backup-'+$id}else{$to}
 $stub=$from+'.wd-link-'+$id
 $oldId=[WorkspaceIdentity]::Id($from)
 if(!$m.OldId -or !$m.NewId -or !$m.StubId -or ($cross -and [WorkspaceIdentity]::Id($to) -ne $m.NewId)){throw $ui.Storage}
 if($oldId -eq $m.OldId){
  Ensure-Real $from
  if([WorkspaceIdentity]::Id($stub) -ne $m.StubId){throw $ui.Storage}
  if($cross -and $Operation -eq 'finishmove'){Check-Copy $from $to}
  try{[IO.Directory]::Move($from,$held)}catch{
   # No cutover took place. Keep the verified copy, release the installation.
   if([WorkspaceIdentity]::Id($from) -eq $m.OldId){
    [IO.File]::Move($moveJournal,"$snapshot\Unpublished.json")
    if([WorkspaceIdentity]::Id($stub) -eq $m.StubId){[IO.Directory]::Delete($stub,$false)}
   }
   throw
  }
  # lab:moveRoot
 }
 if([WorkspaceIdentity]::Id($held) -ne $m.OldId -or [WorkspaceIdentity]::Id($to) -ne $m.NewId){throw $ui.Storage}
 if(![WorkspaceIdentity]::Id($from)){
  if([WorkspaceIdentity]::Id($stub) -ne $m.StubId){throw $ui.Storage}
  [IO.Directory]::Move($stub,$from)
 }
 $rootLink=Get-Item -LiteralPath $from -Force
 if([WorkspaceIdentity]::Id($from) -ne $m.StubId -or $rootLink.LinkType -ne 'Junction' -or @($rootLink.Target)[0] -ne $to){throw $ui.Storage}
 Show-Stage 'shell'
 foreach($l in $m.Links){
  if(!$l.Name -or $l.Name -ne [IO.Path]::GetFileName($l.Name) -or $l.Name -in '.','..'){throw $ui.Storage}
  $icon=Join-Path $desk $l.Name
  $next=Move-Path $l.Target
  if(!$l.Id -or [WorkspaceIdentity]::Id($icon) -ne $l.Id){throw ($ui.UnsafeFile -f $icon)}
  if(@((Get-Item -LiteralPath $icon -Force).Target)[0] -ne $next){[WorkspaceIdentity]::Point($icon,$l.Target,$next)}
 }
 foreach($leaf in 'History.json','WorkspacePaths.json','GitGuard.txt','Startup.lnk','Navigation.lnk','Installed-WD1.json'){
  $fresh=Join-Path $snapshot ('New-'+$leaf)
  $hashName='New-'+$leaf
  if(!$m.Hashes.$hashName){continue}
  if((File-Hash $fresh) -ne $m.Hashes.$hashName){throw $ui.Version}
  Assert-Files $snapshot @($leaf,('New-'+$leaf))
  $dest=if($leaf -eq 'Startup.lnk'){$auto}elseif($leaf -eq 'Navigation.lnk'){$nav}else{Join-Path $app $leaf}
  Assert-Files ([IO.Path]::GetDirectoryName($dest)) @([IO.Path]::GetFileName($dest))
  if((File-Hash $dest) -ne (File-Hash $fresh)){
   if((File-Hash $dest) -ne (File-Hash "$snapshot\$leaf")){throw ($ui.UnsafeFile -f $dest)}
   Replace-File $fresh $dest
  }
  if($leaf -in 'History.json','WorkspacePaths.json'){Replace-File $fresh ($dest+'.bak')}
 }
 # lab:moveState
 $ws=$to
 $watchArgs=$opts+' -Action Watch -Folder "'+$ws+'"'
 $null=Read-Integration
 Test-GuardHealth $false
 Invoke-Handler Validate $ws
 Show-Stage 'watch'
 Start-WDWatch -Staged
 [IO.File]::Delete($moveJournal)
 [WDChange]::SHChangeNotify(0x8000000,0,[IntPtr]::Zero,[IntPtr]::Zero)
 $result=$ui.MoveDone -f $to,$from
 if($cross){$result+=[Environment]::NewLine+($ui.MoveBackup -f $held)}
 return $result
}
function Invoke-StorageMove {
 if($resume -or $Remove -or $LanguageOnly){throw $ui.Version}
 if(!('WorkspaceIdentity' -as [type])){& (Join-Path $PSScriptRoot 'WorkspaceDesktop.ps1') -Action LoadIdentity -Folder $ws}
 if($Operation -eq 'move'){
  $from=$ws
  $to=$selected
  if($kind -ne 'same' -or !$to){throw $ui.Version}
  Ensure-Real $from
  Invoke-Handler Sync $from
 }else{
  Assert-Files $app @('Move.pending')
  $m=[IO.File]::ReadAllText($moveJournal)|ConvertFrom-Json
  $from=$m.From
  $to=$m.To
  if($ws -notin $from,$to){throw $ui.Storage}
 }
 Assert-WDPath $from
 Assert-WDPath $to
 if((Under-Root $to $from) -or (Under-Root $from $to)){throw $ui.Storage}
 Ensure-Real ([IO.Path]::GetDirectoryName($from))
 Test-StorageLocation $to
 if($Operation -eq 'move'){
  if((Get-Item -LiteralPath $to -Force -ErrorAction SilentlyContinue) -or ![IO.Directory]::Exists([IO.Path]::GetDirectoryName($to))){throw ($ui.Exists -f $to)}
  # Probe the requested volume before stopping the active installation.
  & { $ws=$to; Test-Environment }
 }
 $guard=[Threading.Mutex]::new($false,('Local\WorkspaceDesktop_'+$sid))
 $heldLock=$false
 $restart=$false
 try{
  $restart=Stop-WDWatch
  try{$heldLock=$guard.WaitOne(15000)}catch [Threading.AbandonedMutexException]{$heldLock=$true}
  if(!$heldLock){throw $ui.Busy}
  if($Operation -eq 'move'){
   Prepare-Move
   $m=[IO.File]::ReadAllText($moveJournal)|ConvertFrom-Json
  }
  $answer=Publish-Move
  $restart=$false
  return $answer
 }finally{
  if($heldLock){$guard.ReleaseMutex()}
  $guard.Dispose()
  if($restart -and ![IO.File]::Exists($moveJournal)){Start-WDWatch}
 }
}
