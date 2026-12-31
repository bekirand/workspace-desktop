# Privacy policy

## English

Workspace Desktop 1.1.0 and its installer work locally. They send no telemetry, analytics, crash reports, file contents or folder history to the author, GitHub, SignPath or other network services. They do not check for updates. No account is required to use the app.

In the 1.1.0 release, optional GitGuard runs local Git commands to inspect file status, worktrees, branches and commit ancestry. The dialog may show file names, paths and branch names. GitGuard stores its scope and language preference in GitGuard.txt. It does not record findings or run fetch or push.

Diagnostics use temporary files and a test junction. **Copy report** puts the text on the Windows clipboard, which may sync across devices according to your Windows settings.

The watcher reads directory names, paths, link targets and NTFS identifiers to follow folder moves. The app keeps settings, installation state, current and previous paths, local recovery copies and, when needed, diagnostic messages under `%LOCALAPPDATA%\WorkspaceDesktop`. Logs may include personal paths. Setup may retain backups under `%LOCALAPPDATA%\WorkspaceDesktop-backups` or a sibling folder named `WorkspaceDesktop-backup-…`. These settings backups exclude project files. Moving storage across drives leaves a separate copy of the projects next to the original path.

Disabling integration stops monitoring. Local records and links remain until you remove them. See [uninstall instructions](UNINSTALL.md). Windows or other programs may independently sync files or perform security checks. Opening a web link or submitting an issue is a separate action covered by the destination's policy, including the [GitHub privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement). Remove personal paths and identifiers before sharing diagnostics. [Contact the maintainer](SECURITY.md).

## Русский

После переноса хранилища между дисками рядом с прежним путём остаётся отдельная резервная копия самих проектов.

Workspace Desktop 1.1.0 и установщик работают локально. Они не отправляют телеметрию, отчёты об ошибках, содержимое файлов или историю папок автору, GitHub, SignPath и другим сетевым службам. Программа не проверяет обновления. Учётная запись для её использования не нужна.

В версии 1.1.0 дополнительный компонент GitGuard запускает локальные команды Git для проверки файлов, рабочих деревьев, веток и истории коммитов. В предупреждении могут отображаться пути, имена файлов и веток. GitGuard хранит область проверки и настройку языка в GitGuard.txt. Он не ведёт журнал результатов и не запускает fetch или push.

Диагностика использует временные файлы и тестовую ссылку. Команда «Скопировать отчёт» помещает текст в буфер обмена Windows. Если включена синхронизация буфера, Windows может передать текст на другие устройства.

Чтобы отслеживать перемещения, программа читает имена и пути папок, цели ссылок и идентификаторы NTFS. Настройки, сведения об установке, текущие и прежние пути, резервные копии состояния и диагностические сообщения хранятся в `%LOCALAPPDATA%\WorkspaceDesktop`. В журнал могут попасть личные пути. Копии установщика и настроек могут сохраняться в `%LOCALAPPDATA%\WorkspaceDesktop-backups` и соседних папках вида `WorkspaceDesktop-backup-…`. Копии настроек не содержат файлов проектов.

После отключения наблюдение прекращается. Записи и ссылки остаются до [ручного удаления](UNINSTALL.md#удаление). Windows и другие программы могут самостоятельно проверять или синхронизировать файлы. При переходе на сайт или отправке обращения действует политика соответствующего сайта, например [GitHub](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement). Перед [обращением к автору](SECURITY.md) убери личные пути и идентификаторы.
