# Uninstall Workspace Desktop

[По-русски](#удаление)

**Keep the original workspace folder and its contents.** Removing a path can break programs that still depend on it. Back up your work and check saved paths before removing links.

1. If you want to retire old paths, use **Location history → Forget path** on each unused hidden link while integration is still active. Hide visible project icons first if you also want to retire their paths. Check the target before each action. You can leave junctions in place to keep existing paths working.
2. Close history windows. Run the installer for the installed version and select **Disable**. This stops the watcher and removes its automatic startup and Explorer commands. If setup offers **Enable**, integration is already off. If disabling fails or an update is pending, [resolve it](docs/Updates.md) before proceeding.
   Disabling the 1.1.0 release also unregisters GitGuard. If Explorer still holds the DLL open, sign out and back in before removing application files.

3. Unpin the workspace from Quick Access if desired. Delete only the **00. Workspace** shortcut after verifying its type is Shortcut (.lnk). Keep the workspace directory. Never delete files inside a junction to remove the link. For any remaining junction, verify its exact path, type and destination. If unsure, leave it in place.
4. To remove the program and history permanently, inspect the regular directory `%LOCALAPPDATA%\WorkspaceDesktop`. After a successful disable, remove that program folder only if it contains solely app files and no junctions or other reparse points. Review any backups described in the [privacy policy](PRIVACY.md) individually before removing them. Keep anything you cannot identify. You can also discard the downloaded installer.

## Удаление

**Сохрани исходную папку workspace и её содержимое.** Проверь, какие пути используют программы, и сделай резервную копию проектов.

1. Если старые пути больше не нужны, до отключения выбери **«История расположений» → «Забыть путь»** для каждой ненужной скрытой ссылки. Чтобы освободить путь видимого значка проекта, сначала скрой его. Каждый раз проверяй, куда ведёт ссылка. Можно оставить ссылки, чтобы старые пути продолжали работать.
2. Закрой окна истории. Запусти установщик установленной версии и нажми **«Отключить»**. Он остановит фоновый процесс, уберёт автозапуск и команды Проводника. Если видишь **«Включить»**, интеграция уже отключена. При ошибке отключения или незавершённом обновлении сначала [восстанови установку](docs/Updates.md).
   В версии 1.1.0 отключение также снимает регистрацию GitGuard. Если Проводник удерживает DLL, выйди из сеанса Windows и войди снова перед удалением файлов программы.

3. При желании открепи workspace от быстрого доступа. Удали только ярлык **00. Workspace**, проверив, что его тип — «Ярлык» (.lnk). Сохрани саму папку workspace. Удаление файлов внутри ссылки затрагивает оригиналы. Если остались ссылки, проверь путь, тип и цель каждой. При сомнениях оставь их на месте.
4. Для полного удаления программы и истории после успешного отключения проверь `%LOCALAPPDATA%\WorkspaceDesktop`. Удаляй эту папку, только если она обычная, содержит лишь файлы приложения и в ней нет ссылок на каталоги или других точек повторной обработки. Отдельно проверь каждую копию из [описания хранения данных](PRIVACY.md#русский). Сохрани всё, в чём не уверен. Скачанный установщик тоже можно удалить.
