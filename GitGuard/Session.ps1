param([ValidateSet('Test','Demo','Workspace','Stop','Cleanup')][string]$Mode='Demo',[ValidateSet('auto','ru','en')][string]$Language='auto')
$ErrorActionPreference='Stop'
$run=$PSScriptRoot
$Name=Split-Path $run -Leaf
if($Name -notmatch '^run-[0-9a-f]{10}$' -or ![Environment]::Is64BitProcess){throw 'Use the built x64 kit'}
if(([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Use a normal, non-admin session'}
$clsid='{397874A9-4E06-434C-BA33-F089CEF2997D}'
$base="Software\Classes\CLSID\$clsid"
$handler="Software\Classes\Directory\shellex\CopyHookHandlers\WDGitGuard"
$sub="$base\InprocServer32"
$dll=Join-Path $run 'Probe.dll'
$stopFile="$run\Stop.lab"
$active="$run\Active.lab"
$cu=[Microsoft.Win32.Registry]::CurrentUser
if($Mode -eq 'Stop'){
 if([IO.File]::Exists($active) -and ![IO.File]::Exists($stopFile)){[IO.File]::Open($stopFile,[IO.FileMode]::CreateNew).Dispose()}
 return
}
Add-Type -TypeDefinition @"
using System.Runtime.InteropServices;
public static class LabShell {
 [DllImport("kernel32.dll")] public static extern ushort GetUserDefaultUILanguage();
 [DllImport("shell32.dll")] public static extern void SHChangeNotify(int id, int flags, System.IntPtr item1, System.IntPtr item2);
 public static void Refresh(){SHChangeNotify(0x08000000,0,System.IntPtr.Zero,System.IntPtr.Zero);}
}
"@
function Read-Default($path) {
 $k=$cu.OpenSubKey($path)
 if($k){try{$k.GetValue('')}finally{$k.Dispose()}}
}
function Clear-Lab {
 if([IO.File]::Exists($active)){[IO.File]::Delete($active)}
 if((Read-Default $sub) -eq $dll){
  if((Read-Default $handler) -eq $clsid){$cu.DeleteSubKey($handler,$false)}
  $cu.DeleteSubKey($sub,$false)
 }
 if((Read-Default $base) -eq "Workspace Desktop GitGuard $Name"){$cu.DeleteSubKey($base,$false)}
 [LabShell]::Refresh()
 foreach($path in $handler,$sub,$base){
  $remaining=$cu.OpenSubKey($path)
  if($remaining){$remaining.Dispose();throw "Registration still present: $path"}
 }
 "Cleanup complete. Registry entries present: 0"
}
if($Mode -eq 'Cleanup'){Clear-Lab;return}
foreach($p in $run,$dll,"$run\Inspect.exe","$run\Exercise.exe"){
 if((Get-Item -LiteralPath $p -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected link'}
}
$root=Join-Path $HOME workspace
if($Mode -ne 'Workspace'){$root="$run\Cases"}
if($Mode -eq 'Demo' -and !(Test-Path -LiteralPath $root)){& "$run\Test.ps1" -DemoOnly}
if(!(Test-Path -LiteralPath $root -PathType Container)){throw 'Missing scope'}
if($Language -eq 'auto'){
 $languageFile=Join-Path $env:LOCALAPPDATA 'WorkspaceDesktop\Language.txt'
 if(Test-Path -LiteralPath $languageFile){$saved=[IO.File]::ReadAllText($languageFile).Trim();if($saved -in 'ru','en'){$Language=$saved}}
}
$tag=if($Language -eq 'ru' -or ($Language -eq 'auto' -and ([LabShell]::GetUserDefaultUILanguage() -band 1023) -eq 25)){'R'}else{'E'}
if((Test-Path $active) -or (Test-Path $stopFile)){throw 'Build a new run first'}
foreach($path in $base,$handler){
 if($cu.OpenSubKey($path) -or [Microsoft.Win32.Registry]::ClassesRoot.OpenSubKey($path.Substring("Software\Classes\".Length))){throw "Existing registration: $path"}
}
function New-LabKey($path,$value){
 $k=$cu.CreateSubKey($path,[Microsoft.Win32.RegistryKeyPermissionCheck]::ReadWriteSubTree,[Microsoft.Win32.RegistryOptions]::Volatile)
 try{
  $k.SetValue('',$value)
  if($path -eq $sub){$k.SetValue('ThreadingModel','Apartment')}
 }finally{$k.Dispose()}
}
if(Test-Path "$run\Scope.txt"){throw 'Build a fresh isolated session'}
[IO.File]::WriteAllBytes("$run\Scope.txt",[Text.Encoding]::Unicode.GetBytes($tag+$root))
try{
 [IO.File]::Open($active,[IO.FileMode]::CreateNew).Dispose()
 # Only the two private registration leaves may be volatile.
 # Creating missing shared parents as volatile prevents subsequent permanent installs.
 foreach($parent in 'Software\Classes\Directory\shellex\CopyHookHandlers','Software\Classes\CLSID'){
  $cu.CreateSubKey($parent).Dispose()
 }
 New-LabKey $base "Workspace Desktop GitGuard $Name"
 New-LabKey $sub $dll
 New-LabKey $handler $clsid
 [LabShell]::Refresh()
 if($Mode -eq 'Test'){
  & "$run\Exercise.exe"
  if($LASTEXITCODE){throw "Shell test failed: $LASTEXITCODE"}
  return
 }
 "Active for up to 12 minutes: $root"
 Start-Process -FilePath "$env:windir\explorer.exe" -ArgumentList ('/separate,"'+$root+'"')
 $timer=[Diagnostics.Stopwatch]::StartNew()
 while(!(Test-Path -LiteralPath $stopFile) -and $timer.Elapsed.TotalMinutes -lt 12){Start-Sleep -Milliseconds 500}
}finally{Clear-Lab;[IO.File]::WriteAllText("$run\Closed.txt","Registration removed")}
