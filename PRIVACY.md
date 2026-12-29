# Privacy policy

## English

Workspace Desktop 1.0.0 and its installer work locally. They send no telemetry, analytics, crash reports, file contents or folder history to the author, GitHub, SignPath or other network services. They do not check for updates. No account is required to use the app.

Diagnostics use temporary files and a test junction. **Copy report** puts the text on the Windows clipboard, which may sync across devices according to your Windows settings.

The watcher reads directory names, paths, link targets and NTFS identifiers to follow folder moves. The app keeps settings, installation state, current and previous paths, local recovery copies and, when needed, diagnostic messages under `%LOCALAPPDATA%\WorkspaceDesktop`. Logs may include personal paths. Setup may retain backups under `%LOCALAPPDATA%\WorkspaceDesktop-backups` or a sibling folder named `WorkspaceDesktop-backup-…`. These backups do not contain project files.

Disabling integration stops monitoring. Local records and links remain until you remove them. See [uninstall instructions](UNINSTALL.md). Windows or other programs may independently sync files or perform security checks. Opening a web link or submitting an issue is a separate action covered by the destination's policy, including the [GitHub privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement). Remove personal paths and identifiers before sharing diagnostics. [Contact the maintainer](SECURITY.md).

## Русский

Workspace Desktop 1.0.0 и установщик работают локально. Они не отправляют телеметрию, отчёты об ошибках, содержимое файлов или историю папок автору, GitHub, SignPath и другим сетевым службам. Программа не проверяет обновления. Учётная запись для её использования не нужна.

Диагностика использует временные файлы и тестовую ссылку. Команда «Скопировать отчёт» помещает текст в буфер обмена Windows. Если включена синхронизация буфера, Windows может передать текст на другие устройства.

Чтобы отслеживать перемещения, программа читает имена и пути папок, цели ссылок и идентификаторы NTFS. Настройки, сведения об установке, текущие и прежние пути, резервные копии состояния и диагностические сообщения хранятся в `%LOCALAPPDATA%\WorkspaceDesktop`. В журнал могут попасть личные пути. Копии установщика и настроек могут сохраняться в `%LOCALAPPDATA%\WorkspaceDesktop-backups` и соседних папках вида `WorkspaceDesktop-backup-…`. Файлы проектов в резервную копию не входят.

После отключения наблюдение прекращается. Записи и ссылки остаются до [ручного удаления](UNINSTALL.md#удаление). Windows и другие программы могут самостоятельно проверять или синхронизировать файлы. При переходе на сайт или отправке обращения действует политика соответствующего сайта, например [GitHub](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement). Перед [обращением к автору](SECURITY.md) убери личные пути и идентификаторы.
