// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'S.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class SRu extends S {
  SRu([String locale = 'ru']) : super(locale);

  @override
  String get language => 'Язык';

  @override
  String get search => 'Поиск';

  @override
  String get writeAnAnswer => 'Запишите ответ';

  @override
  String get writeANote => 'Запишите заметку';

  @override
  String get subscription => 'Подписка';

  @override
  String get freeSubscription => 'Бесплатно';

  @override
  String get patronSubscription => 'Patron';

  @override
  String get myAccount => 'Аккаунт';

  @override
  String get changeLog => 'Что нового';

  @override
  String get username => 'Имя пользователя';

  @override
  String get email => 'E-mail';

  @override
  String get deleteMyAccount => 'Удалить аккаунт';

  @override
  String get danger => 'Опасно';

  @override
  String get loading => 'Загрузка';

  @override
  String get esc => 'ESC';

  @override
  String get generalSettingsFullTitle => 'Общие настройки';

  @override
  String get generalSettingsShortTitle => 'Общие';

  @override
  String get charactersLimit => 'Лимит символов';

  @override
  String get charactersLimitForNewNotesDesription =>
      'Когда вы устанавливаете лимит, все новые заметки будут иметь это ограничение. А если вам нужно выйти за пределы лимита для одной заметки - просто установите его в настройках заметки.';

  @override
  String get charactersUnlimited => 'Другой';

  @override
  String get madeWithLoveAndFlutter =>
      'Сделано с Flutter ❤ и Open Source Libraries';

  @override
  String get feedbackTextWithEmail =>
      'или отправьте сообщение на idea@xsoulspace.dev';

  @override
  String get niceDayWish =>
      'Спасибо что используете приложение и хорошего дня, полного идей и вдохновения!';

  @override
  String get privacyPolicy => 'Политика конфиденциальности';

  @override
  String get termsAndConditions => 'Условия использования';

  @override
  String get joinDiscord => 'Присоединяйтесь к Discord';

  @override
  String get pleaseNotice => 'Обратите внимание';

  @override
  String get appInfo => 'Last Answer';

  @override
  String appVersion(Object buildNumber, Object version) {
    return 'Версия: $version, билд: $buildNumber';
  }

  @override
  String get frequentlyUsed => 'Часто используемые';

  @override
  String get theme => 'Тема';

  @override
  String get themeSystem => 'Как в системе';

  @override
  String get themeDark => 'Темная';

  @override
  String get themeLight => 'Светлая';

  @override
  String get projectsDirection => 'Направление заметок';

  @override
  String get settings => 'Настройки';

  @override
  String get settingsSectionYou => 'Вы';

  @override
  String get settingsSectionAppearance => 'Внешний вид';

  @override
  String get settingsSectionNotes => 'Заметки';

  @override
  String get settingsSectionData => 'Данные и синхронизация';

  @override
  String get settingsSectionAgents => 'Агенты';

  @override
  String get settingsSectionAbout => 'О приложении';

  @override
  String get settingsJumpHint => 'Перейти к настройке…';

  @override
  String get noteSettings => 'Настройки заметки';

  @override
  String get wordNew => 'Новое';

  @override
  String get yes => 'Да';

  @override
  String get no => 'Нет';

  @override
  String get noProjectsYet => 'Тут пока пусто';

  @override
  String get createIdeaHelperText => 'Создать туториал';

  @override
  String get whatsYourIdea => 'В чём идея?';

  @override
  String get lastAnswer => 'Последний ответ';

  @override
  String get idea => 'Идея';

  @override
  String get note => 'Заметка';

  @override
  String get chat => 'Чат';

  @override
  String get answer => 'Ответ';

  @override
  String get cancel => 'Отменить';

  @override
  String get close => 'Закрыть';

  @override
  String get about => 'О приложении';

  @override
  String get aboutAbstractWhatFor => 'Зачем?';

  @override
  String get delete => 'Удалить';

  @override
  String get deleteThisNote => 'Удалить заметку';

  @override
  String get areYouSure => 'Вы уверены?';

  @override
  String willBeLost(Object title) {
    return '$title будет потерян безвозвратно';
  }

  @override
  String get philosophyInspirationTitle => 'Вдохновление';

  @override
  String get philosophyAbstractWhatElse => 'Что ещё?';

  @override
  String get philosophyAbstractFiveWhyesWhat =>
      'Можно использовать: \"Пять почему\"';

  @override
  String get philosophyAbstractFiveWhyesWhy =>
      'Потому что благодаря этой технике можно углубить область, изучаемой или создаваемой идеи или проблемы. В качестве метода используется изучение \"причины и эффекта\". Больше об этой технике: https://ru.wikipedia.org/wiki/Пять_почему';

  @override
  String get philosophyAbstractPDSAWhy =>
      'Потому что это наиболее универсальная техника, не содержащаяя твердых вопросов, как \"Пять почему\", позволяющая реализовать не просто глубинное изучение идеи или проблемы, а изучение области. Больше об этой технике:  https://ru.wikipedia.org/wiki/Цикл_Деминга';

  @override
  String get philosophyAbstractPDSAWhat =>
      'Ещё можно использовать: \"PDCA/PDSA (Plan-Do-Check(Study)-Act): Цикл Деминга - Шухарта\"';

  @override
  String get philosophyAbstractSixSigmaWhy =>
      'Если проблема или идея связана с производством - стоит посмотреть этот метод. Он позволяет контролировать процесс улучшения и создания бизнес процессов и продуктов. Больше об этой технике:  https://ru.wikipedia.org/wiki/Шесть_сигм';

  @override
  String get philosophyAbstractSixSigmaWhat =>
      'Ещё можно использовать: \"Шесть сигм\" ';

  @override
  String get aboutAbstractWhatForDescription =>
      'Это приложение создано для момента, когда нужно быстро описать свои идеи и мысли; чтобы облегчить решение сложных проблем и обмен идеями между людьми.';

  @override
  String get aboutAbstractHowDescription =>
      'Можно использовать раздел Вдохновление, чтобы получить пример с какими техниками возможно использовать приложение.';

  @override
  String get aboutAbstractIdeasImprovementsBugs => 'Идеи Улучшения Баги?';

  @override
  String get supporterDaysLeft => 'Осталось дней Поддерживателя';

  @override
  String get youCanSupportAppDevelopment =>
      'Вы можете поддержать разработку приложения, посмотрев короткую рекламу ниже. Это поможет мне улучшить приложение и сделать его лучше.';

  @override
  String get youUsedThisAppFor => 'Вы пользуетесь приложением уже';

  @override
  String get days => 'дней';

  @override
  String get andHaveSupported => 'и поддержали';

  @override
  String get unfortunatelyThisPlatformHasNoAbilitiesToSupport =>
      'К сожалению, на этой платформе пока нет возможности поддержать приложение:)';

  @override
  String get butYouCanGoTo => 'Но вы можете перейти';

  @override
  String get toTheWebsite => 'на вебсайт:)';

  @override
  String get whatSupporterDaysMeans => 'Что такое \"Дни Поддерживателя\"?';

  @override
  String get supporterDaysAre =>
      'Дни Поддерживателя - это дни, которые даются пользователю приложения за поддержку проекта. Каждый раз, когда пользователь использует приложение, у него списывается один День Поддерживателя (всего один раз за день, не зависит тот того, сколько раз за день пользователь открывал приложение) и также добавляется 1 день в общее кол-во дней, которое человек поддерживал проект). Если пользователь ни разу не открыл приложение, то дни не списываются:)';

  @override
  String get supporterDaysMainFunctionality =>
      'Основной функционал Дней Поддерживателя никак не влияет на что-либо, однако в будущем они будут давать возможность использовать дополнительные фичи приложения - для меня самое важное, чтобы ни при каких условиях основной функционал добавления/редактирования заметок и идей не был заблокирован, а все остальное - это просто бонусы, если человек решит поддержать проект :)';

  @override
  String get toGetSupporterDays =>
      'Чтобы получить Дни Поддерживателя, пользователь может нажать кнопку \"смотреть рекламу\", и после просмотра (буду экспериментировать, но пока это 60 секунд), ему будут начислены 7 Дней Поддерживателя.';

  @override
  String get watchAd => 'Смотреть рекламу';

  @override
  String get adPleaseNote =>
      'Реклама в настоящее время работает только в Google Chrome и Firefox. Safari блокирует рекламу, поэтому в настоящее время она не работает.';

  @override
  String get exportImportData => 'Бекап';

  @override
  String get fileSaved => 'Файл сохранен 🎉';

  @override
  String get load => 'Загрузить';

  @override
  String get confirm => 'Подтвердить';

  @override
  String get confirmProjectsOwerwrite => 'Подтвердить перезапись проектов';

  @override
  String get projectsFromFileRestored => 'Проекты из файла восстановлены 🎉';

  @override
  String get beCarefulItsInreversableAction =>
      'Осторожно, это не обратимое действие!';

  @override
  String get byLoadingFileWarning =>
      'Загружая файл вы перезапишете все текущие проекты в приложении. \nБудьте осторожным, это не обратимое действие!';

  @override
  String rewardForAdThankYou(Object days) {
    return '🎉🎉🎉 Поздравляю - добавлены $days Дней Поддерживателя:) 🎉🎉🎉 Спасибо за поддержку!';
  }

  @override
  String get yourProjectWasCopiedToClipboard =>
      'Проект скопирован в буфер обмена (Copyboard) 🎉';

  @override
  String get allProjectsWereCopiedToClipboard =>
      'Все проекты скопированы в буфер обмена (Copyboard)🎉';

  @override
  String get applyTimestamp => 'Применить timestamp';

  @override
  String get restoreFromFile => 'Восстановить из файла';

  @override
  String get saveToFile => 'Сохранить в файл';

  @override
  String get copyAllProjectsToClipboard => 'Скопировать в буфер обмена';

  @override
  String get getAllProjectsFromClipboard => 'Восстановить из буфера обмена';

  @override
  String get searchProjects => 'Искать проекты';

  @override
  String get addProjects => 'Добавить';

  @override
  String get create => 'Создать';

  @override
  String get edit => 'Править';

  @override
  String get folder => 'Папку';

  @override
  String get folderName => 'Имя папки';

  @override
  String get projects => 'Проекты';

  @override
  String get folders => 'Папки';

  @override
  String get save => 'Сохранить';

  @override
  String get limitReached => 'Лимит достигнут';

  @override
  String get createFolder => 'Создать папку';

  @override
  String get deleteFolder => 'Удалить папку?';

  @override
  String get folderDeletionWillNotDeleteProjects =>
      '\nУдаление этой папки не удаляет никакую заметку или идею.';

  @override
  String get useFoldersForNotes =>
      'Используйте 🗂️ Папки для заметок и идей, чтобы быстро организовать их.  ';

  @override
  String youCanCreateUpTo(Object foldersLimit) {
    return '\n\nВы можете создать до $foldersLimit папок.';
  }

  @override
  String get clickToEditFolders => 'Редактировать папки';

  @override
  String get all => 'Все';

  @override
  String get githubSync => 'Синхронизация GitHub';

  @override
  String get connectGithub => 'Подключить GitHub…';

  @override
  String get disconnectGithub => 'Отключить GitHub';

  @override
  String get githubConnected => 'GitHub подключён';

  @override
  String githubConnectFailed(String error) {
    return 'Не удалось подключить GitHub: $error';
  }

  @override
  String get chooseRepository => 'Выберите репозиторий';

  @override
  String get createNewRepository => 'Создать новый репозиторий';

  @override
  String get repoNameHint => 'имя-репозитория';

  @override
  String get subdirectory => 'Подкаталог';

  @override
  String get backupToGithub => 'Резервная копия в GitHub';

  @override
  String get restoreFromGithub => 'Восстановить из GitHub';

  @override
  String get githubBackupDone => 'Скопировано в GitHub ✓';

  @override
  String get githubRestoreDone => 'Восстановлено из GitHub ✓';

  @override
  String get pasteTokenInstead => 'Вставить токен вручную';

  @override
  String get tokenGuideTitle => 'Создайте fine-grained токен';

  @override
  String get tokenStep1 => '1. Откройте github.com и войдите.';

  @override
  String get tokenStep2 =>
      '2. Нажмите «Generate new token» на странице токенов (кнопка ниже).';

  @override
  String get tokenStep3 =>
      '3. Repository access → «Only select repositories» → выберите репозиторий заметок.';

  @override
  String get tokenStep4 =>
      '4. Permissions → Contents → «Read and write». Больше ничего.';

  @override
  String get tokenStep5 =>
      '5. Установите срок действия, сгенерируйте и вставьте токен сюда.';

  @override
  String get tokenFieldLabel => 'Токен (ghu_… / github_pat_…)';

  @override
  String get connectWithToken => 'Подключить';

  @override
  String get openGithubTokens => 'Открыть страницу токенов GitHub';

  @override
  String get manageTokens => 'Управление токенами / отзыв';

  @override
  String get storage => 'Хранилище';

  @override
  String get storageSectionHint =>
      'Заметки всегда хранятся в локальной базе на этом устройстве. Включите ниже любые другие места для дополнительных синхронизированных копий: каждое добавляет резервную копию, и их можно сочетать. Отметьте одно как основное (★): восстановление по умолчанию использует его.';

  @override
  String get storageLocalDb => 'Локальная база данных';

  @override
  String get storageLocalDbHint =>
      'Всегда включена. Быстро и приватно — данные не покидают это устройство.';

  @override
  String get storageFilesystem => 'Папка на этом устройстве';

  @override
  String get storageFilesystemHint =>
      'Хранит копию в выбранной вами папке — легко открыть любым файловым менеджером или включить в свои резервные копии.';

  @override
  String get storageGitOffline => 'Git-папка (офлайн)';

  @override
  String get storageGitOfflineHint =>
      'Хранит копию в локальном Git-репозитории: каждый бэкап версионируется, можно смотреть историю и откатываться. Аккаунт не нужен.';

  @override
  String get storageGithubOption => 'GitHub';

  @override
  String get storageGithubOptionHint =>
      'Приватная облачная копия в вашем репозитории GitHub — защита при потере устройства. Настройте её в разделе «GitHub Sync» ниже.';

  @override
  String get storagePrimary =>
      'Основное хранилище — восстановление по умолчанию использует его';

  @override
  String get storageSetAsPrimary => 'Сделать основным';

  @override
  String get storageFolderPathLabel => 'Путь к папке';

  @override
  String get storageGitPathLabel => 'Путь к папке репозитория';

  @override
  String get storagePathHint =>
      'Если папки ещё нет, она будет создана автоматически.';

  @override
  String get storageBackupNow => 'Сохранить копию сейчас';

  @override
  String get storageRestoreNow => 'Восстановить из копии';

  @override
  String get storageBackupDone => 'Копия сохранена ✓';

  @override
  String get storageRestoreDone => 'Восстановлено ✓';

  @override
  String get storageNoBackupFound => 'В этом месте пока нет резервной копии.';

  @override
  String get storageOperationFailed =>
      'Не удалось выполнить операцию с хранилищем';

  @override
  String get storageOpenGithubSetup => 'Открыть настройки GitHub';

  @override
  String get storageNotAvailable => 'Недоступно на этой платформе';

  @override
  String get storageMeshTitle => 'Синхронизация между устройствами';

  @override
  String get storageMeshHint =>
      'Соедините свои устройства напрямую по Wi‑Fi — без аккаунта и облака. Покажите код, отсканируйте — готово.';

  @override
  String get storageMeshBecomeMain => 'Сделать это устройство основным';

  @override
  String get storageMeshJoinWithCode => 'У меня есть код';

  @override
  String storageMeshWaitingHint(String joinWithCode) {
    return 'Не закрывайте этот экран. На втором устройстве нажмите «$joinWithCode» и отсканируйте код или вставьте его.';
  }

  @override
  String get storageMeshCopyCode => 'Копировать код';

  @override
  String get storageMeshCodeCopied => 'Код скопирован';

  @override
  String get storageMeshPasteTitle => 'Вставьте код сопряжения';

  @override
  String get storageMeshScanQr => 'Сканировать QR-код';

  @override
  String get storageMeshConnectButton => 'Подключить';

  @override
  String get storageMeshMainBadge => 'Основное устройство';

  @override
  String get storageMeshJoinedStatus =>
      'Соединено с основным устройством. Заметки синхронизируются автоматически, пока оба в одной сети.';

  @override
  String storageMeshConnectedCount(int count) {
    return 'Подключено устройств: $count';
  }

  @override
  String get storageMeshSyncNow => 'Синхронизировать';

  @override
  String get storageMeshSyncDone => 'Устройства синхронизированы ✓';

  @override
  String storageMeshPairingFailed(String error) {
    return 'Не удалось подключиться: $error';
  }

  @override
  String get storageMeshAdvanced => 'Расширенные настройки (отладка)';

  @override
  String get liveSharingTitle => 'Делиться моей активностью в реальном времени';

  @override
  String get liveSharingSubtitle =>
      'Подключённые устройства видят, над чем вы работаете (документ и активность, но не содержимое). Агенты всегда видны вам. Пока выключено — с этого устройства ничего не уходит.';

  @override
  String get storageMeshUnpair => 'Отвязать устройства';

  @override
  String get tokenSafety =>
      'Безопасность: токен хранится только на этом устройстве в защищённом хранилище ОС и отправляется только на api.github.com. Давайте доступ лишь к нужным репозиториям, устанавливайте короткий срок действия и отзывайте токен в любой момент в настройках GitHub. Вы несёте ответственность за созданные токены — мы не можем их восстановить или сбросить.';

  @override
  String get allow => 'Разрешить';

  @override
  String get deny => 'Запретить';

  @override
  String get reject => 'Отклонить';

  @override
  String get retry => 'Повторить';

  @override
  String get copy => 'Копировать';

  @override
  String get discuss => 'Обсудить';

  @override
  String get desktopOnly => 'только компьютер';

  @override
  String get agentSettingsTitle => 'Агенты';

  @override
  String agentConfigUnreadable(String error) {
    return 'Файл конфигурации не читается, используются значения по умолчанию: $error';
  }

  @override
  String get agentServersSection => 'Серверы агентов';

  @override
  String get agentServerAdd => 'Добавить сервер';

  @override
  String get agentServersEmptyHint =>
      'Своих серверов нет. Установите Antigravity здесь или используйте агент, который уже есть на компьютере (Codex CLI, Pi, Claude Code ACP, Grok).';

  @override
  String get agentAntigravityInstall => 'Установить Antigravity';

  @override
  String get agentAntigravitySignIn => 'Войти в Antigravity';

  @override
  String get agentAntigravityInstalling => 'Установка Antigravity…';

  @override
  String get agentAntigravityHashMismatch =>
      'Загрузка Antigravity не совпала с хешем реестра.';

  @override
  String get agentAntigravitySignedIn => 'Вход в Antigravity выполнен.';

  @override
  String get agentAntigravityAuthUnavailable =>
      'Antigravity не предложил способ входа.';

  @override
  String get agentSessionMode => 'Режим';

  @override
  String get agentSessionOptionsHint =>
      'Действует для следующей сессии и для уже открытой.';

  @override
  String get agentSessionOptionsEmpty =>
      'Модель, уровень размышления и режим появятся здесь после первой сессии.';

  @override
  String get agentServerNameHint => 'имя';

  @override
  String get agentServerCommandHint => 'команда';

  @override
  String get agentServerRemove => 'Удалить сервер';

  @override
  String get agentServerArgsHint => 'аргументы (через запятую)';

  @override
  String get agentServerEnvHint =>
      'env — ИМЯ=значение, по строке; \$VAR подставляется из окружения';

  @override
  String get agentProvidersSection => 'Провайдеры';

  @override
  String get agentProviderKeyStored => 'ключ сохранён на этом устройстве';

  @override
  String get agentProviderKeyHint =>
      'API-ключ (хранится в защищённом хранилище)';

  @override
  String get agentProviderKeyRemove => 'Удалить сохранённый ключ';

  @override
  String get agentProviderEnvHint => 'переменная окружения для ключа';

  @override
  String get agentProviderBaseUrlHint => 'базовый URL';

  @override
  String get agentProviderModelsHint => 'модели (по одной в строке)';

  @override
  String get agentProviderDefaultModelHint => 'модель по умолчанию';

  @override
  String get agentChatDefaultsSection => 'Настройки чата';

  @override
  String get agentChatProviderHint => 'провайдер по умолчанию';

  @override
  String get agentChatProviderEmptyHint =>
      'Провайдеры не настроены — добавьте их в разделе «Провайдеры»';

  @override
  String get agentChatModelHint => 'модель по умолчанию';

  @override
  String get agentChatModelEmptyHint =>
      'Добавьте провайдера, чтобы выбрать модель по умолчанию';

  @override
  String get agentChatSystemPromptHint => 'системный промпт по умолчанию';

  @override
  String get agentChatNoTransport => 'выберите агента или модель выше';

  @override
  String get agentChatAcpDesktopOnly =>
      'ACP-агенты работают только на компьютере';

  @override
  String get agentChatNoAgentDetected => 'ACP-агент не найден';

  @override
  String get agentChatMissingKey =>
      'Нет API-ключа для этого провайдера — добавьте его в настройках «Агенты и модели».';

  @override
  String get agentChatConsentDeclined =>
      'Отправка в облако запрещена для этого документа.';

  @override
  String get agentChatConsentTitle => 'Отправить этот диалог в облако?';

  @override
  String agentChatConsentBody(String provider, String model) {
    return 'Текст диалога будет отправлен в $provider с моделью $model. Действует только для этого документа.';
  }

  @override
  String get agentChatSystemPromptTitle =>
      'Системный промпт для этого документа';

  @override
  String agentChatCloudLabel(String label) {
    return 'облако · $label';
  }

  @override
  String get agentChatStatusReady => 'готов';

  @override
  String get agentChatStatusStarting => 'запуск';

  @override
  String get agentChatStatusError => 'ошибка';

  @override
  String get agentChatStatusStopped => 'остановлен';

  @override
  String get agentChatStatusIdle => 'ожидание';

  @override
  String get agentChatPickTransport => 'Выберите агента или модель';

  @override
  String get agentChatUseLocalExecutable =>
      'Указать локальный исполняемый файл';

  @override
  String get agentChatInstallTitle => 'Установить ACP-агента';

  @override
  String get agentChatRecheck => 'Проверить снова';

  @override
  String get agentChatExecutableNotFound => 'Исполняемый файл не найден';

  @override
  String get agentChatAuthRequired =>
      'Требуется вход — агент выполняет авторизацию сам. Следуйте подсказке ниже и отправьте снова.';

  @override
  String get worldBindingSheetTitle => 'Подключиться к миру';

  @override
  String get worldBindingEmbedded => 'Это приложение (встроенный мир)';

  @override
  String get worldBindingEmbeddedSubtitle =>
      'Агентная среда внутри Last Answer';

  @override
  String get worldBindingNoWorlds =>
      'Миры не найдены — свяжите устройство или добавьте endpoint.';

  @override
  String get worldBindingManual => 'Добавить endpoint…';

  @override
  String get worldBindingManualHint => 'http://host:port';

  @override
  String get worldBindingEndpointLabel => 'Endpoint';

  @override
  String get worldBindingInvalidEndpoint =>
      'Введите корректный http(s) endpoint';

  @override
  String get worldBindingSeat => 'seat';

  @override
  String get worldBindingReadOnly => 'только чтение';

  @override
  String get agentChatWorkspaceTooltip => 'Рабочая папка агента';

  @override
  String get agentChatPickWorkspace => 'Выбрать рабочую папку агента';

  @override
  String get agentChatContextReset =>
      'Процесс агента перезапущен — предыдущие сообщения — только история.';

  @override
  String get supervisorSectionTitle => 'Автоматизации';

  @override
  String get supervisorSectionEmpty =>
      'На этом устройстве ещё нет объявленных автоматизаций.';

  @override
  String get supervisorSectionUnsupported =>
      'Автоматизации недоступны на этой платформе.';

  @override
  String get supervisorSectionRefresh => 'Обновить состояние автоматизаций';

  @override
  String get supervisorSectionDrifted => 'изменена — сходимость ожидается';

  @override
  String get supervisorSectionAdd => 'Новая автоматизация';

  @override
  String get supervisorSectionEdit => 'Изменить автоматизацию';

  @override
  String get supervisorSectionName => 'Название';

  @override
  String get supervisorSectionKindService => 'Постоянно';

  @override
  String get supervisorSectionKindJob => 'По расписанию';

  @override
  String get supervisorSectionOnDemand => 'Вручную';

  @override
  String get supervisorSectionRepeating => 'Повторение';

  @override
  String get supervisorSectionEvery => 'Каждые';

  @override
  String get supervisorSectionUnitMinutes => 'минуты';

  @override
  String get supervisorSectionUnitHours => 'часы';

  @override
  String get supervisorSectionUnitDays => 'дни';

  @override
  String get supervisorSectionCommand => 'Команда';

  @override
  String get supervisorSectionArgs => 'Аргументы';

  @override
  String get supervisorSectionCommandHint =>
      'Только десктоп, напр. /usr/bin/backup';

  @override
  String get supervisorSectionSchedule => 'Расписание';

  @override
  String supervisorSectionNextRun(String time) {
    return 'следующий запуск: $time';
  }

  @override
  String supervisorSectionDeleteWarn(String name) {
    return 'Удалить «$name» из планов этого устройства?';
  }

  @override
  String get supervisorSectionAuthorHint =>
      'Сохранено как план на этом устройстве. Запускается при конвергенции супервизора.';

  @override
  String get storageMeshNotSharing => 'Сейчас ничего не раздаётся';

  @override
  String get storageMeshStartSharing => 'Включить раздачу';

  @override
  String get supervisorGroupServices => 'Сервисы';

  @override
  String get supervisorGroupSchedules => 'Расписания';

  @override
  String get supervisorGroupAgents => 'Агенты';

  @override
  String get supervisorSectionKindCommand => 'Команда';

  @override
  String get supervisorSectionKindAgent => 'Задача агента';

  @override
  String get supervisorSectionInstructions => 'Инструкции';

  @override
  String get supervisorSectionInstructionsHint => 'Что должен сделать агент';

  @override
  String get supervisorSectionAnchorAt => 'в';

  @override
  String get supervisorSectionTimeHint => 'ЧЧ:мм, напр. 03:00';

  @override
  String get supervisorScheduleDaily => 'Ежедневно';

  @override
  String supervisorScheduleDailyAt(String time) {
    return 'Ежедневно в $time';
  }

  @override
  String get supervisorScheduleWeekly => 'Еженедельно';

  @override
  String supervisorScheduleEveryDays(int n) {
    return 'Каждые $n дн.';
  }

  @override
  String supervisorScheduleEveryHours(int n) {
    return 'Каждые $n ч.';
  }

  @override
  String supervisorScheduleEveryMinutes(int n) {
    return 'Каждые $n мин.';
  }

  @override
  String supervisorScheduleAt(String time) {
    return 'в $time';
  }

  @override
  String supervisorSectionStats(String state, int count, String last) {
    return '$state · перезапуски $count · последний запуск $last';
  }

  @override
  String get supervisorSectionStateActive => 'Активна';

  @override
  String get supervisorSectionStateIdle => 'Ещё не запускалась';

  @override
  String get storageMeshPermissionBlocked =>
      'macOS заблокировал доступ к папке с заметками. Разрешите Last Answer в Системных настройках → Конфиденциальность и безопасность → Файлы и папки, затем повторите.';

  @override
  String get storageMeshRetrySharing => 'Повторить';

  @override
  String get agentCodeChange => 'Изменение кода';

  @override
  String get chatGptSubscriptionTitle => 'План ChatGPT';

  @override
  String get chatGptContinue => 'Продолжить с ChatGPT';

  @override
  String get chatGptSignOut => 'Выйти';

  @override
  String get chatGptUsage => 'Использование и доступ приложений';

  @override
  String get chatGptChooseAccount => 'Выберите аккаунт';

  @override
  String get chatGptAccount => 'Аккаунт';

  @override
  String get chatGptChooseModel => 'Выберите модель';

  @override
  String get chatGptRefreshModels => 'Обновить модели';

  @override
  String get chatGptVerifyAccess => 'Проверить доступ к модели';

  @override
  String get chatGptAccessUnchecked =>
      'Аккаунт подключён. Доступ к модели ещё не проверен.';

  @override
  String get chatGptAccessVerified => 'Доступ к модели проверен.';

  @override
  String get chatGptPlanPermissionRequired =>
      'Разрешите приложению использовать ваш план в настройках ChatGPT.';

  @override
  String get chatGptWorking => 'Выполняется…';

  @override
  String get chatGptRevocationUnconfirmed =>
      'Удалённый выход не подтверждён. Отключите приложение в настройках ChatGPT.';

  @override
  String get chatGptConnectionError =>
      'Не удалось подключиться к ChatGPT. Повторите попытку или проверьте доступ приложения в настройках ChatGPT.';

  @override
  String get chatGptDesktopOnly =>
      'Вход в ChatGPT доступен в приложении для компьютера.';

  @override
  String get chatGptSignInRequired =>
      'Подключите аккаунт ChatGPT и разрешите доступ к плану перед отправкой.';

  @override
  String get chatGptModelRequired => 'Выберите модель ChatGPT перед отправкой.';

  @override
  String get chatGptDocumentConsentRequired =>
      'Подтвердите использование облака для документа, аккаунта, модели и рабочего пространства перед отправкой.';

  @override
  String get grokSubscriptionTitle => 'Подписка Grok';

  @override
  String get grokContinue => 'Продолжить с Grok';

  @override
  String get grokDeviceSignIn => 'Код устройства';

  @override
  String get grokSignOut => 'Выйти';

  @override
  String get grokChooseAccount => 'Выберите аккаунт Grok';

  @override
  String get grokAccount => 'Аккаунт Grok';

  @override
  String get grokChooseModel => 'Выберите модель Grok';

  @override
  String get grokRefreshModels => 'Обновить модели';

  @override
  String get grokVerifyAccess => 'Проверить доступ';

  @override
  String get grokAccessUnchecked => 'Доступ не проверен';

  @override
  String get grokAccessVerified => 'Доступ проверен на этом устройстве';

  @override
  String get grokPlanPermissionRequired =>
      'Токен этого аккаунта не включает доступ к плану.';

  @override
  String get grokWorking => 'Выполняется';

  @override
  String get grokRevocationUnconfirmed =>
      'Удалённый выход не подтверждён. Локальные токены удалены.';

  @override
  String get grokConnectionError => 'Не удалось связаться с аккаунтом Grok.';

  @override
  String get grokDesktopOnly =>
      'Вход в Grok доступен в приложении для компьютера.';

  @override
  String get grokSignInRequired =>
      'Подключите аккаунт Grok и разрешите доступ к плану перед отправкой.';

  @override
  String get grokModelRequired => 'Выберите модель Grok перед отправкой.';

  @override
  String get grokDocumentConsentRequired =>
      'Подтвердите использование облака для документа, аккаунта, модели и рабочего пространства перед отправкой.';

  @override
  String get grokClientNotRegistered =>
      'У Last Answer ещё нет client id от xAI. Вход закрыт.';

  @override
  String get grokRegistrationHint =>
      'Отправьте xAI referrer и redirect выше, чтобы зарегистрировать это приложение.';

  @override
  String get worldConversationChoose => 'Выберите разговор';

  @override
  String get worldConversationHint => 'Напишите в этот разговор мира';

  @override
  String get worldConversationSend => 'Отправить в мир';

  @override
  String get worldConversationReconnect => 'Переподключиться';

  @override
  String get worldConversationPublic =>
      'Сообщения видны участникам этого мира.';

  @override
  String get worldTaskPermission => 'Разрешение на задачу';

  @override
  String get worldTaskPermissionHint =>
      'Выберите задачу, участника и точные файлы. Мир проверяет и сохраняет разрешение; изменения по-прежнему требуют проверки и поддерживают отмену.';

  @override
  String get worldTaskTarget => 'Задача';

  @override
  String get worldTaskActor => 'ID участника';

  @override
  String get worldTaskPaths => 'Точные относительные пути, по одному в строке';

  @override
  String get worldTaskMinutes => 'Срок действия (минуты)';

  @override
  String get worldTaskRequired => 'Обязательное поле';

  @override
  String get worldTaskRevoke => 'Отозвать';

  @override
  String get worldTaskAuthorize => 'Разрешить задачу';

  @override
  String get supervisorExecutionRun => 'Запустить автоматизации';

  @override
  String get supervisorExecutionEnable => 'Включить расписания';

  @override
  String get supervisorExecutionPause => 'Приостановить расписания';

  @override
  String get supervisorExecutionCancel => 'Отменить текущий запуск';

  @override
  String get supervisorExecutionAppOpen =>
      'Выполнение доступно, пока Last Answer открыт.';

  @override
  String get supervisorExecutionStop => 'Остановить запущенные задачи';

  @override
  String get worldChatUnsupported =>
      'Чату мира нужна локальная файловая система (десктоп).';

  @override
  String get worldChatNewConversation => 'Новый разговор';

  @override
  String get worldChatTopicLabel => 'Тема';

  @override
  String get worldChatTopicHint => 'О чём этот разговор?';

  @override
  String get worldChatNoActorsYet =>
      'Актёров пока нет — создайте в Настройки → Агенты и модели.';

  @override
  String get worldChatOpen => 'Открыть';

  @override
  String get worldChatCancel => 'Отмена';

  @override
  String get worldChatConversations => 'Разговоры';

  @override
  String get worldChatNoConversations => 'Разговоров пока нет.';

  @override
  String get worldChatCloseTooltip => 'Закрыть разговор';

  @override
  String worldChatUnreadDivider(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count новых',
      many: '$count новых',
      few: '$count новых',
      one: '$count новое',
    );
    return '$_temp0';
  }

  @override
  String get worldChatBeatReply => 'Ответить';

  @override
  String get worldChatBeatDetails => 'Факты сообщения';

  @override
  String worldChatReplyingTo(String name) {
    return 'Ответ для $name';
  }

  @override
  String get worldChatCancelReply => 'Отменить ответ';

  @override
  String get worldChatPickHint => 'Выберите разговор или начните новый.';

  @override
  String get worldChatFirstWord =>
      'Скажите первое слово — актёры этого разговора его услышат.';

  @override
  String get worldChatLoadOlder => 'Загрузить старые сообщения';

  @override
  String get worldChatJumpToLatest => 'К последнему';

  @override
  String get worldChatComposerHint => 'Напишите в разговор…';

  @override
  String get worldChatSend => 'Отправить';

  @override
  String worldChatParticipants(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count участников',
      many: '$count участников',
      few: '$count участника',
      one: '$count участник',
    );
    return '$_temp0';
  }

  @override
  String worldChatBeats(int count) {
    return '$count сообщений';
  }

  @override
  String get worldChatMenuMessageActor => 'Написать актёру…';

  @override
  String get worldChatMenuNewChannel => 'Новый канал…';

  @override
  String get worldChatMenuNewWorkspace => 'Новая рабочая область…';

  @override
  String get worldChatPickActorTitle => 'Написать актёру';

  @override
  String get worldChatSearchActors => 'Поиск актёров…';

  @override
  String get worldChatNoMatchingActors => 'Нет подходящих актёров.';

  @override
  String get worldChatNewChannelTitle => 'Новый канал';

  @override
  String get worldChatChannelNameLabel => 'Название канала';

  @override
  String get worldChatChannelNameHint => 'напр. design-crit';

  @override
  String get worldChatChannelCreate => 'Создать';

  @override
  String get worldChatChannelNameTaken =>
      'Канал с таким названием уже существует.';

  @override
  String get worldChatNewWorkspaceTitle => 'Новая рабочая область';

  @override
  String get worldChatWorkspaceNameLabel => 'Название';

  @override
  String get worldChatWorkspaceNameHint => 'напр. запуск Orbit';

  @override
  String get worldChatWorkspaceAddFolder => 'Добавить папку…';

  @override
  String get worldChatWorkspaceCreate => 'Создать';

  @override
  String worldChatMessageHint(String name) {
    return 'Написать $name…';
  }

  @override
  String worldChatMembers(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count участников',
      many: '$count участников',
      few: '$count участника',
      one: '$count участник',
    );
    return '$_temp0';
  }

  @override
  String get actorsNoneYet => 'Актёров пока нет — создайте первого ниже.';

  @override
  String get actorsCreateActor => 'Создать актёра';

  @override
  String get actorsNameLabel => 'Имя актёра';

  @override
  String get actorsNameHint => 'напр. Toby Researcher';

  @override
  String get actorsBrainLabel => 'Мозг';

  @override
  String get actorsBrainSet => 'Набор мозгов';

  @override
  String get actorsBrainSetOwn => 'Свой набор';

  @override
  String get actorsBrainSetAuto => 'Автоматически — следует политике мира';

  @override
  String get actorsBrainSetAdd => 'Добавить модель';

  @override
  String get actorsSelfBind => 'Может менять свой мозг сам';

  @override
  String get actorsSelfBindHint => 'В пределах своего набора, самостоятельно';

  @override
  String get actorsRoleLabel => 'Роль (необязательно)';

  @override
  String get actorsRoleHint => 'напр. научный ассистент';

  @override
  String get firstRunTitle => 'Познакомьтесь с первым актором';

  @override
  String get firstRunSubtitle =>
      'Всё здесь начинается с разговора. Дайте первому актору имя, необязательную персону и мозг — он поприветствует вас в личном сообщении, и всё это можно изменить позже.';

  @override
  String get firstRunNameLabel => 'Имя';

  @override
  String get firstRunNameHint => 'напр. Тоби';

  @override
  String get firstRunPersonaLabel => 'Персона (необязательно)';

  @override
  String get firstRunPersonaHint => 'Как этот актор должен думать и говорить?';

  @override
  String get firstRunBrainLabel => 'Мозг';

  @override
  String get firstRunNoBrains =>
      'На этом устройстве пока нет доступных мозгов. Можно пропустить и создать актора позже в настройках.';

  @override
  String get firstRunCreate => 'Создать и начать общение';

  @override
  String get firstRunCreating => 'Создаём актора…';

  @override
  String get firstRunSkip => 'Пропустить';

  @override
  String firstRunCreateFailed(String error) {
    return 'Не удалось создать актора: $error';
  }

  @override
  String firstRunGreeting(String name) {
    return 'Привет — я $name, твой первый актор. Я живу в мире этого рабочего пространства: напиши мне здесь, и я отвечу. Имя, персону и мозг можно изменить в любой момент в настройках.';
  }

  @override
  String get settingsWorldInspector => 'Инспектор мира';

  @override
  String get newTabPageTitle => 'Новая вкладка';

  @override
  String get newTabHintConversations =>
      'Поверхность мира — каналы и личные переписки.';

  @override
  String get newTabHintBrowser => 'Файлы рабочего пространства и веб.';

  @override
  String get newTabHintInspector => 'Наблюдение за мирами и работой актёров.';

  @override
  String get newTabHintFilesystem =>
      'Дерево папок и файлы рабочего пространства.';

  @override
  String get newTabHintPeople =>
      'Акторы мира: присутствие, профили, правка на месте.';

  @override
  String get viewFilesystemTitle => 'Файлы';

  @override
  String get viewPinTooltip => 'Закрепить вид';

  @override
  String get viewUnpinTooltip => 'Открепить вид';

  @override
  String get viewDockRestoreTooltip => 'Показать закреплённые виды';

  @override
  String get railActors => 'Актёры';

  @override
  String get railAutomations => 'Автоматизации';

  @override
  String get railChannels => 'Каналы';

  @override
  String get railRowMiniwindow => 'Открыть в мини-окне';

  @override
  String get railDirect => 'ЛИЧНЫЕ';

  @override
  String get railProjects => 'ПРОЕКТЫ';

  @override
  String get railWorkspaces => 'Рабочие области';

  @override
  String get railWorkspaceEmptyTree => 'Здесь появится дерево файлов.';

  @override
  String get railSearchHint => 'Поиск актёров, каналов, рабочих областей…';

  @override
  String get railAddTooltip => 'Новое';

  @override
  String get railNoMatches => 'Ничего не найдено.';

  @override
  String get roomsSectionDms => 'Личные сообщения';

  @override
  String get roomsSectionRooms => 'Комнаты';

  @override
  String get roomsRenameChannelTitle => 'Переименовать канал';

  @override
  String get roomsRenameAction => 'Переименовать';

  @override
  String get roomsCloseChannel => 'Закрыть канал';

  @override
  String get worldChatSelectFromRail => 'Выберите разговор на панели слева.';

  @override
  String get contextTopic => 'ТЕМА';

  @override
  String get contextParticipants => 'УЧАСТНИКИ';

  @override
  String get contextMembers => 'Участники';

  @override
  String get contextShowTooltip => 'Показать контекст';

  @override
  String get contextHideTooltip => 'Скрыть контекст';

  @override
  String get contextTabPeople => 'Люди';

  @override
  String get contextTabTerminal => 'Терминал';

  @override
  String get contextTabThreads => 'Треды';

  @override
  String get contextFilesEmpty => 'Здесь появятся файлы рабочей области.';

  @override
  String get contextTerminalEmpty => 'Здесь появится терминал.';

  @override
  String get contextThreadsEmpty => 'Здесь появятся ветки харнесса.';

  @override
  String get contextBackToConversation => 'Вернуться к беседе';

  @override
  String get contextBrain => 'МОЗГ';

  @override
  String get contextSampling => 'СЭМПЛИНГ';

  @override
  String get contextPersona => 'ПЕРСОНА';

  @override
  String get contextNoBrain => 'Мозг не привязан.';

  @override
  String get contextPersonaEmpty =>
      'Персоны нет — синтезируется из имени и роли.';

  @override
  String get actorsEditTooltip => 'Изменить актёра';

  @override
  String get actorsSaveChanges => 'Сохранить изменения';

  @override
  String get actorsDiscardChanges => 'Отменить изменения';

  @override
  String get actorsRevert => 'Вернуть';

  @override
  String get actorsIdentitySection => 'Личность';

  @override
  String get actorInfoDetails => 'Подробности';

  @override
  String get modelsColModel => 'Модель';

  @override
  String get modelsColProvider => 'Провайдер';

  @override
  String get modelsColBrain => 'Мозг';

  @override
  String get modelsColState => 'Состояние';

  @override
  String get actorsPersonaLabel => 'Промпт персоны';

  @override
  String get actorsPersonaHint =>
      'Отправляется дословно как системный промпт, когда актёр говорит; пусто — синтезируется из имени и роли.';

  @override
  String get actorsTemperatureLabel => 'Температура';

  @override
  String get actorsRepetitionLabel => 'Штраф за повторение';

  @override
  String get actorsSamplingHint =>
      'Параметры сэмплинга для локальных мозгов; пусто — значения по умолчанию.';

  @override
  String get workspacesFilesEmpty =>
      'Рабочих областей пока нет — добавьте из панели.';

  @override
  String get workspacesFilesNoFolders =>
      'Папок пока нет — добавьте папки в эту рабочую область.';

  @override
  String get viewBoardsTitle => 'Доски';

  @override
  String get newTabHintBoards => 'Планы, доски и декомпозиция.';

  @override
  String get boardsTitle => 'Планы';

  @override
  String boardsAddCardHint(Object column) {
    return 'добавить в «$column»…';
  }

  @override
  String get boardsAddStepHint => 'добавить шаг…';

  @override
  String boardsMoveTooltip(Object column) {
    return 'переместить в «$column»';
  }

  @override
  String get boardsSettleTooltip => 'отметить готовым';

  @override
  String get boardsDecomposeTooltip => 'добавить шаг';

  @override
  String get boardsCoordinationTitle => 'координация';

  @override
  String get boardsWorkspaceAll => 'все рабочие пространства';

  @override
  String get boardsAttentionToggle => 'внимание';

  @override
  String get boardsCancelRequested => 'отмена запрошена';

  @override
  String get boardsDelegateTooltip => 'делегировать как задачу realm';

  @override
  String get boardsNoTasks =>
      'задач realm пока нет — делегируйте из беседы или сессии агента';

  @override
  String get boardsNoWorld => 'журнал realm не открыт — координация недоступна';

  @override
  String get unknownSurfaceTitle => 'Неизвестная поверхность';

  @override
  String get railViews => 'Представления';

  @override
  String get railViewSwitchTooltip => 'Переключить представление';

  @override
  String get statusEdgeWorldLive => 'Агенты готовы';

  @override
  String get statusEdgeWorldLiveStale => 'Агенты готовы · требуется обновление';

  @override
  String get statusEdgeWorldDown => 'Агенты выключены';

  @override
  String get statusEdgeWorldArming => 'Запуск агентов…';

  @override
  String statusEdgeArmFailed(Object reason) {
    return 'Не удалось запустить агентов · $reason';
  }

  @override
  String get statusEdgeArm => 'Включить';

  @override
  String get statusEdgeNoPalette => 'палитра не объявлена';

  @override
  String get statusEdgePaletteRefused => 'палитра отклонена';

  @override
  String statusEdgePrimary(Object rung) {
    return 'основная $rung';
  }

  @override
  String statusEdgeVia(Object rung) {
    return 'через $rung';
  }

  @override
  String get statusEdgeMeshOff => 'mesh выкл';

  @override
  String get statusEdgeMeshMain => 'mesh: главный';

  @override
  String get statusEdgeMeshJoined => 'mesh: подключён';

  @override
  String get statusEdgeMeshJoining => 'mesh: подключение';

  @override
  String statusEdgeAttention(Object count) {
    return 'внимание: $count';
  }

  @override
  String statusEdgeAttentionWaiting(Object permissions, Object running) {
    return 'внимание: $permissions разрешений, $running в работе';
  }

  @override
  String get edgeArmWorld => 'Включить агентов';

  @override
  String get edgeArming => 'Запуск…';

  @override
  String get edgeStopWorld => 'Остановить';

  @override
  String get edgeRestartWorld => 'Перезапустить';

  @override
  String get inboxPermissions => 'Разрешения';

  @override
  String get inboxRunning => 'В очереди и в работе';

  @override
  String get inboxVerdicts => 'Последние вердикты';

  @override
  String get inboxThreads => 'Недавние треды';

  @override
  String get inboxEmpty => 'Ничего не требует внимания';

  @override
  String get inboxDeny => 'Отклонить';

  @override
  String get inboxAllow => 'Разрешить';

  @override
  String get inboxWorldDown =>
      'Агенты выключены. Включите их, когда захотите делегировать работу.';

  @override
  String get inboxWorldArming => 'Запуск агентов…';

  @override
  String get inboxWorldArmFailed => 'Не удалось запустить агентов';

  @override
  String get viewModelsTitle => 'Модели';

  @override
  String get viewLensTitle => 'Линза';

  @override
  String get modelsNoPalette => 'Для этого мира не объявлено ни одной модели';

  @override
  String get modelsLocalCatalog => 'Локальные модели';

  @override
  String get modelsLadderAdd => 'Добавить модель';

  @override
  String get modelsLadderRemove => 'Убрать из моделей';

  @override
  String get modelsLadderAddTitle => 'Добавить модель в порядок';

  @override
  String get modelsLadderProvider => 'провайдер';

  @override
  String get modelsLadderModel => 'id модели';

  @override
  String get modelsPolicySection => 'Модели';

  @override
  String get modelsPolicyHint =>
      'Перебор сверху вниз — когда одна недоступна или зависла, вступает следующая.';

  @override
  String get modelsPolicyFirst => 'думает первым';

  @override
  String modelsPolicyFallback(String model) {
    return 'если $model недоступен или застрял';
  }

  @override
  String get modelsSystemLanes => 'Системные каналы';

  @override
  String get modelsSystemLanesHint =>
      'Собственные быстрые решения мира — не трогайте их';

  @override
  String modelsActorsMore(int count) {
    return '+$count ещё';
  }

  @override
  String modelsEscalatedTo(String model) {
    return 'застрял → попробовали $model';
  }

  @override
  String get modelsDaemonLive => 'Локальный помощник работает';

  @override
  String get modelsDaemonDown => 'Локальный помощник остановлен';

  @override
  String get modelsExecutorLive => 'исполнитель активен';

  @override
  String get modelsExecutorIdle => 'исполнитель не запущен';

  @override
  String get modelsTelemetry => 'Недавние отправки';

  @override
  String get commandPaletteHint => 'Поиск: виды, люди, действия…';

  @override
  String get commandPaletteViews => 'Виды';

  @override
  String get commandPalettePeople => 'Люди';

  @override
  String get commandPaletteChannels => 'Каналы';

  @override
  String get commandPaletteActions => 'Действия';

  @override
  String get viewDocumentsTitle => 'Документы';

  @override
  String get documentsNewAgentDoc => 'Новый агент-док';

  @override
  String get documentsNewCodeFile => 'Новый файл кода';

  @override
  String get documentsEmpty =>
      'Документов пока нет — создайте первый агент-док';

  @override
  String get documentsMissing => 'Этого документа нет в загруженном списке';

  @override
  String get threadsWorld => 'Треды мира';

  @override
  String get threadsSessions => 'Работа актёров';

  @override
  String get threadsEmpty =>
      'Тредов пока нет — их начинают актёры и каналы в rail';

  @override
  String get boardsMeshTasks => 'Mesh-задачи';

  @override
  String get actionLandingInbox => 'Входящий обзор';

  @override
  String get newTabSectionOpen => 'Открыть';

  @override
  String get newTabSectionRooms => 'Комнаты';

  @override
  String get newTabSectionInstances => 'Новый экземпляр';

  @override
  String get newTabSectionCreate => 'Создать';

  @override
  String get newTabSectionRunway =>
      'Форматы на подходе — станут вкладками, когда формат появится';

  @override
  String get newTabBrowserInstance => 'Браузер · новое окно';

  @override
  String get newTabRunwayImage => 'редактор изображений · генерация';

  @override
  String get newTabRunwayVideo => 'видео · таймлайн генерации';

  @override
  String get newTabRunwayAudio => 'аудио · мультитрек';

  @override
  String get stripBack => 'Назад';

  @override
  String get stripForward => 'Вперёд';

  @override
  String get stripSplit => 'Разделить — две вкладки сразу';

  @override
  String get stripFold => 'Свернуть разбиение — к одной панели';

  @override
  String get worldChatActorCard => 'Карточка актора';

  @override
  String get worldChatScopeArm => 'Привязать к рабочей области';

  @override
  String get worldChatScopeDismiss => 'Снять привязку к рабочей области';

  @override
  String get worldChatScopePickTitle => 'Отправить задание в рабочую область';

  @override
  String get worldChatScopeEmpty =>
      'Проектов пока нет — сначала добавьте папку рабочей области или выдайте доступ.';

  @override
  String get worldChatWorkOrderHint => 'Напишите задание…';

  @override
  String worldChatWorkThreadOpened(String name) {
    return 'Рабочий тред открыт · $name';
  }

  @override
  String worldChatWorkOrderSent(String name) {
    return 'Задание отправлено · $name';
  }

  @override
  String get worldChatWorkThreadKind => 'рабочий тред';

  @override
  String get worldChatGrantNeeded => 'Нужен доступ к проекту';

  @override
  String get worldChatWorkOrderRefused => 'Задание отклонено';

  @override
  String get worldChatGrantAction => 'Выдать доступ';

  @override
  String get worldChatGrantGranting => 'Выдача…';

  @override
  String get contextProjectAccess => 'ДОСТУП К ПРОЕКТАМ';

  @override
  String get contextNoProjectGrants => 'Нет выданных проектов.';

  @override
  String get contextRequestAccess => 'Запросить доступ…';

  @override
  String get contextRequestAccessTitle => 'Запрос доступа к проекту';

  @override
  String get contextAccessRequested => 'Запрос записан — ожидает одобрения.';

  @override
  String get contextPendingAccess => 'ОЖИДАЮЩИЕ ЗАПРОСЫ';

  @override
  String get contextApprove => 'Одобрить';

  @override
  String get roomsExplainDms =>
      'Личные сообщения — приватные ветки с одним актёром';

  @override
  String get roomsExplainChannels =>
      'Каналы — именованные групповые комнаты с общей историей';

  @override
  String get roomsExplainRooms =>
      'Комнаты — наблюдаемые ветки актёров; присоединяйтесь, обращаясь к ним';

  @override
  String get roomsKindChannel => 'Канал';

  @override
  String get roomsKindRoom => 'Комната';

  @override
  String get roomsSetIconAction => 'Сменить значок…';

  @override
  String get roomsSetIconTitle => 'Сменить значок канала';

  @override
  String get roomsIconClear => 'Сбросить значок';

  @override
  String get roomsIconCustomLabel => 'Или один символ / эмодзи';

  @override
  String get worldChatAttach => 'Прикрепить или упомянуть';

  @override
  String get worldChatAttachSearchHint =>
      'Поиск людей, каналов, комнат, документов…';

  @override
  String get worldChatAttachWorkOrder => 'Рабочее задание…';

  @override
  String get worldChatAttachPlugins => 'Плагины';

  @override
  String get worldChatAttachMcpServers => 'Серверы MCP';

  @override
  String get worldChatAttachNoneYet => 'пока нет';

  @override
  String get worldChatRemoveAttachment => 'Убрать вложение';

  @override
  String get worldChatNoMatches => 'Нет совпадений';

  @override
  String get worldChatThreadsToggle => 'Ветки';

  @override
  String get worldChatThreadsGroup => 'Ветки';

  @override
  String get worldChatRoomsGroup => 'Комнаты';

  @override
  String get worldChatThreadsEmpty => 'Веток пока нет.';

  @override
  String get worldChatSessionKindMark => 'сессия';

  @override
  String get worldChatPermsTooltip => 'Разрешения';

  @override
  String get worldChatPermsTitle => 'Разрешения канала';

  @override
  String get worldChatMembersTooltip => 'Участники';

  @override
  String get worldChatInfoTooltip => 'О канале';

  @override
  String get worldChatMembersAdd => 'Добавить людей';

  @override
  String worldChatMembersAddTitle(String channel) {
    return 'Добавить в $channel';
  }

  @override
  String get worldChatMembersSearchHint => 'Фильтр людей';

  @override
  String worldChatMembersAddSelected(int count) {
    return 'Добавить: $count';
  }

  @override
  String worldChatMembersAddCount(int count, String channel) {
    return 'Добавлено в $channel: $count';
  }

  @override
  String get worldChatMembersNoCandidates => 'Все уже в этом канале';

  @override
  String get worldChatMemberRemoveTooltip => 'Удалить из канала';

  @override
  String worldChatMemberRemoveTitle(String name, String channel) {
    return 'Удалить $name из $channel?';
  }

  @override
  String worldChatMemberRemoveMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сообщения',
      many: '$count сообщений',
      few: '$count сообщения',
      one: '$count сообщение',
    );
    return '$_temp0';
  }

  @override
  String worldChatMemberRemoveTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count выполняющиеся задачи',
      many: '$count выполняющихся задач',
      few: '$count выполняющиеся задачи',
      one: '$count выполняющаяся задача',
    );
    return '$_temp0';
  }

  @override
  String get worldChatMemberRemoveNoTasks => 'нет выполняющихся';

  @override
  String get worldChatMemberRemoveNote =>
      'Они перестанут получать сообщения этого канала. Выполняющиеся задачи durable в world и остаются у актора.';

  @override
  String worldChatMemberRemoved(String name, String channel) {
    return '$name удалён из $channel';
  }

  @override
  String get roomsMenuMembers => 'Добавить участников…';

  @override
  String get worldChatChangeIcon => 'Сменить значок';

  @override
  String get worldChatIconViaColumn =>
      'Значок канала меняется в меню колонки комнат (Wave D).';

  @override
  String get worldChatBeatEdit => 'Изменить';

  @override
  String get worldChatBeatNewThread => 'Новая ветка';

  @override
  String get worldChatBeatDelete => 'Удалить';

  @override
  String get worldChatBeatMenu => 'Действия с сообщением';

  @override
  String get worldChatEditGap =>
      'Биты в журнале только добавляются; глагол редактирования принадлежит harness и пока не предоставлен.';

  @override
  String get worldChatDeleteGap =>
      'Журнал доступен только для добавления; глагол удаления принадлежит harness и пока не предоставлен.';

  @override
  String get worldChatThreadKind => 'Ветка';

  @override
  String get stripOverflowHint => 'Скрытые вкладки — открыть список';

  @override
  String get stripCloseAllTabs => 'Закрыть все вкладки';

  @override
  String get resizePaneHint => 'Потяните, чтобы изменить ширину панелей';

  @override
  String get resizeRoomsHint => 'Потяните, чтобы изменить ширину списка комнат';

  @override
  String get modelsProviders => 'Провайдеры';

  @override
  String get modelsNoProviders => 'провайдеры не объявлены';

  @override
  String get modelsCountSuffix => 'моделей';

  @override
  String get modelsContextTier => 'контекст';

  @override
  String get modelsNoModels => 'модели не объявлены';

  @override
  String get modelsAddProvider => 'Добавить провайдера';

  @override
  String get modelsEditProvider => 'Изменить провайдера';

  @override
  String get modelsAddModel => 'Добавить модель';

  @override
  String get modelsEditAction => 'изменить';

  @override
  String get modelsRemoveAction => 'удалить';

  @override
  String get modelsConfirm => 'Подтвердить';

  @override
  String get modelsCancel => 'Отмена';

  @override
  String get modelsPropose => 'Предложить';

  @override
  String get modelsApply => 'Применить';

  @override
  String get modelsUnsavedChanges => 'несохранённые изменения';

  @override
  String get modelsInSync => 'синхронизировано с активной палитрой';

  @override
  String get modelsRestartRequired => 'требуется перезапуск';

  @override
  String get modelsTransportLabel => 'транспорт';

  @override
  String get modelsProviderIdHint => 'id провайдера';

  @override
  String get modelsModelIdHint => 'id модели';

  @override
  String get modelsBaseUrlHint => 'base_url (https или http loopback)';

  @override
  String get modelsCredentialEnvHint =>
      'credential_env (ИМЯ переменной окружения)';

  @override
  String get modelsRefusalEmptyId => 'id не может быть пустым';

  @override
  String get modelsRefusalDuplicateProvider =>
      'провайдер с таким id уже существует';

  @override
  String get modelsRefusalDuplicateModel => 'провайдер уже объявляет модель';

  @override
  String get modelsRefusalIdImmutable =>
      'id провайдера неизменяем — на него ссылается каст:';

  @override
  String get modelsRefusalProviderInUse =>
      'нельзя удалить провайдера — на него ссылается каст:';

  @override
  String get modelsRefusalModelInUse =>
      'нельзя удалить модель — на неё ссылается каст:';

  @override
  String get modelsRefusalNoSeat =>
      'seat realm не готов — он нужен глаголам палитры';

  @override
  String get modelsJsonToggle => 'JSON';

  @override
  String get modelsJsonInvalid =>
      'невалидный JSON — кандидат сохраняет последнюю валидную форму';

  @override
  String get modelsBuiltinLaneLocal =>
      'встроенная локальная дорожка MLX (на устройстве)';

  @override
  String get modelsBuiltinLaneDecision =>
      'локальная дорожка решений — обслуживается sidecar laya-serve и её загруженной моделью';

  @override
  String get modelsBuiltinLaneAfm =>
      'встроенная дорожка Apple Foundation (на устройстве, специфична для Apple)';

  @override
  String get modelsBuiltinLaneOpenRouter =>
      'встроенная дорожка OpenRouter (внешний хостинг)';

  @override
  String get modelsBuiltinLaneUnknown =>
      'встроенная дорожка (composition root)';

  @override
  String get modelsReasoningNoLane =>
      'нет дорожки reasoning - транспорт не объявляет уровни effort (объявление будет отклонено как reasoning_effort_unsupported) ·';

  @override
  String get actorsMessage => 'Написать';

  @override
  String get actorsRemove => 'Удалить актёра';

  @override
  String get actorsRemoveConfirm =>
      'Отозвать durable-строку и удалить профиль ростера:';

  @override
  String get actorsNewActor => 'Новый актёр';

  @override
  String get actorsCreate => 'Создать';

  @override
  String get actorsAvatar => 'Аватар';

  @override
  String get actorsAvatarHint => 'эмодзи или символ';

  @override
  String get actorsAvatarClear => 'Очистить';

  @override
  String get actorsReasoning => 'уровень reasoning';

  @override
  String get actorsReasoningNoLane =>
      'дорожка этого brain не объявляет уровни effort';

  @override
  String get actorsReasoningDaemonNote =>
      'in-app dispatch учитывает этот уровень; daemon читает reasoning по модели, пока не реализован запрос harness';

  @override
  String get actorsYourProfile => 'Твой профиль';

  @override
  String get actorsYou => 'ты';

  @override
  String get actorsHumanNameAutomatic =>
      'Имя берётся из учётной записи этого устройства.';

  @override
  String get inboxQueuedReason =>
      'в очереди — агенты выключены; включите их, и исполнитель запустится по требованию';

  @override
  String get inboxTaskDetail => 'Детали задачи';

  @override
  String get inboxTaskCancel => 'Отменить задачу';

  @override
  String get inboxTaskEvents => 'control-события';

  @override
  String get inboxTaskNoEvents => 'control-событий пока нет';

  @override
  String get actorsRetiredNote => 'отозван - durable-строка сохраняет историю:';

  @override
  String get actorsRetiredMark => 'отозван';

  @override
  String get actorsRetiredSection => 'Отозванные';

  @override
  String get actorsRevive => 'Вернуть';

  @override
  String get actorsImageSpend => 'Расход изображений';

  @override
  String get modelsClassRemote => 'Удалённые провайдеры';

  @override
  String get modelsClassRemoteEmpty => 'нет объявленных удалённых провайдеров';

  @override
  String get modelsClassLocalServer => 'Локальный сервер (loopback)';

  @override
  String get modelsClassLocalServerEmpty =>
      'локальный сервер не подключён - дорожка класса ollama объявляется как openai_compatible провайдер с loopback base_url';

  @override
  String get modelsClassSubscription => 'Прямая подписка';

  @override
  String get modelsClassSubscriptionAbsent =>
      'прямой дорожки qwen сегодня нет. Grok — subscription-дорожка, и она закрыта, пока xAI не выдаст Last Answer client id.';

  @override
  String get modelsClassAcp => 'ACP';

  @override
  String get modelsClassAcpEmpty => 'На этом устройстве не найден агент ACP.';

  @override
  String get modelsClassUnclassified => 'Неклассифицированные дорожки';

  @override
  String get modelsSettingsAdd => 'добавить';

  @override
  String get modelsSettingsFreeKey => 'свободный ключ';

  @override
  String get modelsSettingsUnconsumed => 'не потребляется';

  @override
  String get modelsSettingsRemove => 'убрать настройку';

  @override
  String get modelsChatGptPlan => 'план ChatGPT';

  @override
  String get modelsChatGptSignedOut =>
      'выход выполнен - войдите через панель runtime agent-doc';

  @override
  String get modelsGrokPlan => 'план Grok';

  @override
  String get modelsGrokSignedOut =>
      'выход выполнен - войдите через панель runtime agent-doc';

  @override
  String get modelsGrokAwaitingRegistration =>
      'ожидает регистрации client id у xAI';

  @override
  String get modelsLocalDiskDownloaded => 'Скачана';

  @override
  String get modelsLocalDiskNot => 'Не скачана';

  @override
  String get modelsLocalMemLoaded => 'Загружена';

  @override
  String get modelsLocalMemUnloaded => 'Выгружена';

  @override
  String get modelsLocalDownload => 'Скачать';

  @override
  String get modelsLocalLoad => 'Загрузить';

  @override
  String get modelsLocalUnload => 'Выгрузить';

  @override
  String get modelsLocalDelete => 'Удалить';

  @override
  String get modelsLocalConsentTitle => 'Скачать локальную модель?';

  @override
  String modelsLocalConsentBody(String label, String size) {
    return 'Модель $label (примерно $size) будет скачана из сети в локальный кэш моделей. Runtime никогда не скачивает модели сам.';
  }

  @override
  String get modelsLocalConsentConfirm => 'Скачать';

  @override
  String get modelsLocalDeleteTitle => 'Удалить локальную модель?';

  @override
  String modelsLocalDeleteBody(String label) {
    return 'Скачанные файлы модели $label будут удалены из локального кэша моделей. Удалить можно только модели, установленные менеджером.';
  }

  @override
  String get modelsLocalDeleteRefused =>
      'удаление отклонено - эта модель установлена не менеджером';

  @override
  String get modelsLocalPhaseChecking => 'проверка';

  @override
  String get modelsLocalPhaseDownloading => 'скачивание';

  @override
  String get modelsLocalPhaseLoading => 'загрузка';

  @override
  String get modelsLocalPhaseReady => 'готова';

  @override
  String get modelsLocalPhaseFailed => 'ошибка';

  @override
  String get modelsBudgetUsed => 'занято';

  @override
  String get modelsBudgetCached => 'освобождаемый кэш';

  @override
  String get modelsBudgetFree => 'свободно';

  @override
  String modelsBudgetPolicy(String floor, String available) {
    return 'порог давления загрузок $floor — доступно для локальных загрузок $available';
  }

  @override
  String get modelsBudgetUnknown =>
      'данные о памяти недоступны — load gate работает без датчика';

  @override
  String get modelsBudgetTotalUnknown =>
      'общий объём памяти неизвестен — шкала по доступной памяти';

  @override
  String modelsBudgetNothingFits(String size, String label) {
    return 'ни одна скачанная модель не помещается в доступную память — освободите $size, чтобы запустить $label';
  }

  @override
  String modelsLocalFitReason(String size) {
    return 'не хватает $size — выгрузите модель или освободите память';
  }

  @override
  String modelsLocalFitPressure(String swap, String compressor) {
    return 'система под давлением — $swap вытеснено в swap, $compressor держит компрессор';
  }

  @override
  String get modelsLocalLoadAnywayTitle => 'Всё равно загрузить?';

  @override
  String modelsLocalLoadAnywayBody(
    String label,
    String required,
    String reserve,
    String available,
    String missing,
  ) {
    return 'Для $label требуется $required доступной памяти, и после загрузки должен сохраниться порог давления $reserve — сейчас доступно только $available, не хватает $missing. Загрузка всё равно может вытеснить память в swap.';
  }

  @override
  String get modelsLocalLoadAnywayConfirm => 'Всё равно загрузить';

  @override
  String get modelsLocalGenerating => 'генерация…';

  @override
  String modelsLocalTokPerSec(String speed) {
    return '≈$speed ток/с';
  }

  @override
  String get modelsLocalDetails => 'Подробнее';

  @override
  String get modelsLocalDetailsDisk => 'диск';

  @override
  String get modelsLocalDetailsMemory => 'память';

  @override
  String get modelsLocalDetailsSidecar =>
      'обслуживается сайдкаром laya-serve — без резидентности в приложении';

  @override
  String get modelsLocalDetailsSizeOnDisk => 'размер на диске';

  @override
  String get modelsLocalDetailsPath => 'путь снапшота';

  @override
  String get modelsLocalDetailsLastGeneration => 'последняя генерация';

  @override
  String get modelsLocalDetailsLastError => 'последняя ошибка';

  @override
  String get modelsLocalDetailsUsedBy => 'используется';

  @override
  String get modelsBudgetSwap => 'выгружено на диск (swap)';

  @override
  String get modelsBudgetSwapNote =>
      'система активно использует swap — загрузка модели усилит давление на память';

  @override
  String get modelsConfigRootEdit => 'корень конфигурации…';

  @override
  String get modelsConfigRootTitle => 'корень конфигурации ecsai';

  @override
  String get modelsConfigRootHint =>
      'Откуда читается .xsoulspace/config.json. Пусто = корень realm демона, иначе глобальный ~/.xsoulspace. Last Answer не должен зависеть от development-Checkout.';

  @override
  String get modelsConfigRootSave => 'Сохранить';

  @override
  String get modelsBuiltinsNoLifecycle => 'всегда активна';

  @override
  String get modelsEditModel => 'Изменить модель';

  @override
  String get modelsMoveUp => 'поднять по лестнице эскалации';

  @override
  String get modelsMoveDown => 'опустить по лестнице эскалации';

  @override
  String get modelsSessionPrefix => 'сессия:';

  @override
  String get modelsSessionClear => 'очистить';

  @override
  String get modelsRestartPending =>
      'палитра применена — daemon подхватит её после перезапуска';

  @override
  String get modelsRestartNow => 'Перезапустить сейчас';

  @override
  String get modelsUnbound => 'непривязанные актёры';

  @override
  String get modelsRefusalBadNumber =>
      'не число — поле сохраняет последнее значение';

  @override
  String get attachImage => 'Добавить изображение';

  @override
  String get takePhoto => 'Сделать фото';

  @override
  String get chooseImage => 'Выбрать изображение';

  @override
  String get generateImage => 'Сгенерировать изображение';

  @override
  String get editImage => 'Редактировать изображение';

  @override
  String get captionImage => 'Подпись';

  @override
  String get altTextHint => 'Опишите изображение (alt-текст)';

  @override
  String get removeImage => 'Удалить изображение';

  @override
  String get imageAddedToNote => 'Изображение добавлено';

  @override
  String get imageGenerationPrompt => 'Опишите изображение для генерации…';

  @override
  String get imageGenerationFailed => 'Не удалось создать изображение';

  @override
  String get imageEditFailed => 'Не удалось изменить';

  @override
  String get generatingImage => 'Генерация…';

  @override
  String get annotateImage => 'Аннотировать';

  @override
  String get saveImageCopy => 'Сохранить копию';

  @override
  String get rotateImage => 'Повернуть';

  @override
  String get cropSquare => 'Обрезать в квадрат';

  @override
  String get selectionCut => 'Вырезать';

  @override
  String get selectionCopy => 'Копировать';

  @override
  String get selectionPaste => 'Вставить';

  @override
  String get selectionSelectAll => 'Выбрать всё';

  @override
  String get worldChatPermsAccess => 'Доступ';

  @override
  String get worldChatPermsRead => 'Чтение';

  @override
  String get worldChatPermsSay => 'Письмо';

  @override
  String get worldChatPermsManage => 'Управление';

  @override
  String get worldChatPermsScope => 'Рабочая область';

  @override
  String get worldChatPermsScopeNone => 'нет';

  @override
  String get worldChatPermsScopeClear => 'Убрать';

  @override
  String get worldChatPermsScopeBind => 'Привязать…';

  @override
  String get worldChatPermsGrant => 'Выдать…';

  @override
  String get worldChatPermsRevoke => 'Отозвать';

  @override
  String get worldChatPermsKind => 'Тип';

  @override
  String get worldChatPermsRoot => 'Корень';

  @override
  String get worldChatPermsSubpath => 'Подпуть';

  @override
  String get worldChatPermsCaps => 'Права';

  @override
  String get worldChatPermsApply => 'Применить';

  @override
  String get worldChatPermsRootRequired => 'укажите корень';

  @override
  String get viewActorsTitle => 'Актёры';

  @override
  String get actorsSearchHint => 'Поиск актёров…';

  @override
  String get actorsSearchEmpty => 'Актёры не найдены';

  @override
  String get actorsShowRetired => 'Показать отозванных';

  @override
  String get actorsHideRetired => 'Скрыть отозванных';

  @override
  String get actorsStatusWorking => 'работает';

  @override
  String get actorsStatusIdle => 'простаивает';

  @override
  String get actorsStatusFailed => 'сбой';

  @override
  String get roomsFilterHint => 'Фильтр';

  @override
  String get actorInfoNowSection => 'Сейчас';

  @override
  String get viewWorkTitle => 'Работа';

  @override
  String get workEmpty =>
      'Пока нет рабочих элементов. Создайте идею, цель или задачу.';

  @override
  String get workNewItem => 'Новый элемент';

  @override
  String get workFilterOpen => 'Открытые';

  @override
  String get workFilterAll => 'Все';

  @override
  String get workKindIdea => 'Идея';

  @override
  String get workKindGoal => 'Цель';

  @override
  String get workKindTask => 'Задача';

  @override
  String get workSectionItems => 'Рабочие элементы';

  @override
  String get workSectionQueue => 'Очередь';

  @override
  String get workSectionPlans => 'Планы';

  @override
  String workHealth(Object running, Object queued, Object waiting) {
    return '$running выполняется · $queued в очереди · $waiting ждут вас';
  }

  @override
  String statusEdgeQueue(Object running, Object queued, Object waiting) {
    return '$running идёт · $queued в очереди · $waiting ваши';
  }

  @override
  String get workNewTitle => 'Заголовок (одна строка, необязательно)';

  @override
  String get workNewBody => 'В чём работа?';

  @override
  String get workNewDefinition => 'Критерий готовности (необязательно)';

  @override
  String get workNewCreate => 'Создать';

  @override
  String get workNewDelegate => 'Делегировать';

  @override
  String get workNewDelegateHint =>
      'Или делегируйте: актор выполнит это под резидентным демоном.';

  @override
  String get workItemPost => 'Отправить';

  @override
  String get workItemGuide => 'Направить';

  @override
  String get workItemContributeHint => 'Добавить вклад: может любой читатель.';

  @override
  String get workItemStatus => 'Задать статус';

  @override
  String get workItemStatusReason => 'Причина (необязательно)';

  @override
  String get workItemAccept => 'Принять';

  @override
  String get workItemReject => 'Отклонить';

  @override
  String get workItemVerdictNote => 'Заметка ревью (необязательно)';

  @override
  String get workItemCancel => 'Отменить работу';

  @override
  String get workItemRetry => 'Запустить снова';

  @override
  String get workItemConfirmEffect => 'Подтвердить эффект';

  @override
  String get workItemDiscardRetry => 'Отбросить и повторить';

  @override
  String get workItemAttempts => 'Попытки';

  @override
  String get workItemConversation => 'Беседа';

  @override
  String get workItemNoBeats => 'Пока нет тактов.';

  @override
  String get workItemLinks => 'Связи';

  @override
  String get workItemNotRunning => 'Не выполняется';

  @override
  String get workItemBlockedOn => 'заблокировано на';

  @override
  String get workItemSupersededBy => 'заменено на';

  @override
  String get workItemParent => 'родитель';

  @override
  String get workItemChildren => 'дети';

  @override
  String get workItemSuccessor => 'Id элемента-преемника (для superseded)';

  @override
  String get workItemGuideHint =>
      'Направить исполняющих акторов: канал создателя.';

  @override
  String get workFilterNeedsMe => 'Нужно мне';

  @override
  String get workColumnOpen => 'Открыто';

  @override
  String get workColumnProgress => 'В работе';

  @override
  String get workColumnBlocked => 'Заблокировано';

  @override
  String get workColumnDone => 'Готово';

  @override
  String get workLegacyRecord => 'запись запуска';

  @override
  String get workNewTrackOnly => 'Только отслеживать — не запускать';

  @override
  String get workNewTrackHint =>
      'Только отслеживается: ни один актёр не выполнит эту задачу.';

  @override
  String get workNewRunHint =>
      'Актёр выполнит эту задачу под резидентным демоном.';

  @override
  String get statusEdgeWork => 'работа';

  @override
  String get agentsConsentTitle => 'Включить агентов?';

  @override
  String get agentsConsentBody =>
      'Локальный помощник может читать и изменять разрешённые вами файлы. Он запускается только после вашего согласия.';

  @override
  String get agentsConsentAllow => 'Включить';

  @override
  String get agentsConsentNotNow => 'Не сейчас';

  @override
  String get agentsModeTitle => 'Запуск агентов';

  @override
  String get agentsModeWhenNeeded => 'По необходимости';

  @override
  String get agentsModeAlways => 'Всегда включены';

  @override
  String get agentsModeOff => 'Выключены';

  @override
  String get agentsUnavailableHere => 'Агенты здесь недоступны';

  @override
  String get agentsLocalHelper => 'Локальный помощник';

  @override
  String get worldObsTitle => 'Наблюдение за миром';

  @override
  String get worldObsDaemon => 'Демон';

  @override
  String get worldObsExecutor => 'Исполнитель';

  @override
  String get worldObsArm => 'Подготовка';

  @override
  String get worldObsWork => 'Рабочие элементы';

  @override
  String get worldObsVerdicts => 'Вердикты';

  @override
  String get worldObsNarrations => 'Активность акторов';

  @override
  String get worldObsTelemetry => 'Телеметрия цикла';

  @override
  String get worldObsToolActivity => 'Активность инструментов';

  @override
  String get worldObsEmpty => 'Пока нет данных';

  @override
  String get worldObsOn => 'активно';

  @override
  String get worldObsOff => 'неактивно';
}
