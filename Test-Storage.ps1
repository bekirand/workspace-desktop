param([string]$StorageParent=[IO.Path]::GetTempPath(),[switch]$Built)
$ErrorActionPreference='Stop'
$env:WDTestFail=$env:WDUpdateFault=$null
$base=Join-Path ([IO.Path]::GetTempPath()) ('WDStore-'+[guid]::NewGuid().ToString('N'))
$env:WDTest=$base
$registry='Software\WorkspaceTest78091'
$cu=[Microsoft.Win32.Registry]::CurrentUser
$k=$cu.OpenSubKey($registry)
if($k){
 try{if($k.SubKeyCount -or $k.ValueCount){throw 'Test registry busy'}}finally{$k.Dispose()}
}
$dir=Join-Path $StorageParent ('Проекты WD '+[guid]::NewGuid().ToString('N').Substring(0,8))
$app="$base\WorkspaceDesktop"
$desk="$base\DesktopDirectory"
$exe="$PSScriptRoot\SetupSource\Lab.exe"
foreach($p in $desk,"$base\CommonDesktopDirectory","$base\Startup","$dir\Atlas"){[void][IO.Directory]::CreateDirectory($p)}
if(!$Built){& "$PSScriptRoot\SetupSource\Build.ps1" -Lab}
[IO.File]::WriteAllText("$dir\Atlas\example.txt",'keep')
function Check-Storage($ok,$msg){if(!$ok){throw "$msg $script:out"}; "PASS $msg"}
function Run-Storage{
 $script:out=(& $exe @args) -join ' '
 if($LASTEXITCODE){throw "Setup $args $script:out"}
}
function Invoke-Storage($action){
 & "$PSHOME\powershell.exe" -STA -NoProfile -ExecutionPolicy RemoteSigned -File "$app\WorkspaceDesktop.ps1" -Action $action -Folder "$dir\Atlas" -TestMode
 if($LASTEXITCODE){throw "Handler $action"}
}
try{
 "Desktop $desk Storage $dir"
 foreach($bad in $base,$desk,"$desk\Nested",$app,[IO.Path]::GetPathRoot($dir),"$dir\..\other"){
  $out=& $exe normal en off $bad
  Check-Storage ($LASTEXITCODE -ne 0 -and !(Test-Path $app)) "reject $bad"
 }
 Run-Storage diagnose en on $dir
 Check-Storage (!(Test-Path $app) -and !(Get-ChildItem $desk -Force) -and !(Get-ChildItem $dir -Filter 'WD-Probe-*')) 'storage probe cleanup'
 $op='normal'
 foreach($point in 'freshFiles','freshShell','freshWatch','freshGuard'){
  $env:WDUpdateFault=$point
  $out=& $exe $op en on $dir
  Check-Storage ($LASTEXITCODE -ne 0 -and (Test-Path "$app\Install.pending")) "interrupted $point"
  $env:WDUpdateFault=$null
  Run-Storage inspect
  Check-Storage ($out -eq 'continue|') "resume detected $point"
  if($op -eq 'normal'){
   $out=& $exe continue en on "$base\other"
   Check-Storage ($LASTEXITCODE -ne 0 -and !(Test-Path "$base\other")) 'cannot redirect recovery'
   $file="$app\Places.ps1"
   $original=[IO.File]::ReadAllBytes($file)
   try{
    [IO.File]::AppendAllText($file,'# changed')
    Run-Storage inspect
    Check-Storage ($out -eq 'unknown|') 'modified payload protected'
   }finally{[IO.File]::WriteAllBytes($file,$original)}
  }
  $op='continue'
 }
 Run-Storage continue
 Run-Storage diagnose en
 $meta=[IO.File]::ReadAllText("$app\Installed-WD1.json")|ConvertFrom-Json
 Check-Storage ($meta.Workspace -eq $dir -and !(Test-Path "$app\Install.pending") -and !(Test-Path "$base\workspace")) 'custom storage persisted'
 Check-Storage ([Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes("$app\GitGuard.txt")) -eq "E$dir") 'GitGuard scope'
 foreach($action in 'Show','Hide'){
  Invoke-Storage $action
  $j=Get-Item "$desk\Atlas" -Force
  Check-Storage ($j.LinkType -eq 'Junction' -and [bool]($j.Attributes -band 2) -eq ($action -eq 'Hide') -and [IO.File]::ReadAllText("$desk\Atlas\example.txt") -eq 'keep') "Junction $action"
 }
 [IO.Directory]::Move("$dir\Atlas","$dir\Renamed")
 $end=[DateTime]::UtcNow.AddSeconds(35)
 while([DateTime]::UtcNow -lt $end -and (!(Test-Path "$dir\Atlas\example.txt") -or @( (Get-Item "$desk\Atlas" -Force).Target )[0] -ne "$dir\Renamed")){Start-Sleep -Milliseconds 400}
 Check-Storage ([IO.File]::ReadAllText("$dir\Atlas\example.txt") -eq 'keep' -and [IO.File]::ReadAllText("$desk\Atlas\example.txt") -eq 'keep' -and @((Get-Item "$desk\Atlas" -Force).Target)[0] -eq "$dir\Renamed") 'rename and both historical paths'
 Run-Storage remove
 Run-Storage normal en on
 Run-Storage diagnose en
 Check-Storage ([IO.File]::ReadAllText("$desk\Atlas\example.txt") -eq 'keep') 're-enable without relocation'
 Run-Storage remove
 'PASS storage suite'
}finally{
 $env:WDUpdateFault=$null
 if((Test-Path "$app\Installed-WD1.json") -and !(Test-Path "$app\Install.pending")){& $exe remove}
}
