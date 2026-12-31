# Loaded by setup from its own resources. Only the installed x64 hook runs in Explorer.
$guardId='{C6FF5128-4460-488B-8F02-D1946A7532C0}'
$guardClass="Software\Classes\CLSID\$guardId"
$guardServer="$guardClass\InprocServer32"
$guardHook='Software\Classes\Directory\shellex\CopyHookHandlers\WorkspaceDesktop.GitGuard'
$guardFile=Join-Path $app 'GitGuard.txt'
$guardDll=Join-Path $app 'GitGuard8.dll'
$guardKeys=[ordered]@{}
$guardKeys[$guardClass]='Workspace Desktop GitGuard'
$guardKeys[$guardServer]=$guardDll
$guardKeys[$guardHook]=$guardId

function Get-GuardPreference {
 if(![IO.File]::Exists($guardFile)){return 'off'}
 $value=[IO.File]::ReadAllText($guardFile,[Text.Encoding]::Unicode)
 if($value.Length -lt 2 -or $value.Substring(1) -ne $ws -or $value[0] -notin 'A','R','E'){throw ($ui.UnsafeFile -f $guardFile)}
 return 'on'
}
function Test-GuardKeys([string]$expected='any'){
 foreach($path in $guardKeys.Keys){
  $key=$reg.OpenSubKey($path)
  if(!$key){
   if($expected -eq 'on'){throw $ui.GuardMismatch}
   continue
  }
  try{
   if($expected -eq 'off' -or $key.GetValue('') -ne $guardKeys[$path]){throw $ui.GuardMismatch}
   if($path -eq $guardServer -and $key.GetValue('ThreadingModel') -ne 'Apartment'){throw $ui.GuardMismatch}
   if($key.ValueCount -gt (1+[int]($path -eq $guardServer)) -or @($key.GetSubKeyNames()|Where-Object {$path -ne $guardClass -or $_ -ne 'InprocServer32'}).Count){throw $ui.GuardMismatch}
  }finally{$key.Close()}
 }
}
function Set-GuardKeys([bool]$enabled){
 Test-GuardKeys
 if($enabled){
  foreach($path in $guardKeys.Keys){
   $key=$reg.CreateSubKey($path)
   try{
    $key.SetValue('',$guardKeys[$path])
    if($path -eq $guardServer){$key.SetValue('ThreadingModel','Apartment')}
   }finally{$key.Close()}
  }
 }else{
  foreach($path in $guardHook,$guardServer,$guardClass){$reg.DeleteSubKey($path,$false)}
 }
 [WDChange]::SHChangeNotify(0x8000000,0,[IntPtr]::Zero,[IntPtr]::Zero)
 if($enabled){Test-GuardKeys 'on'}else{Test-GuardKeys 'off'}
}
function Set-GuardPreference([string]$mode,[bool]$off){
 $was=Get-GuardPreference
 if($mode -eq 'keep'){$mode=$was}
 if($mode -eq 'on'){
  if(![IO.File]::Exists("$env:ProgramFiles\Git\cmd\git.exe")){throw $ui.GuardGit}
  foreach($file in 'GitGuard8.dll','GitInspect.exe'){
   if((File-Hash (Join-Path $app $file)) -ne (File-Hash (Join-Path $PSScriptRoot $file))){throw $ui.GuardMismatch}
  }
 }
 Test-GuardKeys
 if($mode -eq 'on'){
  $tag=@{auto='A';ru='R';en='E'}[$Language]
  $tmp=Join-Path $PSScriptRoot 'Guard.new'
  [IO.File]::WriteAllBytes($tmp,[Text.Encoding]::Unicode.GetBytes($tag+$ws))
  try{Replace-File $tmp $guardFile}finally{[IO.File]::Delete($tmp)}
 }elseif($was -eq 'on'){[IO.File]::Delete($guardFile)}
 Set-GuardKeys ($mode -eq 'on' -and !$off)
}
function Test-GuardHealth([bool]$off){
 if(!$off -and (Get-GuardPreference) -eq 'on'){
  Test-GuardKeys 'on'
  if(![IO.File]::Exists("$env:ProgramFiles\Git\cmd\git.exe")){throw $ui.GuardGit}
 }else{Test-GuardKeys 'off'}
}