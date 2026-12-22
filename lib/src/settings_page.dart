part of '../main.dart';

class SettingsPage extends StatelessWidget {
  final AppThemeType theme;
  final String userName;
  final ValueChanged<AppThemeType> onThemeChanged;
  final ValueChanged<String> onNameChanged;
  final VoidCallback onMenu;
  final VoidCallback? onDops;
  final VoidCallback? onAiChat;
  const SettingsPage({super.key, required this.theme, required this.userName, required this.onThemeChanged, required this.onNameChanged, required this.onMenu, this.onDops, this.onAiChat});

  Future<void> _openAdmin(BuildContext context) async {
    final account = await showDialog<AdminAccount>(context: context, builder: (_) => const AdminLoginDialog());
    if (account == null || !context.mounted) return;
    await Navigator.push(context, MaterialPageRoute(builder: (_) => AdminPanelPage(account: account)));
  }

  Future<void> _serverAdminLogin(BuildContext context, String baseUrl) async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (_) => const _ServerAdminLoginDialog(),
    );
    if (result == null) return;
    try {
      await SchoolAccountService().signInAsServerAdmin(
        baseUrl, username: result['username']!, password: result['password']!,
      );
      unawaited(desktop_polling.startDesktopNotificationPolling());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Технический вход выполнен.')));
        await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SchoolPortalPage()));
      }
    } catch (error) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.toString().replaceFirst('Exception: ', '')), duration: const Duration(seconds: 6)),
      );
    }
  }

  Future<void> _schoolAccount(BuildContext context) async {
    final service = SchoolAccountService();
    final current = await service.currentUser();
    if (!context.mounted) return;
    if (current != null) {
      final action = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Школьная учётная запись'),
          content: Text('Вход выполнен: ${current['display_name'] ?? current['username'] ?? 'учётная запись'}\nРоль: ${current['role'] ?? 'не указана'}'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, 'close'), child: const Text('Закрыть')),
            OutlinedButton(onPressed: () => Navigator.pop(dialogContext, 'signout'), child: const Text('Выйти')),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, 'portal'),
              child: Text(current['role'] == 'student' ? 'Мои оповещения' : 'Открыть кабинет'),
            ),
          ],
        ),
      );
      if (action == 'signout') {
        try {
          await service.signOut();
          await desktop_polling.stopDesktopNotificationPolling();
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Вы вышли из школьной учётной записи.')));
        } catch (error) {
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Не удалось выйти: ${error.toString().replaceFirst('Exception: ', '')}')));
        }
      } else if (action == 'portal' && context.mounted) {
        if (current['role'] == 'student') {
          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SchoolAnnouncementsPage()));
        } else {
          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SchoolPortalPage()));
        }
      }
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    if (!context.mounted) return;
    final enabled = prefs.getBool('navigator_api_enabled') ?? false;
    final baseUrl = (prefs.getString('navigator_api_url') ?? '').trim();
    if (!enabled || baseUrl.isEmpty) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Сначала настрой адрес API в «Кабинет школы → Сервер».')));
      return;
    }
    final loginMethod = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Вход в Поколение'),
        content: const Text('Выбери школьный вход. Технический вход нужен только администратору для первоначальной настройки или восстановления доступа.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, 'cancel'), child: const Text('Отмена')),
          OutlinedButton(onPressed: () => Navigator.pop(dialogContext, 'admin'), child: const Text('Технический вход')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, 'sso'), child: const Text('Школьный SSO')),
        ],
      ),
    );
    if (!context.mounted || loginMethod == null || loginMethod == 'cancel') return;
    if (loginMethod == 'admin') {
      await _serverAdminLogin(context, baseUrl);
      return;
    }
    try {
      final result = await service.signInWithSchoolAccount(baseUrl);
      final user = Map<String, dynamic>.from(result['user'] as Map);
      unawaited(desktop_polling.startDesktopNotificationPolling());
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Вход выполнен: ${user['display_name'] ?? user['username'] ?? 'учётная запись'}.${result['push_registered'] == true ? ' Уведомления подключены.' : ' Push-уведомления пока не настроены.'}'),
          duration: const Duration(seconds: 5),
        ));
        if (user['role'] == 'student') {
          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SchoolAnnouncementsPage()));
        } else {
          await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SchoolPortalPage()));
        }
      }
    } catch (error) {
      if (context.mounted) {
        final message = error.toString().replaceFirst('Exception: ', '');
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 6)));
      }
    }
  }

  Future<void> _openSchoolCabinet(BuildContext context) async {
    final service = SchoolAccountService();
    final current = await service.currentUser();
    if (!context.mounted) return;
    if (current != null) {
      if (current['role'] == 'student') {
        await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SchoolAnnouncementsPage()));
      } else {
        await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SchoolPortalPage()));
      }
      return;
    }
    await _schoolAccount(context);
  }

  Future<void> _editClass(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    final rawSchoolUser = prefs.getString('school_user_v1');
    if (rawSchoolUser != null) {
      try {
        final account = jsonDecode(rawSchoolUser);
        final classId = (account is Map ? account['class_id'] : null)?.toString().trim() ?? '';
        if (account is Map && account['role'] == 'student' && classId.isNotEmpty) {
          if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Класс поступает из школьной учётной записи. Если он неверный, обратись к школьному администратору.')),
          );
          return;
        }
      } catch (error) { debugPrint('settings_page: ${error.runtimeType}'); }
    }
    await SchoolScheduleCatalog.load();
    if (!context.mounted) return;
    final result = await showDialog<String>(context: context, builder: (_) => const _StudentClassDialog());
    if (!context.mounted || result == null || result.isEmpty) return;
    await prefs.setString('student_class_name', result);
    await prefs.setString('student_class_id', result);
    if (!context.mounted) return;
    await showStudentGroupSelection(context, result);
    // The schedule tab keeps its own copy of class/groups; tell it to reload.
    notifySchoolLocalDataChanged();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Профиль расписания: $result')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: IconButton(onPressed: onMenu, tooltip: 'Меню', icon: const Icon(Icons.menu_rounded)),
          title: const Text('Настройки', style: TextStyle(fontWeight: FontWeight.w900)),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: _SettingsBody(page: this),
          ),
        ),
      );

  Future<void> _editName(BuildContext context) async {
    final result = await showDialog<String>(context: context, builder: (_) => _EditValueDialog(title: 'Изменить имя', label: 'Имя', hint: 'Как к тебе обращаться?', initialValue: userName));
    if (!context.mounted || result == null || result.isEmpty) return;
    onNameChanged(result);
  }
  void _pickTheme(BuildContext context) => showModalBottomSheet<void>(context: context, showDragHandle: true, builder: (sheetContext) => SafeArea(child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 4, 18, 28), children: [const Text('Цветовая тема', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900)), const SizedBox(height: 12), _ThemeTile(title: 'Жёлтая', description: 'Жёлтый → бежевый', colors: AppPalette.yellow, selected: theme == AppThemeType.yellow, onTap: () { onThemeChanged(AppThemeType.yellow); Navigator.pop(sheetContext); }), _ThemeTile(title: 'Бирюзовая', description: 'Насыщенный бирюзовый → светло-зелёный', colors: AppPalette.turquoise, selected: theme == AppThemeType.turquoise, onTap: () { onThemeChanged(AppThemeType.turquoise); Navigator.pop(sheetContext); }), _ThemeTile(title: 'Тёмно-синяя', description: 'Тёмно-синий → синий', colors: AppPalette.darkBlue, selected: theme == AppThemeType.darkBlue, onTap: () { onThemeChanged(AppThemeType.darkBlue); Navigator.pop(sheetContext); }), _ThemeTile(title: 'Фиолетовая', description: 'Фиолетовый → сиреневый', colors: AppPalette.violet, selected: theme == AppThemeType.violet, onTap: () { onThemeChanged(AppThemeType.violet); Navigator.pop(sheetContext); }), _ThemeTile(title: 'Коралловая', description: 'Коралловый → тёплый персиковый', colors: AppPalette.coral, selected: theme == AppThemeType.coral, onTap: () { onThemeChanged(AppThemeType.coral); Navigator.pop(sheetContext); }), _ThemeTile(title: 'Зелёная', description: 'Изумрудный → мятный', colors: AppPalette.green, selected: theme == AppThemeType.green, onTap: () { onThemeChanged(AppThemeType.green); Navigator.pop(sheetContext); })])));
}

