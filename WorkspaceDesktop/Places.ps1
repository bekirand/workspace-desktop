function Locked([scriptblock]$body){
 $entered=$false
 try{
  try{$entered=$guard.WaitOne(12000)}catch [Threading.AbandonedMutexException]{$entered=$true}
  if(!$entered){throw $ui.Wait}
  if([IO.File]::Exists($moveFile) -or (Get-WDStorage $PSScriptRoot) -ne $root){throw $ui.Pending}
  Sync-History
  & $body
 }finally{if($entered){$guard.ReleaseMutex()}}
}
function Original($path){
 $p=[IO.Path]::GetFullPath($path).TrimEnd('\')
 if([IO.Path]::GetDirectoryName($p) -eq $desk){$p=Read-LinkTarget (Get-Item -LiteralPath $p -Force)}
 if(!$p.StartsWith($root+'\',[StringComparison]::OrdinalIgnoreCase)){throw $ui.SelectFolder}
 $i=Get-Item -LiteralPath $p -Force
 if($i.LinkType -eq 'Junction'){$p=Read-LinkTarget $i}
 if(!(Test-SafeSource $p)){throw $ui.CheckOriginal}
 return $p
}
function Owned($p,$src,$lid){
 if(!$lid -or [WorkspaceIdentity]::Id($p) -ne $lid){return $false}
 $it=Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
 return ($it -and $it.LinkType -eq 'Junction' -and (Read-LinkTarget $it) -eq $src)
}
function Places($src,$fid){
 if(!$fid -or [WorkspaceIdentity]::Id($src) -ne $fid -or !(Test-SafeSource $src)){throw $ui.Moved}
 [pscustomobject]@{Kind='Root';Path=$src;Label=$ui.Original;State=$ui.Current;Valid=$true;Id=$fid;Hidden=$false}
 foreach($key in ($aliases.Keys | Sort-Object)){
  $a=$aliases[$key]
  if($a.Target -ne $fid -or !$present[$a.Parent]){continue}
  $parent=$present[$a.Parent]
  if($a.Name -in '.','..' -or $a.Name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0){continue}
  $p=Join-Path $parent $a.Name
  if($p -eq $src -or [IO.Path]::GetDirectoryName($p) -ne $parent){continue}
  $valid=($parent -eq $root -or (Test-SafeSource $parent)) -and (Owned $p $src $a.LinkId)
  $status=if($valid){$ui.Previous}else{$ui.Unavailable}
  [pscustomobject]@{Kind='Alias';Path=$p;Label='Workspace';State=$status;Valid=$valid;Id=$a.LinkId;Hidden=$true;Key=$key}
 }
 $doc=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($historyFile))
 foreach($rec in $doc.Links){
  if($rec.SourceId -ne $fid -or $rec.Source -ne $src -or $rec.Name -ne [IO.Path]::GetFileName($rec.Name) -or $rec.Name -in '.','..'){continue}
  $p=Join-Path $desk $rec.Name
  $lid=[WorkspaceIdentity]::Id($p)
  $valid=Owned $p $src $lid
  $hidden=$valid -and [bool]([IO.File]::GetAttributes($p) -band 2)
  $status=if(!$valid){$ui.Unavailable}elseif(!$hidden){$ui.Visible}elseif($rec.Preferred){$ui.Last}else{$ui.Hidden}
  [pscustomobject]@{Kind='Icon';Path=$p;Label=$ui.Desktop;State=$status;Valid=$valid;Id=$lid;Hidden=$hidden}
 }
}
function Set-Visibility($row,$src,$hide){
 if(!(Owned $row.Path $src $row.Id)){throw $ui.Changed}
 $flag=if($hide){'+H'}else{'-H'}
 & "$env:WINDIR\System32\attrib.exe" $flag $row.Path /L | Out-Null
 if($LASTEXITCODE -or [bool]([IO.File]::GetAttributes($row.Path) -band 2) -ne $hide){throw $ui.Visibility}
}
function Invoke-Place($src,$fid,$choice,$op){
 Locked {
  $list=@(Places $src $fid)
  $match=@($list|Where-Object {$_.Path -eq $choice.Path -and $_.Id -eq $choice.Id -and $_.Kind -eq $choice.Kind -and $_.Valid})
  if($match.Count -ne 1){throw $ui.RefreshPath}
  $pick=$match[0]
  $dest=$pick.Path
  if($op -eq 'Open'){
   if($TestMode){return $dest}
   (New-Object -ComObject Shell.Application).Open($dest)
   return
  }
  if($pick.Kind -eq 'Root' -or $op -notin 'Restore','Forget'){throw $ui.Protected}
  if($pick.Kind -eq 'Icon' -and $op -eq 'Restore'){
   $changed=@()
   try{
    if($pick.Hidden){Set-Visibility $pick $src $false;$changed+=$pick}
    foreach($other in $list){
     if($other.Kind -eq 'Icon' -and $other.Valid -and !$other.Hidden -and $other.Path -ne $dest){
      Set-Visibility $other $src $true
      $changed+=$other
     }
    }
   }catch{foreach($one in $changed){Set-Visibility $one $src $one.Hidden};throw}
  }else{
   if(!(Owned $dest $src $pick.Id)){throw $ui.Changed}
   $stageDir=[IO.Path]::GetDirectoryName($dest)
   $stage=Join-Path $stageDir ('held-'+[guid]::NewGuid().ToString('N'))
   $committed=$false
   [IO.Directory]::Move($dest,$stage)
   try{
    if(!(Owned $stage $src $pick.Id)){throw $ui.VerifyLink}
    if($pick.Kind -eq 'Alias'){
     if($op -eq 'Restore'){
      if([WorkspaceIdentity]::Id($src) -ne $fid -or $dest.StartsWith($src+'\',[StringComparison]::OrdinalIgnoreCase)){throw $ui.MoveFailed}
      [IO.Directory]::Move($src,$dest)
     }
     $aliases.Remove($pick.Key)
     Save-Index
    }else{
     $doc=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($historyFile))
     $doc.Links=@($doc.Links|Where-Object {$_.Name -ne [IO.Path]::GetFileName($dest)})
     Save-State $historyFile ($doc|ConvertTo-Json -Depth 5)
    }
    $committed=$true
   }finally{
    if(!$committed){
     if($op -eq 'Restore' -and [WorkspaceIdentity]::Id($dest) -eq $fid -and !(Test-Path -LiteralPath $src)){[IO.Directory]::Move($dest,$src)}
     if(!(Test-Path -LiteralPath $dest)){[IO.Directory]::Move($stage,$dest)}
    }elseif([IO.Path]::GetDirectoryName($stage) -ceq $stageDir -and (Owned $stage $src $pick.Id)){
     [IO.Directory]::Delete($stage,$false)
    }
   }
  }
  Sync-History
  Update-WorkspaceMenu
  if($op -eq 'Restore' -and $pick.Kind -eq 'Alias'){
   if([WorkspaceIdentity]::Id($dest) -ne $fid -or !(Owned $src $dest ([WorkspaceIdentity]::Id($src)))){throw $ui.RestoreFailed}
  }
  if($op -eq 'Forget' -and (Test-Path -LiteralPath $dest)){throw $ui.RefreshName}
 }
}
function Show-Places($initial){
 Add-Type -AssemblyName System.Windows.Forms,System.Drawing
 [Windows.Forms.Application]::EnableVisualStyles()
 $model=@{src=(Locked {Original $initial})}
 $model.fid=[WorkspaceIdentity]::Id($model.src)
 $form=New-Object Windows.Forms.Form
 $form.Text=$ui.History
 $form.Font=New-Object Drawing.Font('Segoe UI',10)
 $form.StartPosition='CenterScreen'
 $form.ClientSize=New-Object Drawing.Size(900,435)
 $form.MinimumSize=$form.Size
 $form.BackColor=[Drawing.Color]::White
 function Widget($type,$x,$y,$w,$h,$caption,$anchor){
  $c=New-Object ('Windows.Forms.'+$type)
  $c.SetBounds($x,$y,$w,$h)
  $c.Text=$caption
  $c.Anchor=$anchor
  $form.Controls.Add($c)
  return $c
 }
 $title=Widget Label 18 15 545 28 '' 'Left,Top,Right'
 $title.Font=New-Object Drawing.Font('Segoe UI',13,[Drawing.FontStyle]::Bold)
 $title.AutoEllipsis=$true
 $langLabel=Widget Label 576 18 95 26 $ui.Lang 'Top,Right'
 $langLabel.TextAlign='MiddleRight'
 $language=Widget ComboBox 680 15 198 30 '' 'Top,Right'
 $language.DropDownStyle='DropDownList'
 $language.AccessibleName=$ui.Lang
 $modes=@('auto','ru','en')
 [void]$language.Items.AddRange(@($ui.Auto,'Русский','English'))
 $language.SelectedIndex=[array]::IndexOf($modes,(Get-WDMode))
 $pathBox=Widget TextBox 20 50 858 26 '' 'Left,Top,Right'
 $pathBox.ReadOnly=$true
 $pathBox.BorderStyle='None'
 $pathBox.BackColor=$form.BackColor
 $view=Widget ListView 20 83 860 234 '' 'Top,Bottom,Left,Right'
 $view.View='Details'
 $view.MultiSelect=$false
 $view.HideSelection=$false
 $view.FullRowSelect=$true
 $view.ShowItemToolTips=$true
 $view.HeaderStyle='Nonclickable'
 [void]$view.Columns.Add($ui.Location,146)
 [void]$view.Columns.Add($ui.Path,480)
 [void]$view.Columns.Add($ui.Status,205)
 $view.add_Resize({$view.Columns[1].Width=[Math]::Max(250,$view.ClientSize.Width-375)})
 $hint=Widget Label 18 330 860 44 '' 'Bottom,Left,Right'
 $hint.ForeColor=[Drawing.Color]::FromArgb(55,75,95)
 $restore=Widget Button 20 382 207 36 $ui.Restore 'Left,Bottom'
 $forget=Widget Button 237 382 145 36 $ui.Forget 'Left,Bottom'
 $open=Widget Button 392 382 155 36 $ui.Open 'Left,Bottom'
 $refresh=Widget Button 650 382 110 36 $ui.Refresh 'Right,Bottom'
 $close=Widget Button 770 382 110 36 $ui.Close 'Right,Bottom'
 $form.CancelButton=$close
 $close.add_Click({$form.Close()})
 function Select-Place {
  $row=if($view.SelectedItems.Count){$view.SelectedItems[0].Tag}
  $open.Enabled=[bool]$row.Valid
  $forget.Enabled=$row.Valid -and $row.Kind -ne 'Root'
  $restore.Enabled=$forget.Enabled -and $row.Hidden
  $hint.Text=if(!$row){$ui.Select}elseif(!$row.Valid){$ui.DisabledPath}elseif($row.Kind -eq 'Root'){$ui.RootHint}elseif($row.Kind -eq 'Alias'){$ui.AliasHint}else{$ui.IconHint}
 }
 function Reload-Places {
  $data=@(Locked {Places $model.src $model.fid})
  $title.Text=[IO.Path]::GetFileName($model.src)
  $pathBox.Text=$model.src
  $view.Items.Clear()
  foreach($row in $data){
   $line=New-Object Windows.Forms.ListViewItem($row.Label)
   $line.Tag=$row
   $line.ToolTipText=$row.Path
   [void]$line.SubItems.Add($row.Path)
   [void]$line.SubItems.Add($row.State)
   if(!$row.Valid){$line.ForeColor=[Drawing.Color]::DimGray}
   [void]$view.Items.Add($line)
  }
  $view.Items[0].Selected=$true
  Select-Place
 }
 function Confirm-Choice($msg){
  # Use localized buttons even if the user's Windows language is different.
  $dialog=[Windows.Forms.Form]::new()
  try{
   $dialog.Text=$ui.History
   $dialog.Font=$form.Font
   $dialog.StartPosition='CenterParent'
   $dialog.FormBorderStyle='FixedDialog'
   $dialog.MinimizeBox=$dialog.MaximizeBox=$dialog.ShowInTaskbar=$false
   $dialog.ClientSize=[Drawing.Size]::new(560,256)
   $body=[Windows.Forms.TextBox]::new()
   $body.Multiline=$body.ReadOnly=$true
   $body.BorderStyle='None'
   $body.ScrollBars='Vertical'
   $body.Text=$msg.Replace("`n","`r`n")
   $body.SetBounds(20,18,520,171)
   $no=[Windows.Forms.Button]::new()
   $no.Text=$ui.No
   $no.DialogResult='Cancel'
   $no.SetBounds(420,201,120,36)
   $yes=[Windows.Forms.Button]::new()
   $yes.Text=$ui.Yes
   $yes.DialogResult='OK'
   $yes.SetBounds(288,201,120,36)
   $dialog.Controls.AddRange(@($body,$no,$yes))
   $dialog.ActiveControl=$dialog.CancelButton=$dialog.AcceptButton=$no
   if($TestMode){
    if($dialog.AcceptButton -ne $no -or $yes.Text -ne $ui.Yes -or $no.Text -ne $ui.No){throw 'Confirmation controls'}
    return $false
   }
   return ($dialog.ShowDialog($form) -eq 'OK')
  }finally{$dialog.Dispose()}
 }
 function Run-Choice($op){
  try{
   if($op -ne 'Refresh'){
    if(!$view.SelectedItems.Count){return}
    $row=$view.SelectedItems[0].Tag
    $msg=if($op -eq 'Forget'){($ui.ForgetConfirm -f $($row.Path))}elseif($op -eq 'Restore' -and $row.Kind -eq 'Alias'){($ui.RestoreConfirm -f $($model.src),$($row.Path))}
    if($msg -and !(Confirm-Choice $msg)){return}
    $form.UseWaitCursor=$true
    Invoke-Place $model.src $model.fid $row $op
    if($op -eq 'Open'){return}
    if($op -eq 'Restore' -and $row.Kind -eq 'Alias'){$model.src=$row.Path}
   }
   Reload-Places
  }catch{[void][Windows.Forms.MessageBox]::Show($form,$_.Exception.Message,$form.Text,'OK','Warning')}finally{$form.UseWaitCursor=$false}
 }
 function Switch-Language {
  $mode=$modes[$language.SelectedIndex]
  try{
   Set-WDLanguage $PSScriptRoot $mode
   $script:ui=Get-WDStrings $mode
   $form.Text=$ui.History
   $langLabel.Text=$language.AccessibleName=$ui.Lang
   $language.Items[0]=$ui.Auto
   $view.Columns[0].Text=$ui.Location
   $view.Columns[1].Text=$ui.Path
   $view.Columns[2].Text=$ui.Status
   $restore.Text=$ui.Restore
   $forget.Text=$ui.Forget
   $open.Text=$ui.Open
   $refresh.Text=$ui.Refresh
   $close.Text=$ui.Close
   Reload-Places
  }catch{
   $language.SelectedIndex=[array]::IndexOf($modes,(Get-WDMode))
   if($TestMode){throw}
   [void][Windows.Forms.MessageBox]::Show($form,$_.Exception.Message,$form.Text,'OK','Warning')
  }
 }
 $language.add_SelectionChangeCommitted({Switch-Language})
 $view.add_SelectedIndexChanged({Select-Place})
 $restore.add_Click({Run-Choice Restore})
 $forget.add_Click({Run-Choice Forget})
 $open.add_Click({Run-Choice Open})
 $view.add_DoubleClick({Run-Choice Open})
 $refresh.add_Click({Run-Choice Refresh})
 try{
  [void]$view.Handle
  Reload-Places
  if($TestMode){
   if($script:wdLab){
    $initialMode=Get-WDMode
    foreach($testModeName in 'en','ru','auto',$initialMode){
     $language.SelectedIndex=[array]::IndexOf($modes,$testModeName)
     Switch-Language
     $expectedText=Get-WDStrings $testModeName
     if(Confirm-Choice ($ui.RestoreConfirm -f 'first','second')){throw 'Unsafe default'}
     if($restore.Text -ne $expectedText.Restore -or $view.Items[0].Text -ne $expectedText.Original -or $language.Text -eq ''){throw 'History language'}
    }
   }
   if($restore.Enabled -or $forget.Enabled -or !$open.Enabled){throw 'Initial button state'}
   foreach($line in $view.Items){
    $view.SelectedItems.Clear()
    $line.Selected=$true
    Select-Place
    "$($line.Text) $($line.Tag.State) restore=$($restore.Enabled) forget=$($forget.Enabled) open=$($open.Enabled)"
   }
   return
  }
  [void]$form.ShowDialog()
 }finally{$form.Dispose()}
}
