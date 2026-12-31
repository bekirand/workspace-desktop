param(
 [Parameter(Mandatory=$true)][ValidateSet('Show','Hide','Sync','Watch','History','Validate','LoadIdentity')][string]$Action,
 [Parameter(Mandatory=$true)][string]$Folder,
 [switch]$Staged,
 [switch]$TestMode
)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'Language.ps1')
$ui=Get-WDStrings (Get-WDMode)
function Fail([string]$Why){throw $Why}
function Read-LinkTarget($Link){
 if($Link.LinkType -ne 'Junction'){Fail $ui.NameCollision}
 $target=@($Link.Target)[0]
 if(!$target -or ![IO.Path]::IsPathRooted($target)){Fail $ui.MissingTarget}
 return [IO.Path]::GetFullPath($target).TrimEnd('\')
}
function Get-WorkspaceLinks {
 foreach($entry in Get-ChildItem -LiteralPath $desk -Force -Directory){
  if($entry.LinkType -ne 'Junction' -or $entry.Name -match '^WD-Probe-[a-f0-9]{32}$'){continue}
  $t=@($entry.Target)[0]
  if($t -and $t.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){
   [pscustomobject]@{Source=(Read-LinkTarget $entry);Icon=$entry;Hidden=[bool]($entry.Attributes -band 2)}
  }
 }
}
function Update-WorkspaceMenu {
 # A long-lived watcher must not undo changes made in another process.
 Update-WDLabels (Get-WDStrings (Get-WDMode))
 $links=@(Get-WorkspaceLinks | Where-Object {!$_.Hidden})
 $visible=@($links | ForEach-Object {$_.Source})
 $desktopShell=(New-Object -ComObject Shell.Application).Namespace($desk)
 $ids=@(foreach($row in $links){
  $node=$desktopShell.ParseName($row.Icon.Name)
  if(!$node){continue}
  $id=$node.ExtendedProperty('System.FileFRN')
  if(!$id -or "$id" -notmatch '^[0-9]+$'){continue}
  'System.FileFRN:='+$id
 })
 $base='System.ItemPathDisplay:~<"'+$root+'\"'
 $filters=@{Show=$base;Hide='System.ItemPathDisplay:="'+$root+'" AND '+$base}
 if($visible.Count){
  $group='('+(($visible | Sort-Object -Unique | ForEach-Object {'System.ItemPathDisplay:="'+$_+'"'}) -join ' OR ')+')'
  $filters.Show=$base+' AND NOT '+$group
  $desktopGroup='(System.ItemFolderPathDisplay:="'+$desk+'" AND ('+($ids -join ' OR ')+'))'
  $filters.Hide='('+$base+' AND '+$group+')'
  if($ids.Count){$filters.Hide+=' OR '+$desktopGroup}
 }
 $filters.History=$base
 if($ids.Count){$filters.History=$base+' OR '+$desktopGroup}
 foreach($verb in 'Show','Hide','History'){
  $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Classes\Directory\shell\WorkspaceDesktop.'+$verb,$true)
  try{if($key.GetValue('AppliesTo') -cne $filters[$verb]){$key.SetValue('AppliesTo',$filters[$verb])}}finally{if($key){$key.Close()}}
 }
}
$guard=[Threading.Mutex]::new($false,'Local\WorkspaceDesktop_'+[Security.Principal.WindowsIdentity]::GetCurrent().User.Value)

$root=if($Action -eq 'LoadIdentity'){$Folder}else{Get-WDStorage $PSScriptRoot}
if($Action -ne 'LoadIdentity'){
 for($ancestor=$root;$ancestor;$ancestor=[IO.Path]::GetDirectoryName($ancestor)){
  if(![IO.Directory]::Exists($ancestor) -or ([IO.File]::GetAttributes($ancestor) -band 1024)){throw ($ui.Missing -f $ancestor)}
 }
}
$desk=[Environment]::GetFolderPath('DesktopDirectory')
$historyFile=Join-Path $PSScriptRoot 'History.json'
function Write-Problem($message){
 $log=Join-Path $PSScriptRoot 'Recovery.log'
 if((Test-Path -LiteralPath $log) -and (Get-Item -LiteralPath $log).Length -gt 524288){[IO.File]::WriteAllText($log,'')}
 [IO.File]::AppendAllText($log,((Get-Date -Format s)+' '+$message+[Environment]::NewLine))
}
function Test-SafeSource([string]$src){
 if(!$src.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFullPath($src) -ne $src -or $src.Substring($root.Length).Contains(':')){return $false}
 $d=Get-Item -LiteralPath $src -Force -ErrorAction SilentlyContinue
 if(!$d -or !$d.PSIsContainer -or $d.FullName -ne $src){return $false}
 while($d){
  if($d.Attributes -band [IO.FileAttributes]::ReparsePoint){return $false}
  if($d.FullName -eq $root){return $true}
  $d=$d.Parent
 }
 return $false
}
function Restore-Name($leaf,$src){
 if(!$leaf -or $leaf -in @('.','..') -or $leaf.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $leaf.TrimEnd(' ','.') -ne $leaf){return}
 $dest=Join-Path $desk $leaf
 if([IO.Path]::GetDirectoryName($dest) -ne $desk -or !(Test-SafeSource $src)){return}
 foreach($base in @($desk,[Environment]::GetFolderPath('CommonDesktopDirectory'))){
  foreach($suffix in '','.lnk','.url'){
   if(Test-Path -LiteralPath (Join-Path $base ($leaf+$suffix))){return}
  }
 }
 New-HiddenAlias $dest $src
}
function New-HiddenAlias($dest,$src){
 # Rename the junction on its own volume, even when the target is on another disk.
 $stageDir=[IO.Path]::GetDirectoryName($dest)
 $tmp=Join-Path $stageDir ('pending-'+[guid]::NewGuid().ToString('N'))
 try{
  # PowerShell воспринимает скобки в Target как шаблон.
  $null=New-Item -ItemType Junction -Path $tmp -Target $PSScriptRoot
  [WorkspaceIdentity]::Point($tmp,$PSScriptRoot,$src)
  $check=Get-Item -LiteralPath $tmp -Force
  if((Read-LinkTarget $check) -ne $src){throw $ui.WrongTarget}
  & "$env:WINDIR\System32\attrib.exe" +H $tmp /L | Out-Null
  if($LASTEXITCODE -or !((Get-Item -LiteralPath $tmp -Force).Attributes -band 2)){throw $ui.FlagFailed}
  [IO.Directory]::Move($tmp,$dest)
 }finally{
  $staged=Get-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
  if($staged -and $staged.FullName -ceq $tmp -and $staged.LinkType -eq 'Junction' -and @($staged.Target)[0] -in @($src,$PSScriptRoot) -and [IO.Path]::GetDirectoryName($tmp) -ceq $stageDir){[IO.Directory]::Delete($tmp,$false)}
 }

}
Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using Microsoft.Win32.SafeHandles;
public static class WorkspaceIdentity {
 [StructLayout(LayoutKind.Sequential)] struct Info { public uint attr,a,b,c,d,e,f,volume,hi,lo,links,indexHi,indexLo; }
 [StructLayout(LayoutKind.Sequential)] struct FileId {public int size,kind; public long value,extra;}
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern SafeFileHandle CreateFile(string p,uint access,int share,IntPtr security,int mode,int flags,IntPtr template);
 [DllImport("kernel32.dll",SetLastError=true)] static extern bool GetFileInformationByHandle(SafeFileHandle h,out Info info);
 [DllImport("kernel32.dll",SetLastError=true)] static extern SafeFileHandle OpenFileById(SafeFileHandle volume,ref FileId fid,uint access,int share,IntPtr sec,int flags);
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern uint GetFinalPathNameByHandle(SafeFileHandle h,StringBuilder s,int len,int flags);
 static SafeFileHandle Open(string p){return CreateFile(p,0,7,IntPtr.Zero,3,0x02200000,IntPtr.Zero);}
 public static string Id(string path){
  using(var h=Open(path)){Info i;if(h.IsInvalid||!GetFileInformationByHandle(h,out i)||(i.attr&16)==0)return null;
   return i.volume.ToString("X8")+i.indexHi.ToString("X8")+i.indexLo.ToString("X8");}
 }
 public static string Locate(string root,string id){
  if(id==null||id.Length!=24)return null;
  var f=new FileId{size=24,value=Convert.ToInt64(id.Substring(8),16)};
  using(var v=Open(root)){
   if(v.IsInvalid)return null;
   using(var h=OpenFileById(v,ref f,0,7,IntPtr.Zero,0x02200000)){
    if(h.IsInvalid)return null;
    var s=new StringBuilder(32768);
    if(GetFinalPathNameByHandle(h,s,s.Capacity,0)==0)return null;
    string p=s.ToString();
    if(p.StartsWith(@"\\?\"))p=p.Substring(4);
    if(!p.StartsWith(root+@"\",StringComparison.OrdinalIgnoreCase)||Id(p)!=id)return null;
    return p;
   }
  }
 }
 [DllImport("kernel32.dll",SetLastError=true)] static extern bool DeviceIoControl(SafeFileHandle h,uint code,byte[] input,int size,byte[] output,int len,out int bytes,IntPtr ov);
 public static void Point(string path,string previous,string dest){
  using(var h=CreateFile(path,0x40000000,3,IntPtr.Zero,3,0x02200000,IntPtr.Zero)){
   int n; var old=new byte[16384];
   if(h.IsInvalid||!DeviceIoControl(h,0x900a8,null,0,old,old.Length,out n,IntPtr.Zero)||n<16||BitConverter.ToUInt32(old,0)!=0xa0000003)throw new IOException("Cannot verify junction "+path);
   string current=Encoding.Unicode.GetString(old,16+BitConverter.ToUInt16(old,8),BitConverter.ToUInt16(old,10));
   if(!String.Equals(current.TrimEnd('\\'),@"\??\"+previous,StringComparison.OrdinalIgnoreCase))throw new IOException("Changed junction "+path);
   byte[] a=Encoding.Unicode.GetBytes(@"\??\"+dest), b=Encoding.Unicode.GetBytes(dest);
   using(var m=new MemoryStream())using(var w=new BinaryWriter(m)){
    w.Write(0xa0000003u);w.Write((ushort)(12+a.Length+b.Length));w.Write((ushort)0);
    w.Write((ushort)0);w.Write((ushort)a.Length);w.Write((ushort)(a.Length+2));w.Write((ushort)b.Length);
    w.Write(a);w.Write((ushort)0);w.Write(b);w.Write((ushort)0);
    if(!DeviceIoControl(h,0x900a4,m.ToArray(),(int)m.Length,null,0,out n,IntPtr.Zero))throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error());
   }
  }
 }
}
'@

if($Action -eq 'LoadIdentity'){$guard.Dispose();return}
$indexFile=Join-Path $PSScriptRoot 'WorkspacePaths.json'
function Write-Atomic($path,$text){
 $tmp=$path+'.'+[guid]::NewGuid().ToString('N')
 [IO.File]::WriteAllText($tmp,$text,[Text.UTF8Encoding]::new($true))
 if([IO.File]::Exists($path)){[IO.File]::Replace($tmp,$path,($tmp+'.old'));[IO.File]::Delete($tmp+'.old')}
 else{[IO.File]::Move($tmp,$path)}
}
function Save-State($path,$text){
 Write-Atomic $path $text
 Write-Atomic ($path+'.bak') $text
}
function Test-Leaf([string]$name){
 return ($name -and $name -notin '.','..' -and $name.TrimEnd(' ','.') -ceq $name -and $name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -lt 0)
}
function Read-State($path){
 $backup=$path+'.bak'
 foreach($candidate in $path,$backup){
  if(![IO.File]::Exists($candidate)){continue}
  try{
   $raw=[IO.File]::ReadAllText($candidate)
   $data=ConvertFrom-Json -InputObject $raw
   if($data.Version -ne 1){throw 'version'}
   $seen=@{}
   if($path -eq $historyFile){
    if($data.Links -isnot [array]){throw 'links'}
    foreach($r in $data.Links){
     if(!(Test-Leaf $r.Name) -or $seen[$r.Name] -or !$r.Source.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFullPath($r.Source) -ne $r.Source -or ($r.SourceId -and $r.SourceId -notmatch '^[A-F0-9]{24}$') -or $r.Preferred -isnot [bool]){throw 'link'}
     $seen[$r.Name]=1
    }
   }else{
    if($data.Folders -isnot [array] -or $data.Aliases -isnot [array]){throw 'index'}
    foreach($r in $data.Folders){
     if($r.Id -notmatch '^[A-F0-9]{24}$' -or $seen[$r.Id] -or $r.Parent -notmatch '^[A-F0-9]{24}$' -or !(Test-Leaf $r.Name) -or !$r.Path.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase) -or [IO.Path]::GetFullPath($r.Path) -ne $r.Path -or [IO.Path]::GetFileName($r.Path) -ne $r.Name){throw 'folder'}
     $seen[$r.Id]=1
    }
    foreach($r in $data.Aliases){
     if(!(Test-Leaf $r.Name) -or !$seen[$r.Target] -or $r.Parent -notmatch '^[A-F0-9]{24}$' -or ($r.LinkId -and $r.LinkId -notmatch '^[A-F0-9]{24}$')){throw 'alias'}
    }
   }
  }catch{continue}
  if($Action -eq 'Validate'){return $data}
  if($candidate -ne $path){
   if([IO.File]::Exists($path)){[IO.File]::Copy($path,$path+'.damaged-'+[guid]::NewGuid().ToString('N'))}
   Write-Atomic $path $raw
   Write-Problem ($ui.Recovered -f $path)
  }elseif(![IO.File]::Exists($backup) -or [IO.File]::ReadAllText($backup) -cne $raw){Write-Atomic $backup $raw}
  return $data
 }
 throw ($ui.BadHistory -f $path)
}
function In-Repository($parent){
 while($parent){
  if($parent -ne $root -and !$parent.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){break}
  if(Test-Path -LiteralPath (Join-Path $parent '.git')){return $true}
  $parent=[IO.Path]::GetDirectoryName($parent)
 }
 return $false
}
function Save-Index {
 $value=ConvertTo-Json -InputObject ([ordered]@{Version=1;Folders=@($index.Values|Sort-Object Id);Aliases=@($aliases.Values|Sort-Object Parent,Name)}) -Depth 6
 if($value -ceq $script:priorIndex){return}
 Save-State $indexFile $value
 $script:priorIndex=$value
}
function Add-FolderRecord([string]$path){
 if(!$path -or !$path.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){return}
 $id=[WorkspaceIdentity]::Id($path)
 if(!$id -or $index.ContainsKey($id)){return}
 if(![IO.Directory]::Exists($path) -or ([IO.File]::GetAttributes($path) -band 1024) -or !(Test-SafeSource $path)){return}
 $parent=[IO.Path]::GetDirectoryName($path)
 Add-FolderRecord $parent
 $index[$id]=[pscustomobject]@{Id=$id;Path=$path;Parent=[WorkspaceIdentity]::Id($parent);Name=[IO.Path]::GetFileName($path)}
 $present[$id]=$path
}
function Sync-Originals($savedLinks){
 $script:priorIndex=''
 $script:index=@{}
 $script:aliases=@{}
 $script:present=@{}
 $script:byPath=@{}
 if([IO.File]::Exists($indexFile) -or [IO.File]::Exists($indexFile+'.bak')){
  $data=Read-State $indexFile
  $script:priorIndex=[IO.File]::ReadAllText($indexFile)
  foreach($rec in $data.Folders){$index[$rec.Id]=$rec}
  foreach($a in $data.Aliases){$aliases[$a.Parent+'\'+$a.Name]=$a}
 }
 $rid=[WorkspaceIdentity]::Id($root)
 if(!$rid -or ([IO.File]::GetAttributes($root) -band 1024)){throw $ui.InvalidRoot}
 $present[$rid]=$root
 foreach($rec in @($index.Values)){
  $p=[WorkspaceIdentity]::Locate($root,$rec.Id)
  if(!$p){continue}
  if($rec.Path -cne $p){
   if(!(Test-SafeSource $p)){continue}
   $parent=[IO.Path]::GetDirectoryName($p)
   $pidNew=[WorkspaceIdentity]::Id($parent)
   $nameNew=[IO.Path]::GetFileName($p)
   if(($rec.Parent -ne $pidNew -or $rec.Name -ne $nameNew) -and !(In-Repository ([IO.Path]::GetDirectoryName($rec.Path)))){
    $key=$rec.Parent+'\'+$rec.Name
    $aliases[$key]=[pscustomobject]@{Parent=$rec.Parent;Name=$rec.Name;Target=$rec.Id;LinkId=''}
   }
   $rec.Path=$p
   $rec.Name=$nameNew
   $rec.Parent=$pidNew
   Add-FolderRecord $parent
  }
  $present[$rec.Id]=$p
 }
 foreach($top in [IO.Directory]::EnumerateDirectories($root)){
  try{
   if([IO.Path]::GetFileName($top) -match '^WD-Probe-[a-f0-9]{32}$' -or ([IO.File]::GetAttributes($top) -band 1024)){continue}
   Add-FolderRecord $top
   foreach($sub in [IO.Directory]::EnumerateDirectories($top)){
    if([IO.Path]::GetFileName($sub) -notmatch '^(\.|node_modules$|__pycache__$|venv$)'){Add-FolderRecord $sub}
   }
  }catch{Write-Problem "$top $_"}
 }
 foreach($r in $savedLinks){if(!$r.SourceId){Add-FolderRecord $r.Source}}
 foreach($row in Get-WorkspaceLinks){Add-FolderRecord $row.Source}
 foreach($id in $present.Keys){$byPath[$present[$id]]=$id}
 Save-Index
 foreach($a in $aliases.Values){
  $parent=$present[$a.Parent]
  $target=$present[$a.Target]
  if(!$parent -or !$target -or $parent -eq $target -or $parent.StartsWith($target+'\',[StringComparison]::OrdinalIgnoreCase)){continue}
  if(!$a.Name -or $a.Name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0 -or $a.Name -in '.','..'){continue}
  if(!$a.LinkId -and (In-Repository $parent)){continue}
  $old=Join-Path $parent $a.Name
  if($old -eq $target -or $target.StartsWith($old+'\',[StringComparison]::OrdinalIgnoreCase)){continue}
  try{
   $existing=[WorkspaceIdentity]::Id($old)
   if($existing -and (!$a.LinkId -or $existing -ne $a.LinkId)){continue}
   if(!$existing -and (Test-Path -LiteralPath $old)){continue}
   if($existing){
    $junction=Get-Item -LiteralPath $old -Force
    $prior=Read-LinkTarget $junction
    if($prior -eq $target){continue}
   }
   if(!(Test-SafeSource $target) -or ($parent -ne $root -and !(Test-SafeSource $parent))){continue}
   if([WorkspaceIdentity]::Id($target) -ne $a.Target -or [WorkspaceIdentity]::Id($parent) -ne $a.Parent){continue}
   if($existing){[WorkspaceIdentity]::Point($old,$prior,$target)}
   else{
    New-HiddenAlias $old $target
    $a.LinkId=[WorkspaceIdentity]::Id($old)
   }
  }catch{Write-Problem "Alias $old $_"}
 }
 Save-Index
}

function Sync-History {
 $savedLinks=@()
 $sourceIds=@{}
 $blocked=@{}
 $script:conflicts=@{}

 $all=@{}
 $script:preferred=@{}
 $raw=''
 if([IO.File]::Exists($historyFile) -or [IO.File]::Exists($historyFile+'.bak')){
  $state=Read-State $historyFile
  $raw=[IO.File]::ReadAllText($historyFile)
  $savedLinks=@($state.Links)
 }
 Sync-Originals $savedLinks
 if($savedLinks.Count){
  foreach($r in $savedLinks){
   $sourceId=$r.SourceId
   if(!$sourceId){$sourceId=$byPath[$r.Source]}
   if($sourceId){
    $sourceIds[$r.Name]=$sourceId
    $newPath=$present[$sourceId]
    if(!$newPath){
    $blocked[$r.Name]=$true
    if($byPath[$r.Source] -and $byPath[$r.Source] -ne $sourceId){$script:conflicts[$r.Source]=$true}
   }
    elseif($newPath -cne $r.Source){
     $iconPath=Join-Path $desk $r.Name
     if([IO.Path]::GetDirectoryName($iconPath) -ne $desk){throw $ui.InvalidName}
     $ic=Get-Item -LiteralPath $iconPath -Force -ErrorAction SilentlyContinue
     if($ic -and $ic.LinkType -eq 'Junction' -and (Read-LinkTarget $ic) -eq $r.Source){
      try{[WorkspaceIdentity]::Point($iconPath,$r.Source,$newPath)}catch{Write-Problem "$iconPath $_";$blocked[$r.Name]=$true}
     }
     if(!$blocked[$r.Name]){$r.Source=$newPath}
    }
   }
   $all[$r.Name]=$r.Source
   if($r.Preferred){$script:preferred[$r.Source]=$r.Name}
  }
 }
 if($Action -eq 'Watch'){
  foreach($saved in $all.Keys){if(!$known.ContainsKey($saved) -and $script:preferred[$all[$saved]] -eq $saved){$known[$saved]=$all[$saved]}}
  while($null -ne ($move=$queue.Next())){
   $from=$move.OldName
   $to=$move.Name
   if($from -match '^pending-[a-f0-9]{32}$' -or $to -match '^held-[a-f0-9]{32}$'){continue}
   if(!$known.ContainsKey($from) -or !$all.ContainsKey($from)){continue}
   $src=$known[$from]
   $known.Remove($from)
   if($all[$from] -ne $src -or ($all.ContainsKey($to) -and $all[$to] -ne $src)){continue}
   if($to -eq [IO.Path]::GetFileName($to) -and $to -notin @('.','..')){
    $all.Remove($to)
    $all[$to]=$src
    $known[$to]=$src
    if($script:preferred[$src] -eq $from){$script:preferred[$src]=$to}
   }
  }
 }
 $live=@{}
 foreach($row in Get-WorkspaceLinks){
  $leaf=$row.Icon.Name
  $src=$row.Source
  $live[$leaf]=$src
  if($Action -eq 'Watch'){$known[$leaf]=$src}
  if($all.ContainsKey($leaf) -and $all[$leaf] -ne $src){continue}
  if(!$all.ContainsKey($leaf) -and !(Test-SafeSource $src)){continue}
  $all.Remove($leaf)
  $all[$leaf]=$src
  if(!$row.Hidden -or !$script:preferred.ContainsKey($src)){$script:preferred[$src]=$leaf}
 }
 $records=@(foreach($leaf in ($all.Keys | Sort-Object)){
  $src=$all[$leaf]
  $sid=$sourceIds[$leaf]
  if(!$sid){$sid=$byPath[$src]}
  [ordered]@{Name=$leaf;Source=$src;SourceId=$sid;Preferred=($script:preferred[$src] -eq $leaf)}
 })
 $json=ConvertTo-Json -InputObject ([ordered]@{Version=1;Links=$records}) -Depth 5
 if($json -cne $raw){
  Save-State $historyFile $json
 }
 foreach($leaf in $all.Keys){
  if(!$blocked[$leaf] -and !$live.ContainsKey($leaf)){
   try{Restore-Name $leaf $all[$leaf]}catch{Write-Problem "$leaf $_"}
  }
 }
}
function Watch-Desktop {
 $singleton=[Threading.Mutex]::new($false,'Local\WorkspaceHistory_'+[Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
 try{$started=$singleton.WaitOne(0)}catch [Threading.AbandonedMutexException]{$started=$true}
 if(!$started){return}
 Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Collections.Concurrent;
using System.Threading;
public sealed class DesktopChangeQueue : IDisposable {
 readonly FileSystemWatcher watch, tree;
 readonly AutoResetEvent changed=new AutoResetEvent(false);
 readonly ConcurrentQueue<RenamedEventArgs> moves=new ConcurrentQueue<RenamedEventArgs>();
 public DesktopChangeQueue(string dir,string root){
  tree=new FileSystemWatcher(root);
  tree.IncludeSubdirectories=true;
  tree.NotifyFilter=NotifyFilters.DirectoryName;
  tree.InternalBufferSize=65536;
  tree.Renamed+=(s,e)=>changed.Set();
  tree.Deleted+=(s,e)=>changed.Set();
  tree.Created+=(s,e)=>{if(e.Name.Split('\\').Length<=2)changed.Set();};
  tree.Error+=(s,e)=>changed.Set();
  tree.EnableRaisingEvents=true;
  watch=new FileSystemWatcher(dir);
  watch.NotifyFilter=NotifyFilters.DirectoryName|NotifyFilters.FileName;
  watch.InternalBufferSize=16384;
  watch.Renamed+=(s,e)=>{moves.Enqueue(e);changed.Set();};
  watch.Deleted+=(s,e)=>changed.Set();
  watch.Created+=(s,e)=>changed.Set();
  watch.Error+=(s,e)=>changed.Set();
  watch.EnableRaisingEvents=true;
 }
 public RenamedEventArgs Next(){RenamedEventArgs e;return moves.TryDequeue(out e)?e:null;}
 public bool Wait(EventWaitHandle stop){return WaitHandle.WaitAny(new WaitHandle[]{stop,changed},120000)==0;}
 public void Dispose(){tree.Dispose();watch.Dispose();changed.Dispose();}
}
'@
 $queue=[DesktopChangeQueue]::new($desk,$root)
 $known=@{}
 $signalName='Local\WorkspaceDesktopStop_'+[Security.Principal.WindowsIdentity]::GetCurrent().User.Value
 $stopSignal=$null
 if($Staged){
  # Signal queue readiness without reconciling any paths before the commit.
  $stopSignal=[Threading.EventWaitHandle]::new($false,[Threading.EventResetMode]::AutoReset,$signalName)
  while([IO.File]::Exists($pendingFile)){if($stopSignal.WaitOne(120)){return}}
 }
 while($true){
  $held=$false
  try{
   try{$held=$guard.WaitOne(15000)}catch [Threading.AbandonedMutexException]{$held=$true}
   if($held){Sync-History;Update-WorkspaceMenu}
  }catch{Write-Problem "$_ $($_.ScriptStackTrace)";if(!$stopSignal){throw}}finally{if($held){$guard.ReleaseMutex()}}
  if(!$stopSignal){$stopSignal=[Threading.EventWaitHandle]::new($false,[Threading.EventResetMode]::AutoReset,$signalName)}
  if($queue.Wait($stopSignal)){return}
  Start-Sleep -Milliseconds 125
 }
}

$moveFile=Join-Path $PSScriptRoot 'Move.pending'
$pendingFile=if([IO.File]::Exists($moveFile)){$moveFile}else{Join-Path $PSScriptRoot 'Update.pending'}
if($Action -eq 'Validate'){
 try{
  . (Join-Path $PSScriptRoot 'Places.ps1')
  foreach($store in $historyFile,$indexFile){$null=Read-State $store}
  if(![WorkspaceIdentity]::Id($root)){throw $ui.InvalidRoot}
  if(![IO.Directory]::Exists($desk)){throw $ui.SystemFolders}
  exit 0
 }catch{[Console]::Error.WriteLine($_.Exception.Message);exit 1}
}
if($Action -eq 'Watch'){
 if(!$Staged -and [IO.File]::Exists($pendingFile)){exit 1}
 Watch-Desktop;exit 0
}
$locked=$false
try {
 if([IO.File]::Exists($pendingFile)){throw $ui.Pending}
 if($Action -eq 'History'){
  . (Join-Path $PSScriptRoot 'Places.ps1')
  Show-Places $Folder
  exit 0
 }
 try{$locked=$guard.WaitOne(15000)}catch [Threading.AbandonedMutexException]{$locked=$true}
 if(!$locked){Fail $ui.Processing}
 if([IO.File]::Exists($moveFile) -or (Get-WDStorage $PSScriptRoot) -ne $root){Fail $ui.Pending}
 $clicked=$null
 $desk=[Environment]::GetFolderPath('DesktopDirectory')
 Sync-History
 if($Action -eq 'Sync'){Update-WorkspaceMenu;exit 0}
 $path=[IO.Path]::GetFullPath($Folder).TrimEnd('\')
 if($Action -eq 'Hide' -and [IO.Path]::GetDirectoryName($path) -eq $desk){
  $icon=Get-Item -LiteralPath $path -Force
  $path=Read-LinkTarget $icon
  $clicked=$icon.FullName
 }
 if(!$path.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){Fail $ui.WorkspaceOnly}
 $item=Get-Item -LiteralPath $path -Force
 if(!$item.PSIsContainer -or $item.FullName -ne $path){Fail $ui.NeedFolder}

 $expected=$path
 $cursor=$item
 while($null -ne $cursor){
  if($cursor.Attributes -band [IO.FileAttributes]::ReparsePoint){Fail $ui.Reparse}
  if($cursor.FullName -eq $root){break}
  $cursor=$cursor.Parent
 }
 if(!$cursor){Fail $ui.Outside}
 if($conflicts[$expected]){Fail $ui.Conflict}
 $links=@(Get-WorkspaceLinks | Where-Object {$_.Source -eq $expected} | Sort-Object Hidden,@{Expression={$_.Icon.Name -ne $script:preferred[$expected]}})
 if($clicked){
  $links=@($links | Where-Object {$_.Icon.FullName -eq $clicked})
  if(!$links.Count){Fail $ui.Reopen}
 }
 $link=$null
 if($links.Count){
  $link=$links[0].Icon
  $dest=$link.FullName
 }else{
  $leaf=[IO.Path]::GetFileName($expected)
  $dest=Join-Path $desk $leaf
 }
 if(!$link){
  if($Action -eq 'Hide'){Update-WorkspaceMenu;exit 0}
  foreach($dir in @($desk,[Environment]::GetFolderPath('CommonDesktopDirectory'))){
   foreach($suffix in @('','.lnk','.url')){
    if(Test-Path -LiteralPath (Join-Path $dir ($leaf+$suffix))){Fail $ui.NameTaken}
   }
  }
  New-HiddenAlias $dest $expected
 }
 $link=Get-Item -LiteralPath $dest -Force
 if((Read-LinkTarget $link) -ne $expected){Fail $ui.TargetChanged}
 $flag=if($Action -eq 'Show'){'-H'}else{'+H'}
 & "$env:WINDIR\System32\attrib.exe" $flag $dest /L | Out-Null
 $result=Get-Item -LiteralPath $dest -Force
 if($LASTEXITCODE -ne 0 -or ([bool]($result.Attributes -band [IO.FileAttributes]::Hidden) -ne ($Action -eq 'Hide'))){Fail $ui.VisibilityFailed}
 Sync-History
 Update-WorkspaceMenu
 try{
  $shell=New-Object -ComObject Shell.Application
  $hwnd=0
  $shell.Windows().FindWindowSW(0,$null,8,[ref]$hwnd,1).Refresh()
 }catch{}
 exit 0
}catch{
 if($TestMode){[Console]::Error.WriteLine($_.Exception.Message);exit 1}
 Add-Type -AssemblyName System.Windows.Forms
 [void][System.Windows.Forms.MessageBox]::Show($_.Exception.Message,$ui.Title,0,48)
 exit 1
}finally{
 if($locked){$guard.ReleaseMutex()}
 $guard.Dispose()
}
