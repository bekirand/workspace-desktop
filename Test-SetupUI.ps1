# Run in Windows PowerShell 5.1 with -STA, after Test.ps1 and Test-Upgrade.ps1 have finished.
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Windows.Forms
[Windows.Forms.Application]::EnableVisualStyles()
$env:WDTest=Join-Path ([IO.Path]::GetTempPath()) ('WD-UI-'+[guid]::NewGuid().ToString('N'))
$env:WDTestFail=$env:WDUpdateFault=$null
$branch='Software\WorkspaceTest78091'
$key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($branch)
if($key){
 try{if($key.SubKeyCount -or $key.ValueCount){throw 'Test registry branch already in use'}}finally{$key.Close()}
}
foreach($leaf in 'DesktopDirectory','Startup','CommonDesktopDirectory'){
 [void][IO.Directory]::CreateDirectory((Join-Path $env:WDTest $leaf))
}
& "$PSScriptRoot\SetupSource\Build.ps1" -Lab
$exe=Join-Path $PSScriptRoot 'SetupSource\Lab.exe'
$type=[Reflection.Assembly]::LoadFile($exe).GetType('Setup')
$flags=[Reflection.BindingFlags]'NonPublic,Instance'
function Get-SetupField($name){return $type.GetField($name,$flags).GetValue($form)}
function New-TestWindow($theme,$locale){
 $env:WDTheme=$theme
 $script:form=[Activator]::CreateInstance($type,$true)
 $form.StartPosition='Manual'
 $form.Location=[Drawing.Point]::new(-6000,-6000)
 $form.ShowInTaskbar=$false
 (Get-SetupField 'language').SelectedIndex=$locale
 $type.GetMethod('Localize',$flags).Invoke($form,$null)
 $form.Show()
 [Windows.Forms.Application]::DoEvents()
}
function Invoke-SetupButton($name){
 $button=Get-SetupField $name
 if(!$button.Visible -or !$button.Enabled){throw "Not available: $name"}
 $button.PerformClick()
 $until=[DateTime]::UtcNow.AddSeconds(90)
 while(Get-SetupField 'busy'){
  [Windows.Forms.Application]::DoEvents()
  if([DateTime]::UtcNow -gt $until){throw "Timeout: $name"}
  Start-Sleep -Milliseconds 40
 }
 [Windows.Forms.Application]::DoEvents()
}
function Assert-SetupUI([bool]$ok,$title){
 if(!$ok){throw "Failed $title $((Get-SetupField 'output').Text)"}
 "PASS $title"
}
try{
 New-TestWindow 'dark' 1
 Assert-SetupUI ((Get-SetupField 'dark') -and (Get-SetupField 'diagnose').Text -eq 'Диагностика') 'Russian dark window'
 $env:WDUpdateFault='probe'
 Invoke-SetupButton 'diagnose'
 Assert-SetupUI ((Get-SetupField 'output').Text -match 'NTFS Junction' -and (Get-SetupField 'again').Visible) 'diagnostic failure and retry'
 $env:WDUpdateFault=$null
 Invoke-SetupButton 'again'
 Assert-SetupUI ((Get-SetupField 'latest').Count -eq 5 -and (Get-SetupField 'title').Text -eq 'Проверка пройдена') 'five actual compatibility stages'
 Invoke-SetupButton 'back'
 Assert-SetupUI ((Get-SetupField 'go').Visible -and !(Test-Path "$env:WDTest\WorkspaceDesktop")) 'return without installing'
 (Get-SetupField 'pin').Checked=$false
 Invoke-SetupButton 'go'
 Assert-SetupUI ((Get-SetupField 'open').Visible -and (Get-SetupField 'finished') -and (Get-SetupField 'latest') -contains 'verify' -and (Test-Path "$env:WDTest\WorkspaceDesktop\Installed-WD1.json")) 'installation progress and workspace action'
 $form.Dispose()
 New-TestWindow 'light' 2
 Assert-SetupUI (!(Get-SetupField 'dark') -and (Get-SetupField 'save').Visible -and (Get-SetupField 'go').Text -eq 'Disable') 'English light settings'
 Invoke-SetupButton 'diagnose'
 Assert-SetupUI ((Get-SetupField 'latest').Count -eq 7 -and (Get-SetupField 'title').Text -eq 'Checks passed') 'seven actual installation checks'
 Invoke-SetupButton 'back'
 Invoke-SetupButton 'go'
 Assert-SetupUI ((Get-SetupField 'finished') -and !(Get-SetupField 'open').Visible -and (Test-Path "$env:WDTest\WorkspaceDesktop\Disabled-WD1.json")) 'disable without opening workspace'
}finally{
 if($form){$form.Dispose()}
 if(Test-Path "$env:WDTest\WorkspaceDesktop\Installed-WD1.json"){& $exe remove}
 $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey($branch)
 if($key){
  $empty=!$key.SubKeyCount -and !$key.ValueCount
  $key.Close()
  if($empty){[Microsoft.Win32.Registry]::CurrentUser.DeleteSubKey($branch,$false)}
 }
}