class _SettingsEntry {
  const _SettingsEntry(this.section, this.icon, this.title, this.subtitle, this.keywords,
      {this.onTap, this.value, this.onChanged});
  final String section;
  final IconData icon;
  final String title;
  final String subtitle;
  /// Слова, по которым человек может искать этот пункт.
  final String keywords;
  final VoidCallback? onTap;
  final bool? value;
  final ValueChanged<bool>? onChanged;
}

class _SettingsBody extends StatefulWidget {
  const _SettingsBody({required this.page});
  final SettingsPage page;
  @override
  State<_SettingsBody> createState() => _SettingsBodyState();
}

class _SettingsBodyState extends State<_SettingsBody> {
  final _search = TextEditingController();
  String _query = '';
  bool _reminders = true;
  bool _bell = false;

  @override
  void initState() {
    super.initState();
    schoolLocalDataRevision.addListener(_loadSwitches);
    _loadSwitches();
  }

  @override
  void dispose() {
    schoolLocalDataRevision.removeListener(_loadSwitches);
    _search.dispose();
    super.dispose();
  }

  Future<void> _loadSwitches() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _reminders = prefs.getBool(LocalNotificationService.lessonRemindersKey) ?? true;
      _bell = prefs.getBool(LocalNotificationService.bellEnabledKey) ?? false;
    });
  }

  void _notice(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm(String title, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Отмена')),
            FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  void _info(String title, String text) => showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(title),
          content: SingleChildScrollView(child: Text(text)),
          actions: [TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Понятно'))],
        ),
      );

  Future<void> _setReminders(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(LocalNotificationService.lessonRemindersKey, value);
    notifySchoolLocalDataChanged();
  }

  Future<void> _setBell(bool value) async {
    final service = LocalNotificationService();
    if (value) {
      final exact = await service.requestBellPermissions();
      if (exact == null) {
        _notice('Уведомления запрещены. Разреши их в настройках телефона.');
        return;
      }
      if (!exact) _notice('Разреши «Будильники и напоминания», иначе таймер может опаздывать.');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(LocalNotificationService.bellEnabledKey, value);
    notifySchoolLocalDataChanged();
  }

  Future<void> _setLargeText(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(largeTextKey, value);
    largeTextEnabled.value = value;
    if (mounted) setState(() {});
  }

  Future<void> _openFeedback() async {
    final uri = Uri.parse(
      'https://max.ru/join/oX1tfHy-CO1YGebOLQgJ8svElkQvWO3z1VZHzOtywYo',
    );
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened) _notice('Не удалось открыть канал MAX. Проверь подключение к интернету.');
    } catch (_) {
      _notice('Не удалось открыть канал MAX.');
    }
  }

  Future<void> _testNotification() async {
    try {
      await LocalNotificationService().showIncomingNotification(
        title: 'Проверка',
        body: 'Уведомления работают. Нажми, чтобы убрать.',
        scope: NotificationScope.personal,
      );
      _notice('Уведомление отправлено.');
    } catch (error) {
      _notice('Не удалось показать уведомление.');
    }
  }

  Future<void> _groups() async {
    final prefs = await SharedPreferences.getInstance();
    final className = prefs.getString('student_class_name') ?? '';
    if (className.isEmpty) {
      _notice('Сначала выбери класс.');
      return;
    }
    if (!mounted) return;
    await showStudentGroupSelection(context, className);
    notifySchoolLocalDataChanged();
  }

  Future<void> _routeStart() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('map_start_location');
    if (!mounted) return;
    final choice = await showDialog<_StartChoice>(
      context: context,
      builder: (_) => _StartDialog(
        floor: prefs.getInt('map_start_floor') ?? 1,
        id: saved != null && SchoolData.tryRoom(saved) != null ? saved : null,
      ),
    );
    if (choice == null) return;
    await prefs.setInt('map_start_floor', choice.floor);
    if (choice.id == null) {
      await prefs.remove('map_start_location');
    } else {
      await prefs.setString('map_start_location', choice.id!);
    }
    notifySchoolLocalDataChanged();
    _notice('Точка старта сохранена.');
  }

  Future<void> _clearFavorites() async {
    if (!await _confirm('Очистить избранные кабинеты?', 'Очистить')) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('pokolenie_favorite_locations_v1');
    notifySchoolLocalDataChanged();
    _notice('Избранное очищено.');
  }

  Future<void> _clearChats() async {
    if (!await _confirm('Удалить все чаты с помощником?', 'Удалить')) return;
    await AiChatStore.clear();
    _notice('Чаты удалены.');
  }

  List<_SettingsEntry> _entries() {
    final page = widget.page;
    return [
      _SettingsEntry('Профиль', Icons.person_rounded, 'Имя',
          page.userName.isEmpty ? 'Не задано — подставится из профиля ДОП' : page.userName,
          'как меня зовут изменить', onTap: () => page._editName(context)),
      _SettingsEntry('Профиль', Icons.school_rounded, 'Мой класс', 'От класса зависит расписание',
          'параллель сменить расписание', onTap: () => page._editClass(context)),
      _SettingsEntry('Профиль', Icons.groups_rounded, 'Группы по предметам',
          'Например: английский — 1, математика — 2', 'подгруппа английский', onTap: _groups),
      _SettingsEntry('Уведомления', Icons.notifications_active_rounded, 'Напоминать до урока',
          'За 5 минут до начала урока', 'уведомления звонок выключить',
          value: _reminders, onChanged: _setReminders),
      if (LocalNotificationService().supportsBellCountdown)
        _SettingsEntry('Уведомления', Icons.timer_rounded, 'Таймер до перемены',
            'Постоянное уведомление: сколько осталось до звонка', 'шторка отсчет звонок перемена',
            value: _bell, onChanged: _setBell),
      if (page.onDops != null)
        _SettingsEntry('Уведомления', Icons.auto_awesome_rounded, 'Напоминания о ДОПах',
            'Включаются в разделе «ДОПы»', 'кружки секции уведомления', onTap: page.onDops),
      _SettingsEntry('Уведомления', Icons.notification_add_rounded, 'Проверить уведомления',
          'Отправить пробное уведомление', 'не приходят тест звук', onTap: _testNotification),
      _SettingsEntry('Оформление', Icons.palette_rounded, 'Цветовая тема', AppPalette.name(page.theme),
          'темная тема цвет ночной режим фон', onTap: () => page._pickTheme(context)),
      _SettingsEntry('Оформление', Icons.format_size_rounded, 'Крупный текст',
          'Увеличить буквы во всём приложении', 'шрифт размер мелко плохо видно зрение',
          value: largeTextEnabled.value, onChanged: _setLargeText),
      _SettingsEntry('Оформление', Icons.restore_rounded, 'Сбросить тему', 'Вернуть бирюзовую',
          'по умолчанию цвет', onTap: () => page.onThemeChanged(AppThemeType.turquoise)),
      _SettingsEntry('Карта', Icons.my_location_rounded, 'Откуда строить маршрут',
          'Главный вход или твой кабинет', 'точка старта начало навигация', onTap: _routeStart),
      _SettingsEntry('Карта', Icons.star_outline_rounded, 'Очистить избранное',
          'Удалить сохранённые кабинеты', 'избранные места сброс', onTap: _clearFavorites),
      _SettingsEntry('Мои данные', Icons.delete_sweep_rounded, 'Удалить чаты помощника',
          'История разговоров на этом устройстве', 'ии нейросеть очистить память', onTap: _clearChats),
      _SettingsEntry('Мои данные', Icons.lock_outline_rounded, 'Где хранятся мои данные',
          'Конфиденциальность', 'приватность безопасность интернет', onTap: () => _info(
              'Мои данные',
              'Имя, класс, группы, заметки, избранное и чаты с помощником хранятся на этом устройстве. '
              'Помощник не отправляет вопросы в интернет.\n\n'
              'Если ты вошёл в школьную учётную запись, приложение получает расписание, ДОПы и объявления с сервера школы.')),
      _SettingsEntry('Помощь', Icons.help_outline_rounded, 'Как пользоваться',
          'Маршрут, расписание, таймер', 'инструкция вопросы faq помощь не работает', onTap: () => _info(
              'Как пользоваться',
              'Маршрут: открой «Карта», нажми «Откуда идём?», потом выбери кабинет.\n\n'
              'Расписание: выбери класс и группы в настройках.\n\n'
              'Таймер до перемены: включи его в настройках (только Android).\n\n'
              'Помощник: напиши «что ты умеешь». Скрепка прикрепляет файл, кнопка со стрелками строит маршрут.')),
      if (page.onAiChat != null)
        _SettingsEntry('Помощь', Icons.smart_toy_rounded, 'ИИ-помощник', 'Спросить вместо поиска по меню',
            'нейросеть чат вопрос', onTap: page.onAiChat),
      _SettingsEntry('Помощь', Icons.info_outline_rounded, 'О приложении', 'Приложение школы «Поколение»',
          'версия информация', onTap: () => Navigator.of(context)
              .push(MaterialPageRoute<void>(builder: (_) => const AboutPage()))),
      _SettingsEntry('Обратная связь', Icons.rate_review_rounded, 'Отзывы и предложения',
          'Ошибки, идеи и пожелания в канале MAX',
          'отзыв отзывы предложения идея ошибки max макс канал обратная связь',
          onTap: _openFeedback),
      _SettingsEntry('Для сотрудников', Icons.verified_user_rounded, 'Школьная учётная запись',
          'Вход через школьный SSO', 'войти выйти аккаунт пароль логин',
          onTap: () => page._schoolAccount(context)),
      _SettingsEntry('Для сотрудников', Icons.admin_panel_settings_rounded, 'Кабинет школы',
          'Сотрудникам — управление; ученикам — оповещения', 'учитель администратор объявления',
          onTap: () => page._openSchoolCabinet(context)),
      _SettingsEntry('Для сотрудников', Icons.cloud_sync_rounded, 'Настройки подключения',
          'Адрес API и проверка соединения', 'сервер интернет синхронизация',
          onTap: () => page._openAdmin(context)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final query = _query.trim().toLowerCase().replaceAll('ё', 'е');
    final found = _entries()
        .where((e) => '${e.section} ${e.title} ${e.subtitle} ${e.keywords}'
            .toLowerCase()
            .replaceAll('ё', 'е')
            .contains(query))
        .toList();
    final children = <Widget>[
      TextField(
        controller: _search,
        onChanged: (value) => setState(() => _query = value),
        decoration: InputDecoration(
          hintText: 'Поиск в настройках',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Очистить',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    _search.clear();
                    setState(() => _query = '');
                  },
                ),
        ),
      ),
    ];
    String? section;
    for (final entry in found) {
      if (entry.section != section) {
        section = entry.section;
        children.add(Padding(
          padding: const EdgeInsets.only(top: 18, bottom: 8),
          child: Text(entry.section, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
        ));
      }
      final icon = Icon(entry.icon, color: color);
      children.add(Card(
        child: entry.value == null
            ? ListTile(
                leading: icon,
                title: Text(entry.title),
                subtitle: Text(entry.subtitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: entry.onTap,
              )
            : SwitchListTile(
                secondary: icon,
                title: Text(entry.title),
                subtitle: Text(entry.subtitle),
                value: entry.value!,
                onChanged: entry.onChanged,
              ),
      ));
    }
    if (found.isEmpty) {
      children.add(const Padding(
        padding: EdgeInsets.all(24),
        child: Text('Ничего не найдено. Попробуй другое слово.', textAlign: TextAlign.center),
      ));
    }
    return ListView(padding: const EdgeInsets.fromLTRB(18, 8, 18, 30), children: children);
  }
}

class _EditValueDialog extends StatefulWidget {
  final String title;
  final String label;
  final String hint;
  final String initialValue;
  const _EditValueDialog({required this.title, required this.label, required this.hint, required this.initialValue});

  @override
  State<_EditValueDialog> createState() => _EditValueDialogState();
}

class _EditValueDialogState extends State<_EditValueDialog> {
  late final TextEditingController controller;

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(controller: controller, autofocus: true, textInputAction: TextInputAction.done, decoration: InputDecoration(labelText: widget.label, hintText: widget.hint), onSubmitted: (_) => Navigator.pop(context, controller.text.trim())),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
      FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Сохранить')),
    ],
  );
}

