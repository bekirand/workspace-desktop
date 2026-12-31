# Run from Test-SetupUI.ps1 against the isolated installed payload.
$dir=Join-Path $env:WDTest 'WorkspaceDesktop'
$scope=Join-Path $env:WDTest 'workspace'
$cu=[Microsoft.Win32.Registry]::CurrentUser
$id=$cu.OpenSubKey('Software\WorkspaceTest78091\Hook.WorkspaceDesktop.GitGuard').GetValue('')
$dll=$cu.OpenSubKey("Software\WorkspaceTest78091\Class.$id\InprocServer32").GetValue('')
if($dll -ne "$dir\GitGuard8.dll"){throw 'Wrong COM path'}
if([Text.Encoding]::Unicode.GetString([IO.File]::ReadAllBytes("$dir\GitGuard.txt")) -cne "R$scope"){throw 'Wrong language or scope'}
# Exercise the exact server/CLSID pair without registering a test shell extension.
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class GuardSmoke {
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode)] static extern IntPtr LoadLibraryW(string path);
 [DllImport("kernel32.dll",CharSet=CharSet.Ansi,ExactSpelling=true)] static extern IntPtr GetProcAddress(IntPtr m,string name);
 [DllImport("kernel32.dll")] static extern bool FreeLibrary(IntPtr m);
 [UnmanagedFunctionPointer(CallingConvention.StdCall)]
 delegate int GetFactory(ref Guid clsid,ref Guid iid,out IntPtr p);
 [UnmanagedFunctionPointer(CallingConvention.StdCall)]
 delegate int Create(IntPtr factory,IntPtr outer,ref Guid iid,out IntPtr p);
 public static void Check(string path,Guid id){
  IntPtr m=LoadLibraryW(path),f=IntPtr.Zero,p=IntPtr.Zero;
  if(m==IntPtr.Zero)throw new Exception("LoadLibrary");
  try{
   var get=(GetFactory)Marshal.GetDelegateForFunctionPointer(GetProcAddress(m,"DllGetClassObject"),typeof(GetFactory));
   var factory=new Guid("00000001-0000-0000-C000-000000000046");
   Marshal.ThrowExceptionForHR(get(ref id,ref factory,out f));
   var create=(Create)Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(f),3*IntPtr.Size),typeof(Create));
   var hook=new Guid("000214fc-0000-0000-c000-000000000046");
   Marshal.ThrowExceptionForHR(create(f,IntPtr.Zero,ref hook,out p));
  }finally{
   if(p!=IntPtr.Zero)Marshal.Release(p);
   if(f!=IntPtr.Zero)Marshal.Release(f);
   FreeLibrary(m);
  }
 }
}
"@
[GuardSmoke]::Check($dll,[guid]$id)
'PASS packaged COM class and ICopyHookW'
$repo=Join-Path $scope 'GitGuardSmoke'
[void][IO.Directory]::CreateDirectory($repo)
$init=[Diagnostics.ProcessStartInfo]::new("$env:ProgramFiles\Git\cmd\git.exe",('init -q "'+$repo+'"'))
$init.UseShellExecute=$false
$init.EnvironmentVariables['GIT_CONFIG_COUNT']='0'
$init.EnvironmentVariables['GIT_CONFIG_GLOBAL']='NUL'
$init.EnvironmentVariables['GIT_CONFIG_NOSYSTEM']='1'
$proc=[Diagnostics.Process]::Start($init)
$proc.WaitForExit()
if($proc.ExitCode){throw 'git init'}
[IO.File]::WriteAllText("$repo\untouched.txt",'keep')
$out=& "$dir\GitInspect.exe" $scope $repo en
if($LASTEXITCODE -ne 1 -or "$out" -notmatch 'Untracked files: 1 \(untouched.txt\)'){throw "GitInspect $out"}
'PASS packaged GitInspect and workspace scope'
