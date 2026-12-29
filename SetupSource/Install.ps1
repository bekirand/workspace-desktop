param([ValidateSet('normal','inspect','update','repair','recover','diagnose')]$Operation='normal',[switch]$Remove,[switch]$Pin,[switch]$LanguageOnly,[ValidateSet('auto','ru','en')]$Language='auto')
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Language.ps1')
$ui=Get-WDStrings $Language
$report=Join-Path $PSScriptRoot 'result.txt'
$enc=[Text.UTF8Encoding]::new($true)
$created=@()
$madeKeys=@()
$shortcuts=@()
$notes=@()
$watch=$null
$started=$false
$owned=$false
# Progress stays inside this setup process's temporary directory.
function Show-Stage([string]$name){
 try{[IO.File]::AppendAllText((Join-Path $PSScriptRoot 'steps.txt'),$name+[Environment]::NewLine)}catch{}
}
Show-Stage 'system'
function Finish($msg,$code){
 [IO.File]::WriteAllText($report,$msg,$enc)
 exit $code
}
function Ensure-Real($path){
 $cur=[IO.Path]::GetFullPath($path)
 while($cur){
  if(Test-Path -LiteralPath $cur){
   $i=Get-Item -LiteralPath $cur -Force
   if(!$i.PSIsContainer -or ($i.Attributes -band 1024)){throw ($ui.RealDirectory -f $cur)}
  }
  $cur=[IO.Path]::GetDirectoryName($cur)
 }
}
function Ensure-Dir($path){
 Ensure-Real $path
 if(!(Test-Path -LiteralPath $path)){
  [void][IO.Directory]::CreateDirectory($path)
  $script:created+=$path
 }
}
function Disable-Keys{
 foreach($v in $script:madeKeys){
  $key=$prefix+$v
  $cmd=$reg.OpenSubKey($key+'\command')
  if($cmd){
   $value=$cmd.GetValue('')
   $cmd.Close()
   if($value -and $value -ne (Command-Line $v)){throw ($ui.ChangedCommand -f $key)}
   $reg.DeleteSubKey($key+'\command',$false)
  }
  $reg.DeleteSubKey($key,$false)
 }
}
function Command-Line($verb){return ('"'+$ps+'" '+$opts+' -Action '+$verb+' -Folder "%1"')}
function Invoke-Handler($verb,$folder){
 $msg=& $ps -NoProfile -NoLogo -STA -NonInteractive -ExecutionPolicy RemoteSigned -File $handler -Action $verb -Folder $folder -TestMode 2>&1
 if($LASTEXITCODE){throw ($ui.SetupError -f $verb,$msg)}
}
function Test-Shortcut($file,$target,$arguments){
 $item=$wsh.CreateShortcut($file)
 return ($item.TargetPath -eq $target -and $item.Arguments -eq $arguments)
}
function Make-Shortcut($file,$target,$arguments,$wd){
 if(Test-Path -LiteralPath $file){throw ($ui.Exists -f $file)}
 $item=$wsh.CreateShortcut($file)
 $item.TargetPath=$target
 $item.WorkingDirectory=$wd
 if($arguments){$item.Arguments=$arguments;$item.WindowStyle=7}
 $item.Save()
 $script:shortcuts+=@{File=$file;Target=$target;Arguments=$arguments}
 if(!(Test-Shortcut $file $target $arguments)){throw ($ui.ShortcutFailed -f $file)}
}
function Backup-App{
 if((Test-Path -LiteralPath $app) -and $owned){
  $to=$app+'-backup-'+[guid]::NewGuid().ToString('N').Substring(0,8)
  [IO.Directory]::Move($app,$to)
  return $to
 }
}
function Test-Environment {
 if(![Environment]::Is64BitProcess -or $PSVersionTable.PSVersion.Minor -lt 1){throw $ui.RequiresPS}
 if(!$shell.NameSpace($desk)){throw $ui.SystemFolders}
 $id=[guid]::NewGuid().ToString('N')
 $parent=[IO.Path]::GetDirectoryName($app)
 $base=Join-Path $parent ('WD-Probe-'+$id)
 $one=Join-Path $base 'one'
 $two=Join-Path $base 'two'
 $link=Join-Path $base 'link'
 $ownedProbe=$false
 $step='PowerShell / NTFS'
 try{
  if(!('WorkspaceIdentity' -as [type])){& (Join-Path $PSScriptRoot 'WorkspaceDesktop.ps1') -Action LoadIdentity -Folder $ws}
  Show-Stage 'access'
  $step=$ui.ProbeWrite
  foreach($dir in $desk,$startup,$ws,$app){
   if(![IO.Directory]::Exists($dir)){
    if($dir -eq $app -or $dir -eq $ws){$dir=[IO.Path]::GetDirectoryName($dir)}else{throw $ui.SystemFolders}
   }
   $file=Join-Path $dir ('.wd-'+$id+'.tmp')
   $stream=[IO.FileStream]::new($file,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None,1,[IO.FileOptions]::DeleteOnClose)
   try{$stream.WriteByte(1)}finally{$stream.Dispose()}
  }
  if(Test-Path -LiteralPath $base){throw $ui.NameTaken}
  [void][IO.Directory]::CreateDirectory($base)
  $ownedProbe=$true
  Ensure-Real $base
  [void][IO.Directory]::CreateDirectory($one)
  Show-Stage 'identity'
  $step='NTFS File ID'
  $fid=[WorkspaceIdentity]::Id($one)
  if(!$fid){throw $ui.InvalidRoot}
  [IO.Directory]::Move($one,$two)
  if([WorkspaceIdentity]::Locate($base,$fid) -ne $two){throw $ui.InvalidRoot}
  [void][IO.Directory]::CreateDirectory($one)
  Show-Stage 'junction'
  $step='NTFS Junction'
  # lab:probe
  $null=New-Item -ItemType Junction -Path $link -Target $one
  $entry=Get-Item -LiteralPath $link -Force
  if($entry.LinkType -ne 'Junction' -or @($entry.Target)[0] -ne $one){throw $ui.WrongTarget}
  $step='NTFS Junction / DeviceIoControl'
  [WorkspaceIdentity]::Point($link,$one,$two)
  $entry=Get-Item -LiteralPath $link -Force
  if($entry.LinkType -ne 'Junction' -or @($entry.Target)[0] -ne $two -or ![IO.Directory]::Exists($link)){throw $ui.WrongTarget}
  $step='NTFS Junction / read'
  $token=Join-Path $two $id
  $stream=[IO.FileStream]::new($token,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,([IO.FileShare]::Read -bor [IO.FileShare]::Delete),1,[IO.FileOptions]::DeleteOnClose)
  try{
   $stream.WriteByte(42)
   $stream.Flush()
   $reader=[IO.File]::Open((Join-Path $link $id),[IO.FileMode]::Open,[IO.FileAccess]::Read,[IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
   try{if($reader.ReadByte() -ne 42){throw $ui.WrongTarget}}finally{$reader.Dispose()}
  }finally{$stream.Dispose()}
  Show-Stage 'visibility'
  $step='attrib.exe /L'
  foreach($flag in '+H','-H'){
   & "$env:WINDIR\System32\attrib.exe" $flag $link /L | Out-Null
   if($LASTEXITCODE -or [bool]((Get-Item -LiteralPath $link -Force).Attributes -band 2) -ne ($flag -eq '+H') -or ((Get-Item -LiteralPath $two -Force).Attributes -band 2)){throw $ui.FlagFailed}
  }
  $step='NTFS Junction / unlink'
  [IO.Directory]::Delete($link,$false)
  if([WorkspaceIdentity]::Id($two) -ne $fid){throw $ui.WrongTarget}
 }catch{throw ($ui.ProbeError -f $step,$_.Exception.Message)}
 finally{
  if($ownedProbe){
   Ensure-Real $base
   foreach($path in $link,$one,$two){
    $item=Get-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
    if(!$item){continue}
    if(($item.Attributes -band 1024) -and ($path -ne $link -or $item.LinkType -ne 'Junction' -or @($item.Target)[0] -notin @($one,$two))){throw ($ui.UnsafeFile -f $path)}
    [IO.Directory]::Delete($path,$false)
   }
   [IO.Directory]::Delete($base,$false)
  }
 }
}
function Test-Integration([bool]$off){
 $resume=$off
 $labels=Read-Integration
 $evt=$null
 $running=[Threading.EventWaitHandle]::TryOpenExisting($signalName,[ref]$evt)
 if($running){$evt.Dispose()}
 if($off){
  if($running){throw $ui.Busy}
  return
 }
 if(![IO.File]::Exists($auto)){throw $ui.ChangedStartup}
 if(!$running -or ($watch -and $watch.HasExited)){throw $ui.NotRunning}
 $expected=Get-WDStrings (Get-WDMode $app)
 foreach($v in $verbs.Keys){
  if($labels[$v] -cne $expected[$v]){throw $ui.MenuChanged}
 }
}
function Test-Health([bool]$off){
 if((Inspect-App) -ne "same|$releaseName"){throw $ui.Version}
 Invoke-Handler Validate $ws
 Show-Stage 'integration'
 Test-Integration $off
 # lab:post
}
function Invoke-Diagnostics {
 if($kind -eq 'install'){Finish $ui.ProbeOK 0}
 Show-Stage 'files'
 if($kind -eq 'repair'){throw $ui.ProbeRepair}
 if($kind -eq 'recover'){throw $ui.Pending}
 if($kind -ne 'same'){throw $ui.Version}
 Test-Health $resume
 if($resume){Finish $ui.ProbeOff 0}
 Finish $ui.ProbeInstalled 0
}


try{
 . (Join-Path $PSScriptRoot 'Upgrade.ps1')
 $ws=Join-Path $HOME 'workspace'
 $app=Join-Path $env:LOCALAPPDATA 'WorkspaceDesktop'
 $desk=[Environment]::GetFolderPath('DesktopDirectory')
 $publicDesk=[Environment]::GetFolderPath('CommonDesktopDirectory')
 $startup=[Environment]::GetFolderPath('Startup')
 $auto=Join-Path $startup 'WorkspaceDesktop Recovery.lnk'
 $nav=Join-Path $desk '00. Workspace.lnk'
 $ps=Join-Path $PSHOME 'powershell.exe'
 $handler=Join-Path $app 'WorkspaceDesktop.ps1'
 $marker=Join-Path $app 'Installed-WD1.json'
 $disabled=Join-Path $app 'Disabled-WD1.json'
 $resume=([IO.File]::Exists($disabled) -and ![IO.File]::Exists($marker))
 $record=if($resume){$disabled}else{$marker}
 $pending=Join-Path $app 'Update.pending'
 $backupRoot=$app+'-backups'
 $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
 $signalName='Local\WorkspaceDesktopStop_'+$sid
 Ensure-Real $app
 $plan=Inspect-App
 $kind=$plan.Split('|')[0]
 if($Operation -eq 'inspect'){Finish $plan 0}
 if($Operation -eq 'normal'){
  if($kind -notin 'install','same'){throw $ui.Version}
  if($kind -eq 'same' -and !$resume -and !$Remove -and !$LanguageOnly){throw $ui.Version}
 }elseif($Operation -ne 'diagnose' -and $Operation -ne $kind -and !($Operation -eq 'repair' -and $kind -eq 'same')){throw $ui.Version}
 $opts='-NoLogo -STA -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy RemoteSigned -File "'+$handler+'"'
 $watchArgs=$opts+' -Action Watch -Folder "'+$ws+'"'
 $prefix='Software\Classes\Directory\shell\WorkspaceDesktop.'
 $reg=[Microsoft.Win32.Registry]::CurrentUser
 $verbs=@{Show=$ui.Show;Hide=$ui.Hide;History=$ui.History}
 $wsh=New-Object -ComObject WScript.Shell
 $shell=New-Object -ComObject Shell.Application
 Add-Type -TypeDefinition 'using System;using System.Runtime.InteropServices;public class WDChange { [DllImport("shell32.dll")]public static extern void SHChangeNotify(int id,int flags,IntPtr p1,IntPtr p2); }'
 Ensure-Real $app
 if($Remove -or $LanguageOnly){
  Show-Stage 'settings'
  if(![IO.File]::Exists((Join-Path $app 'Language.ps1'))){throw $ui.Version}
  if(!(Test-Path -LiteralPath $marker) -or ([IO.File]::ReadAllText($marker)|ConvertFrom-Json).App -ne $app){throw $ui.NotInstalled}
  if((Test-Path -LiteralPath $auto) -and !(Test-Shortcut $auto $ps $watchArgs)){throw $ui.ChangedStartup}
  foreach($v in $verbs.Keys){
   $key=$reg.OpenSubKey($prefix+$v+'\command')
   try{
    if(($LanguageOnly -and !$key) -or ($key -and $key.GetValue('') -ne (Command-Line $v))){throw ($ui.ChangedVerb -f $v)}
   }finally{if($key){$key.Close()}}
  }
  if($LanguageOnly){
   Set-WDLanguage $app $Language
   Finish $ui.Saved 0
  }
  $null=Stop-WDWatch
  if(Test-Path -LiteralPath $auto){[IO.File]::Delete($auto)}
  $madeKeys=@($verbs.Keys)
  Disable-Keys
  [IO.File]::Move($marker,$disabled)
  [WDChange]::SHChangeNotify(0x8000000,0,[IntPtr]::Zero,[IntPtr]::Zero)
  Finish $ui.Disabled 0
 }
 if($Operation -eq 'normal' -and $resume){
  $old=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($disabled))
  if($old.App -ne $app -or $old.Workspace -ne $ws){throw $ui.AppLocation}
  foreach($n in 'WorkspaceDesktop.ps1','Places.ps1','Language.ps1'){
   if([IO.File]::ReadAllText((Join-Path $app $n)) -cne [IO.File]::ReadAllText((Join-Path $PSScriptRoot $n))){throw $ui.Version}
  }
 }elseif($Operation -eq 'normal' -and (Test-Path -LiteralPath $app)){throw ($ui.Existing -f $app)}
 if($PSVersionTable.PSVersion.Major -ne 5 -or $ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage'){throw $ui.RequiresPS}
 if(!$desk -or !$startup -or !$publicDesk){throw $ui.SystemFolders}
 foreach($p in $ws,$desk,$app,$startup){Ensure-Real $p}
 $volume=[IO.Path]::GetPathRoot($ws)
 $drive=[IO.DriveInfo]::new($volume)
 if($drive.DriveType -ne 'Fixed' -or $drive.DriveFormat -ne 'NTFS' -or [IO.Path]::GetPathRoot($desk) -ne $volume -or [IO.Path]::GetPathRoot($app) -ne $volume){throw $ui.Volume}
 foreach($cloud in @($env:OneDrive,$env:OneDriveConsumer,$env:OneDriveCommercial)){
  if($cloud -and ($desk+'\').StartsWith($cloud.TrimEnd('\')+'\',[StringComparison]::OrdinalIgnoreCase)){throw $ui.Cloud}
 }
 if($desk -match '\\OneDrive[^\\]*(\\|$)' -or ($ws+'\').StartsWith($desk+'\',[StringComparison]::OrdinalIgnoreCase) -or ($desk+'\').StartsWith($ws+'\',[StringComparison]::OrdinalIgnoreCase)){throw $ui.Redirect}
 if($Operation -ne 'recover'){Test-Environment}
 if($Operation -eq 'diagnose'){Invoke-Diagnostics}
 if($Operation -ne 'normal'){
  $result=Update-Release $plan
  Finish $result 0
 }
 if(Test-Path -LiteralPath $auto){throw ($ui.StartupTaken -f $auto)}
 foreach($v in $verbs.Keys){if($reg.OpenSubKey($prefix+$v)){throw ($ui.VerbExists -f $v)}}
 Show-Stage 'files'
 $started=$true
 if(!$resume){
 $n='00. Workspace'
  foreach($base in @($desk,$publicDesk)){
   foreach($suffix in '','.lnk','.url'){
    $candidate=Join-Path $base ($n+$suffix)
    if(Test-Path -LiteralPath $candidate){throw ($ui.DesktopTaken -f $candidate)}
   }
  }
 foreach($i in Get-ChildItem -LiteralPath $desk -Force -Directory){
  if($i.LinkType -eq 'Junction' -and @($i.Target)[0] -and @($i.Target)[0].StartsWith($ws+'\',[StringComparison]::OrdinalIgnoreCase)){throw ($ui.AlreadyLinked -f $($i.FullName))}
 }

 Ensure-Dir $ws
 [void][IO.Directory]::CreateDirectory($app)
 $owned=$true
 foreach($leaf in 'WorkspaceDesktop.ps1','Places.ps1','Language.ps1','LICENSE'){
  [IO.File]::Copy((Join-Path $PSScriptRoot $leaf),(Join-Path $app $leaf),$false)
 }
 }else{
  if(![IO.Directory]::Exists($ws)){throw ($ui.Missing -f $ws)}
 }
 foreach($v in $verbs.Keys){
  if($reg.OpenSubKey($prefix+$v)){throw $ui.MenuChanged}
  $key=$reg.CreateSubKey($prefix+$v)
  $madeKeys+=$v
  $key.SetValue('AppliesTo',('System.ItemPathDisplay:~<"'+$ws+'\"'))
  $key.SetValue('MUIVerb',$verbs[$v])
  $key.SetValue('MultiSelectModel','Single')
  $key.SetValue('NeverDefault','')
  $cmd=$key.CreateSubKey('command')
  $cmd.SetValue('',(Command-Line $v))
  $cmd.Close()
  $key.Close()
 }
 $before=Get-WDMode $app
 Set-WDLanguage $app $Language
 $languageWritten=$true
 Show-Stage 'shell'
 Invoke-Handler Sync $ws
 if(!$resume){Make-Shortcut $nav $ws '' $ws}
 Make-Shortcut $auto $ps $watchArgs $app
 [WDChange]::SHChangeNotify(0x8000000,0,[IntPtr]::Zero,[IntPtr]::Zero)
 Show-Stage 'watch'
 Start-WDWatch
 $state=New-ReleaseState $null
 if($resume){[IO.File]::Move($disabled,$marker)}else{[IO.File]::WriteAllText($marker,($state|ConvertTo-Json -Depth 10),$enc)}
 $markerWritten=$true
 $record=$marker
 Show-Stage 'verify'
 Test-Health $false
 if(!$resume -and !(Test-Shortcut $nav $ws '')){throw ($ui.ShortcutFailed -f $nav)}
 if($resume){Finish $ui.Enabled 0}
 if($Pin){
  try{
   $qa=$shell.Namespace('shell:::{679f85cb-0220-4080-b29b-5540cc05aab6}')
   if(!$qa){throw 'Unavailable'}
   if(!@($qa.Items()|Where-Object Path -eq $ws).Count){
    $shell.Namespace([IO.Path]::GetDirectoryName($ws)).ParseName('workspace').InvokeVerb('pintohome')
    Start-Sleep -Milliseconds 650
    if(!@($qa.Items()|Where-Object Path -eq $ws).Count){throw 'Unavailable'}
   }
  }catch{$notes+=$ui.PinFailed}
 }
 Finish ($ui.Complete+($notes -join "`n")) 0
}catch{
 $reason=$_.Exception.Message
 $errors=@()
 if($started){
  if($watch -and !$watch.HasExited){
   try{
    $evt=[Threading.EventWaitHandle]::OpenExisting('Local\WorkspaceDesktopStop_'+[Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
    [void]$evt.Set()
    [void]$watch.WaitForExit(5000)
   }catch{}
   if(!$watch.HasExited){try{$watch.Kill();$watch.WaitForExit()}catch{$errors+=$_.Exception.Message}}
  }
  foreach($link in $shortcuts){
   try{if(Test-Shortcut $link.File $link.Target $link.Arguments){[IO.File]::Delete($link.File)}}catch{$errors+=$_.Exception.Message}
  }
  if($resume -and $markerWritten){
   try{[IO.File]::Move($marker,$disabled)}catch{$errors+=$_.Exception.Message}
  }
  if($resume -and $languageWritten){try{Set-WDLanguage $app $before}catch{$errors+=$_.Exception.Message}}
  try{Disable-Keys}catch{$errors+=$_.Exception.Message}
  try{$to=Backup-App;if($to){$errors+=($ui.Backup -f $to)}}catch{$errors+=$_.Exception.Message}
  [array]::Reverse($created)
  foreach($p in $created){
   try{if(($p -eq $ws -or [IO.Path]::GetDirectoryName($p) -eq $ws) -and !((Get-Item -LiteralPath $p -Force).Attributes -band 1024)){[IO.Directory]::Delete($p,$false)}}catch{$errors+=$_.Exception.Message}
  }
 }
 Finish (($ui.Stopped -f $reason)+($errors -join "`n")) 1
}