class _ServerAdminLoginDialog extends StatefulWidget {
  const _ServerAdminLoginDialog();

  @override
  State<_ServerAdminLoginDialog> createState() => _ServerAdminLoginDialogState();
}

class _ServerAdminLoginDialogState extends State<_ServerAdminLoginDialog> {
  // Owned by the State so they are disposed only after the dialog's closing
  // animation has finished, not right after showDialog() returns.
  final login = TextEditingController();
  final password = TextEditingController();

  @override
  void dispose() {
    login.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Технический вход администратора'),
        content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Только для первого запуска и восстановления доступа. Для обычной работы используй школьный SSO.'),
          const SizedBox(height: 12),
          TextField(controller: login, autofocus: true, decoration: const InputDecoration(labelText: 'Логин администратора')),
          TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Пароль администратора')),
        ])),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          FilledButton(onPressed: () {
            if (login.text.trim().isEmpty || password.text.isEmpty) return;
            Navigator.pop(context, {'username': login.text.trim(), 'password': password.text});
          }, child: const Text('Войти')),
        ],
      );
}

class _ThemeTile extends StatelessWidget { final String title; final String description; final List<Color> colors; final bool selected; final VoidCallback onTap; const _ThemeTile({required this.title, required this.description, required this.colors, required this.selected, required this.onTap}); @override Widget build(BuildContext context) => Card(margin: const EdgeInsets.only(bottom: 10), child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(20), child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [Container(width: 58, height: 58, decoration: BoxDecoration(gradient: LinearGradient(colors: colors), borderRadius: BorderRadius.circular(16))), const SizedBox(width: 14), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w900)), const SizedBox(height: 3), Text(description, style: const TextStyle(fontSize: 12))])), Icon(selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded, color: selected ? colors.first : null)])))); }

