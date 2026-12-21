/// Разбор команд помощника. Приложение выполняет эти команды без модели.
class AiCommand {
  const AiCommand(this.action, [this.args = const {}]);
  final String action;
  final Map<String, dynamic> args;
}

const _places = <String, String>{
  'библиотек': 'place_library',
  'столов': 'place_canteen',
  'бассейн': 'place_pool',
  'спортзал': 'place_sport',
  'тренаж': 'place_gym',
  'хореограф': 'place_choreo',
  'актов': 'place_auditorium',
  'террас': 'place_terrace',
};

final _roomNumber = RegExp(r'(?<!\d)\d{3}(?:\.\d+)?(?!\d)');

String _normalize(String text) => text
    .toLowerCase()
    .replaceAll('ё', 'е')
    .replaceAll(RegExp(r'[?!…]+'), ' ')
    .replaceAll(RegExp(r'\.+(?=\s|$)'), ' ')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// ID одной точки карты: номер кабинета или название места.
String? aiLocationId(String query) {
  final number = _roomNumber.firstMatch(query);
  if (number != null) return number.group(0);
  for (final entry in _places.entries) {
    if (query.contains(entry.key)) return entry.value;
  }
  return null;
}

bool isRouteQuery(String text) {
  final query = _normalize(text);
  const markers = [
    'маршрут', 'пролож', 'построй путь', 'путь до', 'путь от', 'путь из',
    'пройти', 'дойти', 'как попасть', 'добраться', 'дорога до', 'дорога от',
    'доведи', 'проведи', 'как идти',
  ];
  if (markers.any(query.contains)) return true;
  // «От 215 до 319» без слова «маршрут».
  return RegExp(r'^(?:от|из) .*\d{3}.* (?:до|в|к) .*\d{3}').hasMatch(query);
}

/// Находит начало и конец маршрута. Пустое начало — это сохранённая точка
/// старта. Пустой конец значит, что пользователь не назвал его.
({String origin, String destination}) parseRoute(String text) {
  var query = _normalize(text)
      .replaceAll(' на карте', '')
      .replaceAll(' по школе', '');
  const from = r'(?:от|из|с|со)';
  const to = r'(?:до|в|во|к|ко|на)';

  // «Я в 215, как пройти в столовую».
  final here = RegExp(
          r'(?:^| )(?:я|нахожусь|стою) (?:сейчас )?(?:нахожусь |стою )?'
          r'(?:в|во|у|на|около|возле) (.+?)(?:,| (?=как |маршрут|построй |проведи |доведи |мне |хочу |надо |нужно ))')
      .firstMatch(query);
  if (here != null) {
    final rest = ' ${query.substring(here.end)}';
    final target = RegExp(' $to (.+)\$').firstMatch(rest);
    return (origin: here.group(1)!.trim(), destination: target?.group(1)?.trim() ?? '');
  }
  query = query.replaceAll(',', '');

  final direct = RegExp('(?:^| )$from (.+?) $to (.+)\$').firstMatch(query);
  if (direct != null) {
    return (origin: direct.group(1)!, destination: direct.group(2)!);
  }
  final reverse = RegExp('(?:^| )$to (.+?) $from (.+)\$').firstMatch(query);
  if (reverse != null) {
    return (origin: reverse.group(2)!, destination: reverse.group(1)!);
  }
  final numbers = _roomNumber.allMatches(query).map((m) => m.group(0)!).toList();
  if (numbers.length == 2) {
    return (origin: numbers[0], destination: numbers[1]);
  }
  final target = RegExp('(?:^| )до (.+)\$').firstMatch(query) ??
      RegExp('(?:^| )$to (.+)\$').firstMatch(query);
  if (target != null) return (origin: '', destination: target.group(1)!);
  final start = RegExp('(?:^| )(?:от|из) (.+)\$').firstMatch(query);
  if (start != null) return (origin: start.group(1)!, destination: '');
  return (origin: '', destination: query);
}

