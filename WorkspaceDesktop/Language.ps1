# Each entry contains Russian and English text, in that order.
function Get-WDMode([string]$Directory=$PSScriptRoot){
 try{
  $file=Join-Path $Directory 'Language.txt'
  if([IO.File]::Exists($file)){
   $mode=[IO.File]::ReadAllText($file).Trim()
   if($mode -cin 'ru','en'){return $mode}
  }
 }catch{}
 return 'auto'
}
# The host can override CurrentUICulture. Read the Windows display language directly.
function Get-WDWindowsLanguage {
 if(!('WDDisplay' -as [type])){
  Add-Type -TypeDefinition 'using System.Runtime.InteropServices;public class WDDisplay { [DllImport("kernel32.dll")]public static extern ushort GetUserDefaultUILanguage(); }'
 }
 if(([WDDisplay]::GetUserDefaultUILanguage() -band 0x3ff) -eq 0x19){return 'ru'}
 return 'en'
}
function Get-WDStrings([ValidateSet('auto','ru','en')]$Mode,[string]$WindowsLanguage=(Get-WDWindowsLanguage)){
 $index=if($Mode -eq 'ru' -or ($Mode -eq 'auto' -and $WindowsLanguage -eq 'ru')){0}else{1}
 $pairs=@{
  ResumeMove=@('Закройте проекты, подключите оба диска и снова запустите этот установщик для завершения переноса.', 'Close projects, connect both drives and reopen this installer to finish moving storage.')
  CopyMismatch=@('Не удалось проверить копию. Сохранены обе папки. Проверьте {0}', 'Could not verify the copy. Both folders were retained. Check {0}')
  MoveDone=@('Хранилище перенесено в {0}. Старый путь {1} работает через скрытую ссылку NTFS Junction.', 'Storage moved to {0}. A hidden NTFS junction keeps {1} accessible.')
  MoveBackup=@('Исходные данные сохранены в {0}. Не изменяйте резервную копию.', 'Original data retained at {0}. Leave the backup unchanged.')
  GuardMismatch=@('Проверьте регистрацию GitGuard в Проводнике.','Check GitGuard registration in Explorer.')
  GuardGit=@('Для GitGuard установите Git for Windows в Program Files или отключите GitGuard.','Install Git for Windows in Program Files or turn off GitGuard.')
  ProbeWrite=@('Запись временных файлов','Temporary file access')
  ProbeError=@('Проверка не пройдена ({0}). Проверьте права и компоненты Windows. {1}','Check failed ({0}). Check folder permissions and Windows components. {1}')
  ProbeOK=@('Проверка совместимости пройдена. Windows x64, PowerShell 5.1, Проводник, запись, NTFS File ID, Junction и атрибуты работают. Программа пока не установлена.','Compatibility checks passed. Windows x64, PowerShell 5.1, Explorer, write access, NTFS file IDs, junctions and attributes work. No installation found.')
  ProbeRepair=@('Повреждены файлы. Нажмите «Восстановить».','Damaged installation. Choose Repair.')
  ProbeOff=@('NTFS Junction, файлы и история проверены. Интеграция отключена.','NTFS junctions, files and history passed. Integration is disabled.')
  ProbeInstalled=@('Проверка пройдена. NTFS Junction, файлы, история, меню, автозапуск и фоновый процесс работают.','Checks passed for NTFS junctions, files, history, menu, startup and watcher.')
  UnsafeFile=@('Не удалось проверить файл {0}.','Could not verify file {0}.')
  Updated=@("Версия {0} готова. Настройки и история сохранены.`nРезервная копия — {1}", "Version {0} is ready. Settings and history preserved.`nBackup: {1}")
  RecoveredUpdate=@("Восстановлена предыдущая установка. Запустите установщик заново.`nКопия — {0}", "Previous installation restored. Run setup again.`nBackup: {0}")
  RolledBack=@("{0}`nИзменения отменены. Возвращены прежние файлы и настройки.`nКопия — {1}", "{0}`nRolled back to the previous files and settings.`nBackup: {1}")
  RollbackFailed=@("{0}`nНе удалось завершить откат. Повторите запуск установщика.`n{1}`nКопия — {2}", "{0}`nRollback incomplete. Run setup again.`n{1}`nBackup: {2}")
  Pending=@('Выполняется обновление. Если оно прервалось, повторно запустите установщик.', 'Update in progress. If interrupted, run setup again.')
  RealDirectory=@('Нужна обычная папка без перенаправления. Проверьте {0}', 'Choose a regular folder without redirection. Check {0}')
  ChangedCommand=@('Команда изменена. Проверьте {0}', 'Command changed. Check {0}')
  SetupError=@('Ошибка настройки {0} {1}', 'Could not configure {0}. {1}')
  Exists=@('Уже существует {0}', 'Already exists: {0}')
  ShortcutFailed=@('Не удалось создать ярлык {0}', 'Could not create shortcut: {0}')
  Show=@('Показать на рабочем столе', 'Show on desktop')
  Hide=@('Скрыть с рабочего стола', 'Hide from desktop')
  History=@('История расположений', 'Location history')
  NotInstalled=@('Подходящая установка не найдена.', 'No matching installation was found.')
  ChangedStartup=@('Ярлык автозапуска был изменён.', 'The startup shortcut has changed.')
  ChangedVerb=@('Команда {0} была изменена.', 'The {0} command has changed.')
  Busy=@('Обработчик занят. Повторите попытку позже.', 'The watcher is busy. Try again later.')
  Disabled=@('Интеграция отключена. Проекты и ссылки сохранены. Повторный запуск включит интеграцию.', 'Integration disabled. Projects and links are intact. Run setup again to enable integration.')
  AppLocation=@('Проверьте расположение прикладных файлов.', 'Check the application folder.')
  Version=@('Используйте установщик той же версии.', 'Use the matching version of the installer.')
  Existing=@("Обнаружена существующая установка. Перезапись отменена.`n{0}", "An installation already exists. Nothing was overwritten.`n{0}")
  RequiresPS=@('Нужен Windows PowerShell 5.1 с разрешённым выполнением локальных скриптов.', 'Windows PowerShell 5.1 must be allowed to run local scripts.')
  SystemFolders=@('Не удалось определить системные папки.', 'Could not locate the Windows folders.')
  Volume=@('Для хранилища, рабочего стола и LocalAppData нужны локальные несъёмные диски NTFS.', 'Storage, Desktop and LocalAppData require fixed local NTFS drives.')
  Storage=@('Выберите отдельную папку для проектов вне рабочего стола, системных папок и OneDrive. Корень диска и ссылки не подходят.', 'Choose a dedicated project folder outside Desktop, system folders and OneDrive. Drive roots and links are unsupported.')
  Interrupted=@('Установка прервана. Запустите установщик той же сборки и выберите «Продолжить».', 'Setup was interrupted. Reopen this build and select Continue.')
  Cloud=@('Рабочий стол синхронизируется с OneDrive. Установка остановлена для защиты синхронизируемых папок.', 'OneDrive syncs this desktop. Setup stopped to protect the synced folders.')
  Redirect=@('Проверьте перенаправление рабочего стола и расположение workspace.', 'Check desktop redirection and the location of workspace.')
  StartupTaken=@('Имя занято. {0}', 'This name is taken: {0}')
  VerbExists=@('Команда {0} уже существует.', 'The {0} command already exists.')
  DesktopTaken=@("Имя на рабочем столе уже занято. Установка отменена.`n{0}", "A desktop item already has this name. Setup cancelled.`n{0}")
  AlreadyLinked=@("Уже существует ссылка на workspace. Автоматическая установка отменена.`n{0}", "A link to workspace already exists. Automatic setup cancelled.`n{0}")
  Missing=@('Не найдена папка {0}', 'Folder not found: {0}')
  MenuChanged=@('Настройки меню изменились.', 'The menu settings have changed.')
  NotReady=@('Обработчик не подтвердил готовность.', 'The watcher did not signal that it was ready.')
  NotRunning=@('Не удалось запустить фоновый обработчик.', 'Could not start the background watcher.')
  Enabled=@('Интеграция включена. История сохранена.', 'Integration enabled. Your history is intact.')
  PinFailed=@('Не удалось подтвердить закрепление в быстром доступе.', 'Could not confirm pinning to Quick Access.')
  Complete=@("Готово. Откройте «00. Workspace» и создайте папку с любым именем. Нажмите на неё правой кнопкой и выберите «Показать на рабочем столе». В Windows 11 команды могут находиться в разделе «Показать дополнительные параметры».`n`nЗапустите установщик повторно, чтобы сменить язык или отключить интеграцию.`n", "Setup complete. Open '00. Workspace' and create a folder. Right-click it and select 'Show on desktop'. On Windows 11, check 'Show more options'.`n`nRun setup again to change the language or disable integration.`n")
  Backup=@('Резервная папка {0}', 'Backup folder: {0}')
  Stopped=@("Операция остановлена.`n{0}`n", "Operation stopped.`n{0}`n")
  NameCollision=@('На рабочем столе есть одноимённая папка или файл. Они оставлены без изменений.', 'A folder or file with this name already exists on the desktop. Nothing was changed.')
  MissingTarget=@('Не удалось определить путь ссылки.', 'Could not determine the link target.')
  Recovered=@('Восстановлен {0}', 'Recovered {0}')
  BadHistory=@('Не удалось прочитать {0} и его резервную копию. Синхронизация остановлена.', 'Could not read {0} or its backup. Sync stopped.')
  Processing=@('Другая операция ещё выполняется.', 'Another operation is in progress.')
  WorkspaceOnly=@('Команда доступна только внутри workspace.', 'This command is only available inside workspace.')
  NeedFolder=@('Нужна папка в workspace.', 'Choose a folder inside workspace.')
  Reparse=@('В этом пути уже есть перенаправление. Выберите обычную папку внутри workspace. Исходная папка и её атрибуты не изменены.', 'This path already contains a redirect. Choose a regular folder inside workspace. The original and its attributes are unchanged.')
  Outside=@('Путь вне workspace.', 'This path is outside workspace.')
  Conflict=@('Путь принадлежал другому проекту. Проверьте историю перед повторным показом.', 'This path belonged to a different project. Check location history before showing it again.')
  Reopen=@('Ссылка изменилась. Откройте меню заново.', 'The link changed. Reopen the menu.')
  NameTaken=@('Имя на рабочем столе уже занято. Ничего не заменено.', 'This desktop name is taken. Nothing was overwritten.')
  TargetChanged=@('Такая ссылка уже ведёт к другой папке. Изменения отменены.', 'This link already points to another folder. Changes cancelled.')
  VisibilityFailed=@('Не удалось изменить видимость ссылки.', 'Could not change link visibility.')
  Title=@('Рабочий стол — workspace', 'Workspace Desktop')
  Wait=@('Обработчик занят. Повторите позже.', 'The watcher is busy. Try again later.')
  SelectFolder=@('Выберите папку в workspace.', 'Select a folder in workspace.')
  CheckOriginal=@('Проверьте расположение оригинала.', 'Check the location of the original folder.')
  Moved=@('Оригинал перемещён. Откройте историю заново.', 'The original folder moved. Reopen location history.')
  Original=@('Оригинал', 'Original')
  Current=@('Текущее расположение', 'Current location')
  Previous=@('Прежний путь', 'Previous path')
  Unavailable=@('Занят или недоступен', 'In use or unavailable')
  Visible=@('Отображается', 'Visible')
  Last=@('Скрыт · последнее имя', 'Hidden · last name')
  Hidden=@('Скрыт', 'Hidden')
  Desktop=@('Рабочий стол', 'Desktop')
  Changed=@('Ссылка изменилась.', 'The link has changed.')
  Visibility=@('Не удалось изменить видимость.', 'Could not change visibility.')
  RefreshPath=@('Путь изменился или занят. Обновите список.', 'This path changed or is in use. Refresh the list.')
  Protected=@('Оригинал защищён.', 'The original folder is protected.')
  VerifyLink=@('Не удалось проверить ссылку.', 'Could not verify the link.')
  MoveFailed=@('Невозможно безопасно переместить оригинал.', 'Could not move the original folder safely.')
  RestoreFailed=@('Не удалось подтвердить восстановление. Проверьте прежний и новый пути.', 'Could not verify the restore. Check both the old and new paths.')
  RefreshName=@('Имя уже занято. Обновите список.', 'This name is already in use. Refresh the list.')
  Location=@('Расположение', 'Location')
  Path=@('Путь', 'Path')
  Status=@('Состояние', 'Status')
  Restore=@('Вернуть расположение', 'Restore location')
  Forget=@('Забыть путь', 'Forget path')
  Open=@('Открыть папку', 'Open folder')
  Refresh=@('Обновить', 'Refresh')
  Close=@('Закрыть', 'Close')
  Select=@('Выберите строку.', 'Select a row.')
  DisabledPath=@('Путь занят или ссылка изменилась. Действия отключены.', 'The path is in use or the link has changed. Actions are unavailable.')
  RootHint=@('Оригинал защищён. Для возврата выберите прежний путь в списке.', 'The original is protected. Select a previous path to restore it.')
  AliasHint=@('Возврат переместит оригинал. Забытый путь перестанет открывать эту папку.', 'Restoring moves the original. Forgetting this path will stop it from opening the folder.')
  IconHint=@('Возврат покажет выбранный значок и скроет прежний. Оригинал останется в workspace.', 'Restoring shows the selected icon and hides the previous one. The original stays in workspace.')
  ForgetConfirm=@("Забыть путь?`n`n{0}`n`nСсылка исчезнет. Программы, использующие этот путь, потеряют доступ к проекту. Оригинал останется на месте.", "Forget this path?`n`n{0}`n`nThe link will disappear. Programs using this path will lose access to the project. The original folder stays in place.")
  RestoreConfirm=@("Переместить оригинал?`n`nИз {0}`nВ {1}`n`nНа текущем месте останется скрытая ссылка.", "Move the original folder?`n`nFrom {0}`nTo {1}`n`nA hidden link will remain at the current location.")
  Yes=@('Да', 'Yes')
  No=@('Нет', 'No')
  Lang=@('Язык', 'Language')
  Auto=@('Авто (Windows)', 'Auto (Windows)')
  Saved=@('Настройки сохранены. Откройте меню заново.', 'Settings saved. Reopen the context menu.')
  WrongTarget=@('Ссылка ведёт не к той папке.', 'Unexpected link target.')
  FlagFailed=@('Не удалось скрыть ссылку.', 'Could not hide the link.')
  InvalidRoot=@('Недопустимый корень workspace.', 'Invalid workspace root.')
  InvalidName=@('Недопустимое имя на рабочем столе.', 'Invalid desktop name.')
 }
 $text=@{}
 foreach($k in $pairs.Keys){$text[$k]=$pairs[$k][$index]}
 return $text
}
function Update-WDLabels($text){
 $changed=$false
 foreach($verb in 'Show','Hide','History'){
  $key=[Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Software\Classes\Directory\shell\WorkspaceDesktop.'+$verb,$true)
  try{
   if(!$key){throw $text.MenuChanged}
   if($key.GetValue('MUIVerb') -cne $text[$verb]){
    $key.SetValue('MUIVerb',$text[$verb])
    $changed=$true
   }
  }finally{if($key){$key.Close()}}
 }
 if($changed){
  if(!('WDLanguageNotify' -as [type])){
   Add-Type -TypeDefinition 'using System;using System.Runtime.InteropServices;public class WDLanguageNotify { [DllImport("shell32.dll")]public static extern void SHChangeNotify(int id,int flags,IntPtr p1,IntPtr p2); }'
  }
  [WDLanguageNotify]::SHChangeNotify(0x8000000,0,[IntPtr]::Zero,[IntPtr]::Zero)
 }
}
function Set-WDLanguage($Directory,[ValidateSet('auto','ru','en')]$Mode){
 $text=Get-WDStrings $Mode
 $lock=[Threading.Mutex]::new($false,'Local\WorkspaceDesktop_'+[Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
 $held=$false
 try{
  try{$held=$lock.WaitOne(12000)}catch [Threading.AbandonedMutexException]{$held=$true}
  if(!$held){throw $text.Processing}
  $file=Join-Path $Directory 'Language.txt'
  $tmp=$file+'.'+[guid]::NewGuid().ToString('N')
  $previous=Get-WDMode $Directory
  try{
   [IO.File]::WriteAllText($tmp,$Mode)
   Update-WDLabels $text
   if([IO.File]::Exists($file)){[IO.File]::Replace($tmp,$file,$tmp+'.old');[IO.File]::Delete($tmp+'.old')}
   else{[IO.File]::Move($tmp,$file)}
  }catch{
   try{Update-WDLabels (Get-WDStrings $previous)}catch{}
   throw
  }finally{if([IO.File]::Exists($tmp)){[IO.File]::Delete($tmp)}}
 }finally{if($held){$lock.ReleaseMutex()};$lock.Dispose()}
}

function Assert-WDPath([string]$value){
 if($value -notmatch '^[a-z]:\\[^\\]' -or $value.Substring(2) -match '[:*?"<>|/\x00-\x1f]|[ .](\\|$)|\\$' -or
    [IO.Path]::GetFullPath($value) -ne $value){throw $ui.Storage}
}
function Get-WDStorage([string]$dir){
 foreach($leaf in 'Install.pending','Installed-WD1.json','Disabled-WD1.json'){
  $path=[IO.Path]::Combine($dir,$leaf)
  if(![IO.File]::Exists($path)){continue}
  if([IO.File]::GetAttributes($path) -band 1024){throw $ui.Storage}
  $state=ConvertFrom-Json -InputObject ([IO.File]::ReadAllText($path))
  if($state.App -ne $dir -or $state.Workspace -isnot [string]){throw $ui.Storage}
  Assert-WDPath $state.Workspace
  return $state.Workspace
 }
 return (Join-Path $HOME 'workspace')
}