// Informational screen intentionally replaces Flutter's generated About dialog:
// this keeps the app's UI focused and avoids an unnecessary system license page.
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final gradient = [scheme.primary, scheme.secondary];
    return Scaffold(
      appBar: AppBar(title: const Text('О приложении')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
              children: [
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: gradient,
                      ),
                      borderRadius: BorderRadius.circular(26),
                      boxShadow: [
                        BoxShadow(
                          color: scheme.primary.withValues(alpha: .2),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.school_rounded,
                      color: Colors.white,
                      size: 44,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Поколение',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -.7,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Приложение создано для учеников и учителей школы «Поколение».',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 24),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Всё важное для школьного дня',
                          style: TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '«Поколение» помогает ориентироваться в здании школы, '
                          'следить за расписанием и дополнительными занятиями, '
                          'получать объявления и оповещения, вести заметки и '
                          'планировать учебные задачи.',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _AboutFeature(
                  icon: Icons.map_rounded,
                  title: 'Навигация по школе',
                  description: 'Карты этажей, поиск помещений и построение маршрутов.',
                ),
                _AboutFeature(
                  icon: Icons.calendar_month_rounded,
                  title: 'Учебный день',
                  description: 'Расписание, дополнительные занятия и заметки.',
                ),
                _AboutFeature(
                  icon: Icons.notifications_active_rounded,
                  title: 'Школьная жизнь',
                  description: 'Объявления, оповещения и личные заметки.',
                ),
                _AboutFeature(
                  icon: Icons.auto_awesome_rounded,
                  title: 'Локальный ИИ-помощник',
                  description: 'Помогает работать с возможностями приложения прямо на устройстве.',
                ),
                const SizedBox(height: 16),
                Text(
                  'Школа «Поколение» · приложение для учеников и учителей',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AboutFeature extends StatelessWidget {
  const _AboutFeature({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Card(
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: .11),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: scheme.primary),
          ),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 3),
            child: Text(description),
          ),
        ),
      ),
    );
  }
}