/// Возвращает команду или null, если текст не является командой.
AiCommand? parseAiCommand(String text) {
  final query = _normalize(text);
  bool hasAny(List<String> words) => words.any(query.contains);
  AiCommand section(String id) => AiCommand('open_section', {'section': id});

  final note = RegExp(
          r'(?:сохрани|запиши|создай|добавь)\s+(?:мне\s+)?заметку(?:\s*:\s*|\s+)([\s\S]+)',
          caseSensitive: false)
      .firstMatch(text);
  if (note != null) {
    return AiCommand(
        'save_personal_note', {'title': '', 'body': note.group(1)!.trim()});
  }

  final turnOn = hasAny(['включи', 'включить', 'показывай', 'поставь']);
  final turnOff = hasAny(['выключи', 'выключить', 'отключи', 'убери', 'не показывай']);
  if ((turnOn || turnOff) &&
      (query.contains('таймер') ||
          (query.contains('уведомлен') && query.contains('перемен')))) {
    return AiCommand('set_bell_notification', {'enabled': !turnOff});
  }
  if (hasAny(['сколько', 'когда', 'скоро ли']) &&
      hasAny(['перемен', 'звонок', 'звонка', 'конца урока', 'конец урока', 'до урока'])) {
    return const AiCommand('bell_countdown');
  }

  final id = aiLocationId(query);
  if (hasAny(['начальную точку', 'точку старта', 'начало маршрута', 'начинай маршрут', 'начинать маршрут']) &&
      (id != null || query.contains('вход'))) {
    return AiCommand('set_route_start', {'location_id': id ?? ''});
  }
  if (isRouteQuery(query)) {
    final route = parseRoute(text);
    return AiCommand('plan_school_route',
        {'destination': route.destination, 'origin': route.origin});
  }
  if (query.contains('избран')) {
    if (id != null) {
      return AiCommand('set_favorite_location', {
        'location_id': id,
        'favorite': hasAny(['убери', 'убрать', 'удали']) ? 'нет' : 'да',
      });
    }
    return const AiCommand('list_favorites');
  }

  if (RegExp(r'(?:^| )(?:тем[ауые]|темой|оформление)(?: |$)').hasMatch(query)) {
    const themes = <String, String>{
      'темн': 'darkBlue',
      'син': 'darkBlue',
      'желт': 'yellow',
      'бирюз': 'turquoise',
      'светл': 'turquoise',
      'фиолет': 'violet',
      'сирен': 'violet',
      'корал': 'coral',
      'красн': 'coral',
      'оранж': 'coral',
      'зелен': 'green',
    };
    // Слово «тема» не должно совпасть с «темной».
    for (final entry in themes.entries) {
      if (query.contains(entry.key)) {
        return AiCommand('set_theme', {'theme': entry.value});
      }
    }
    return section('settings');
  }

  final name = RegExp(
          r'^\s*(?:меня зовут|мо[её] имя|измени имя на|смени имя на|поменяй имя на|называй меня)\s*[-:—]?\s*([^.,!?\n]{2,40})',
          caseSensitive: false)
      .firstMatch(text);
  if (name != null) {
    return AiCommand('set_name', {'name': name.group(1)!.trim()});
  }
  final schoolClass = RegExp(
          r'(?:мой класс|класс на|поставь класс|выбери класс|смени класс|я учусь в)\s*[-:—]?\s*(\d{1,2})\s*[-«"]?\s*([а-я])(?![а-я])')
      .firstMatch(query);
  if (schoolClass != null) {
    return AiCommand('set_class',
        {'class': '${schoolClass.group(1)}${schoolClass.group(2)!.toUpperCase()}'});
  }

  final opens = hasAny(['открой', 'открыть', 'перейди', 'зайди']);
  if (query.contains('групп') && (opens || hasAny(['сменить', 'поменять', 'выбрать', 'изменить']))) {
    // Номер группы и предмет разбирает модель, без номера — открыть выбор.
    if (!RegExp(r'\d').hasMatch(query)) return section('groups');
  }
  if (id != null && (opens || hasAny(['покажи на карте', 'покажи точку']))) {
    return AiCommand('open_school_location', {'location_id': id});
  }
  final shows = opens || query.startsWith('покажи');
  if (shows) {
    if (query.contains('настройк')) return section('settings');
    if (hasAny(['объявлен', 'оповещен'])) return section('announcements');
    if (query.contains('заметк')) return section('notes');
    if (hasAny(['голосован', 'опрос'])) return section('polls');
    if (query.contains('все функции')) return section('features');
  }
  if (opens) {
    if (query.contains('расписан')) return section('schedule');
    if (query.contains('доп')) return section('dop');
    if (query.contains('карт')) return section('map');
    if (hasAny(['главный экран', 'главное меню', 'главную'])) return section('home');
  }
  return null;
}
