import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:navigator/bell_plan.dart';
import 'package:navigator/local_ai_attachment.dart';
import 'package:navigator/local_ai_commands.dart';

void main() {
  test('parses a route from any place', () {
    void check(String text, String origin, String destination) {
      final route = parseRoute(text);
      expect((route.origin, route.destination), (origin, destination), reason: text);
    }

    check('Построй маршрут от кабинета 215 до кабинета 319', 'кабинета 215', 'кабинета 319');
    check('Как пройти из библиотеки в 317?', 'библиотеки', '317');
    check('Я в 215, как пройти в столовую', '215', 'столовую');
    check('Как дойти до 319 от 101.1', '101.1', '319');
    check('маршрут 215 319', '215', '319');
    check('маршрут до 317', '', '317');
  });

  test('parses app commands', () {
    String? action(String text) => parseAiCommand(text)?.action;
    expect(action('Включи тёмную тему'), 'set_theme');
    expect(action('Сколько до перемены?'), 'bell_countdown');
    expect(action('Мой класс 8е'), 'set_class');
    expect(action('Открой настройки'), 'open_section');
    expect(action('Включи таймер до перемены'), 'set_bell_notification');
    expect(action('Добавь кабинет 317 в избранное'), 'set_favorite_location');
    expect(action('Покажи моё расписание на завтра'), isNull);
    expect(action('Привет!'), isNull);
  });

  test('reads utf-8 and windows-1251 text and rejects binary files', () {
    final utf = AiAttachment.decode('a.txt', Uint8List.fromList(utf8.encode('Привет')));
    expect(utf.text, 'Привет');
    final cp = AiAttachment.decode(
        'b.txt', Uint8List.fromList([0xCF, 0xF0, 0xE8, 0xE2, 0xE5, 0xF2]));
    expect(cp.text, 'Привет');
    expect(() => AiAttachment.decode('c.png', Uint8List.fromList([1, 0, 2])),
        throwsFormatException);
  });

  test('plans lesson and break slots', () {
    final slots = planBellSlots(
      lessons: const [
        (day: 1, time: '08:00 - 08:40', subject: 'Алгебра', room: '208'),
        (day: 1, time: '08:50 - 09:30', subject: 'Физика', room: ''),
      ],
      now: DateTime(2026, 10, 19, 8, 20),
      days: 1,
    );
    expect(slots.map((slot) => slot.title),
        ['До перемены · в 08:40', 'До урока · в 08:50', 'До конца уроков · в 09:30']);
  });
}
