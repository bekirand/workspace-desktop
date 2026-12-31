# GitGuard for Workspace Desktop

## Workspace Desktop 1.1.0

Open WorkspaceDesktop-Setup.exe from Explorer as a standard user. Select **GitGuard** during installation or upgrade, or reopen setup and click **Save settings** after changing the checkbox. It starts off unchecked. Git for Windows must be available at `%ProgramFiles%\Git\cmd\git.exe`. Enable only for trusted local projects. No need to run the demo.

Setup installs GitGuard8.dll and GitInspect.exe under the application folder. The checkbox controls a per-user ICopyHookW registration. GitGuard.txt stores the scope and language. Disabling Workspace Desktop removes the registration and keeps that preference for re-enabling. No additional background watcher is started. Allow Explorer to reload its extensions or sign out and back in if needed. Diagnostics check registration and files, not live delivery of callbacks.

The warning opens with **Cancel** focused. **Show details** lists examples from the scan. Branch findings use local tracking data only. Counts are findings, so shared repositories can occur more than once. A partial scan is labeled. High contrast, insufficient space or a dialog creation failure uses the system prompt with No selected.

Run `GitGuard\Build.ps1 -PreviewUI` to test the native dialog in isolation and render BMP samples under `dist\GitGuard`. This does not register a shell extension.

### Русский

Откройте установщик из Проводника без прав администратора. Отметьте **GitGuard** при установке или обновлении. Позже можно открыть установщик, изменить флажок и нажать **Сохранить**. По умолчанию проверка выключена. Нужен Git for Windows в стандартной папке Program Files.

Перед перемещением, переименованием или удалением реальной папки в workspace Проводник может показать список связанных деревьев, изменённых и новых файлов и веток с локальными коммитами. Кнопка **Отмена** выбрана по умолчанию. **Подробнее** показывает примеры из проверки. Одна ветка может встретиться в нескольких рабочих деревьях. При высокой контрастности или ошибке создания окна появится системный запрос. Для отмены выберите **Нет**. GitGuard не переносит связи, не создаёт резервные копии проектов и не обращается к серверу за состоянием веток.

Проверка рассчитана на доверенные локальные репозитории. Она пропускает Junction, включая значки на рабочем столе. Команды терминала и некоторые операции Проводника могут пройти без проверки. Сканирование занимает до четырёх секунд на папку. Если проверить всё не удалось, появится предупреждение. При отключении интеграции регистрация удаляется. Если Проводник удерживает DLL, перед удалением файлов приложения выйдите из сеанса Windows и войдите снова.

## Developer demo (separate temporary registration)

Build from the repository root with Windows PowerShell or pwsh using `./GitGuard/Build.ps1`. Requires Visual Studio 2022 C++ x64 tools, .NET Framework 4.x and recent Git for Windows in `%ProgramFiles%\Git\cmd\git.exe`. Each build prints a **single-use** directory under `dist\GitGuard`. Keep it in place during the session.

Choose one mode per build. Start the CMD files directly from File Explorer as a standard user, since packaged terminals may have a different registry view.

- **Test-Explorer.cmd** creates disposable repositories in Cases. Select Example, press Delete and choose Cancel. Expect a linked tree, changed file.txt, untracked notes.txt and main with a local commit. Clean serves as a control. The remote references are simulated locally.
- **Workspace.cmd** checks actual folders under `%USERPROFILE%\workspace`. Confirming permits the real operation. Use disposable folders for experiments.
- **Stop.cmd** requests early shutdown. Leave the session console open until it exits. Normal shutdown removes the temporary per-user COM registration after up to 12 minutes. Confirm Closed.txt exists and Active.lab is absent. If the console was forcibly terminated, run **Cleanup.cmd** from the same directory before rebuilding. A loaded DLL may remain cached in Explorer.
- To override automatic language selection use `./Session.ps1 -Mode Demo -Language en` or `-Language ru` from a normal x64 shell. Automatic selection reads the Workspace Desktop language preference then the Windows UI language.

## Behavior and limits

The ICopyHookW handler asks before folder rename, move or deletion when Explorer calls it. Cancel is focused by default. In the system fallback, select No. A clean result proceeds without a dialog. Copies, files, junctions and paths through reparse points are excluded. Other applications, command-line tools and some Explorer operations may bypass this hook.

Inspect.exe runs separately. It checks linked worktrees, staged and unstaged changes, untracked files and all local branch tips including inactive branches. A tip reachable from any locally known remote-tracking ref counts as covered, even with a different name. No fetch or push occurs. Stale refs can mislead. This cannot prove a backup exists. Ignored files, stashes, detached-only commits and reflogs are outside the branch check. Subfolders of a repository are checked for changes within the selected subtree.

The scan can delay Explorer for up to about four seconds per item. Limits include 1,500 directories, 12 repositories, 300 distinct remote tips and 2 Mi characters per Git command. Errors or exceeded limits prompt for confirmation. Only a summary fits in the dialog. System and global Git configuration are disabled, so global ignores and filters may differ. Local external clean/process filters cause an incomplete check. Use trusted folders only.

## Automated tests

In a fresh build directory run `pwsh -NoProfile -File .\Test.ps1`. This creates local fixtures, tests Inspect.exe and invokes IFileOperation with automatic cancellation for risky fixtures. Use -FixturesOnly to skip COM registration. The test data stays in the ignored build directory. CLI exit codes are 0 for no finding, 1 for risk, 2 for incomplete, 11 for outside scope.
